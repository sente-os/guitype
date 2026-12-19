type t = {
  client : Spindle_client.t;
  mono_clock : Eio.Time.Mono.ty Eio.Resource.t;
}

type error = [ `Download of string ]

let error_to_string (`Download message) = "the download failed: " ^ message

type outcome = Fetched | Not_found

let agent (about : Guitype.App.about) =
  String.map (function ' ' -> '-' | c -> c) (about.name ^ "/" ^ about.version)

let create ~sw ~net ~mono_clock ~about =
  {
    client =
      Spindle_client.create ~sw ~net ~mono_clock ~user_agent:(agent about)
        ~lookup:Spindle_client.system_lookup
        ?authenticator:(Certificates.authenticator ())
        ();
    mono_clock :> Eio.Time.Mono.ty Eio.Resource.t;
  }

let client t = t.client
let tries = 3
let often = Mtime.Span.(500 * ms)
let parts = Atomic.make 0

let part_of path =
  Printf.sprintf "%s.%d.part" path (Atomic.fetch_and_add parts 1)

let remove path =
  match Sys.remove path with () -> () | exception Sys_error _ -> ()

let writing f =
  match Eio_unix.run_in_systhread f with
  | () -> Ok ()
  | exception Sys_error why -> Error (`Write why)

let rec keep ~fetched file body =
  match Spindle_client.Body.read body with
  | Error _ as e -> e
  | Ok `End -> writing (fun () -> Out_channel.close file)
  | Ok (`Data data) -> (
      match writing (fun () -> Out_channel.output_string file data) with
      | Error _ as e -> e
      | Ok () ->
          fetched := !fetched + String.length data;
          keep ~fetched file body)

let retry_after headers =
  Option.bind
    (List.find_map
       (fun (name, value) ->
         if String.equal "retry-after" (String.lowercase_ascii name) then
           int_of_string_opt (String.trim value)
         else None)
       headers)
    (fun seconds ->
      Mtime.Span.of_float_ns (Float.max 0.5 (Float.of_int seconds) *. 1e9))

let save ~fetched ~path
    (response : Spindle_client.Body.t Spindle_client.response) =
  match Spindle_http.Status.to_int response.status with
  | 404 | 410 -> Ok Not_found
  | 200 -> (
      let part = part_of path in
      match Out_channel.open_bin part with
      | exception Sys_error why -> Error (`Write why)
      | file ->
          Fun.protect
            ~finally:(fun () ->
              Out_channel.close_noerr file;
              remove part)
            (fun () ->
              match keep ~fetched file response.body with
              | Error _ as e -> e
              | Ok () ->
                  Result.map
                    (fun () -> Fetched)
                    (writing (fun () -> Sys.rename part path))))
  | status -> Error (`Status (status, retry_after response.headers))

let escaped url =
  let written = Buffer.create (String.length url) in
  String.iter
    (function
      | '\x21' .. '\x7e' as c -> Buffer.add_char written c
      | c -> Printf.bprintf written "%%%02X" (Char.code c))
    url;
  Buffer.contents written

let anything = ("Accept", "*/*")

let request url =
  let url = escaped url in
  match Uri.userinfo (Uri.of_string url) with
  | None -> (url, [ anything ])
  | Some user ->
      ( url,
        [
          anything;
          ( "Authorization",
            "Basic " ^ Base64.encode_string (Uri.pct_decode user) );
        ] )

let rec fetch t ~fetched ~until ~tried (url, headers) path =
  let now = Eio.Time.Mono.now t.mono_clock in
  let total_timeout =
    if Mtime.is_later until ~than:now then Mtime.span now until
    else Mtime.Span.zero
  in
  match
    Result.join
      (Spindle_client.stream t.client ~total_timeout ~headers `GET url
         (save ~fetched ~path))
  with
  | Error (`Unsent ((`Lookup | `Connect), _)) when tried + 1 < tries ->
      fetch t ~fetched ~until ~tried:(tried + 1) (url, headers) path
  | Error (`Status ((429 | 503), Some pause))
    when Mtime.Span.is_shorter pause ~than:total_timeout ->
      Eio.Time.Mono.sleep_span t.mono_clock pause;
      fetch t ~fetched ~until ~tried (url, headers) path
  | (Ok _ | Error _) as ended -> ended

let why = function
  | `Write why -> why
  | `Status (status, _) -> Printf.sprintf "the server answered %d" status
  | `Unsent (`Lookup, _) -> "the server was not found"
  | `Unsent (`Connect, _) -> "the server could not be reached"
  | #Spindle_client.error as e -> Spindle_client.error_to_string e

let without_secrets url =
  let uri = Uri.of_string (escaped url) in
  Uri.to_string (Uri.with_query (Uri.with_userinfo uri None) [])

let rec tell t ~fetched on_progress =
  Eio.Time.Mono.sleep_span t.mono_clock often;
  on_progress !fetched;
  tell t ~fetched on_progress

let download t ?(timeout = Mtime.Span.(30 * s)) ?on_progress ~url path =
  let fetched = ref 0 in
  let until =
    Option.value ~default:Mtime.max_stamp
      (Mtime.add_span (Eio.Time.Mono.now t.mono_clock) timeout)
  in
  let fetch () = fetch t ~fetched ~until ~tried:0 (request url) path in
  let ended =
    match on_progress with
    | None -> fetch ()
    | Some on_progress ->
        Eio.Fiber.first fetch (fun () -> tell t ~fetched on_progress)
  in
  Result.map_error
    (fun e -> `Download (why e ^ ", from " ^ without_secrets url))
    ended
