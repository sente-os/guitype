module N = Package_kit_native

type package = N.package = {
  name : string;
  version : string;
  summary : string;
  description : string;
  urls : string list;
  provides : string list;
  copyrights : string list;
  licenses : string list;
}

type repository = N.repository = {
  name : string;
  base_url : string;
  identifier : string;
  packages : package list;
}

type error = [ `Package_kit of string ]

let error_to_string (`Package_kit message) = "Package Kit: " ^ message
let told result = Result.map_error (fun message -> `Package_kit message) result
let repositories () = told (N.repositories ())
let installed () = told (N.installed ())
let files = N.files
let compare_versions = N.compare_versions

let local_folder url =
  if String.starts_with ~prefix:"/" url then Some url
  else if String.starts_with ~prefix:"file://" url then
    Some (String.sub url 7 (String.length url - 7))
  else None

let waiting f argument = told (Eio_unix.run_in_systhread (fun () -> f argument))
let refresh name = waiting N.refresh name
let add_repository url = waiting N.add_repository url
let remove_repository name = waiting N.remove_repository name

type change = N.change = Install | Uninstall | Update
type plan = { install : string list; uninstall : string list }

type progress =
  | Downloading of { package : string; fraction : float }
  | Applying

let follow ready id ~confirm ~on_progress =
  let buffer = Bytes.create 64 in
  let rec handle : N.event list -> _ = function
    | [] -> None
    | Finished None :: _ -> Some (Ok ())
    | Finished (Some message) :: _ -> Some (Error (`Package_kit message))
    | Declined :: _ -> Some (Error `Declined)
    | Planned (install, uninstall) :: rest ->
        N.decide id (confirm { install; uninstall });
        handle rest
    | Downloading (package, fraction) :: rest ->
        on_progress (Downloading { package; fraction });
        handle rest
    | Applying :: rest ->
        on_progress Applying;
        handle rest
  in
  let rec wait () =
    Eio_unix.await_readable ready;
    ignore (Unix.read ready buffer 0 (Bytes.length buffer) : int);
    match handle (N.poll id) with Some result -> result | None -> wait ()
  in
  wait ()

let finish id =
  Eio.Cancel.protect (fun () ->
      Eio_unix.run_in_systhread (fun () -> N.finish id))

let change ?(offered = []) change names ~confirm ~on_progress =
  match Unix.pipe ~cloexec:true () with
  | exception Unix.Unix_error (error, _, _) ->
      Error (`Package_kit (Unix.error_message error))
  | ready, wake -> (
      Fun.protect ~finally:(fun () ->
          Unix.close ready;
          Unix.close wake)
      @@ fun () ->
      match N.start wake change names offered with
      | Error message -> Error (`Package_kit message)
      | Ok id ->
          Fun.protect ~finally:(fun () -> finish id) @@ fun () ->
          follow ready id ~confirm ~on_progress)
