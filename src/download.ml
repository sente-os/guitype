type error = [ `Download of string ]

let error_to_string (`Download message) = "the download failed: " ^ message

type outcome = Fetched | Not_found

external begin_ : unit -> int = "gui_download_begin"
external cancel : int -> unit = "gui_download_cancel"

external download_raw : int -> string -> string -> int -> (int, string) result
  = "gui_download"

let file ?(timeout = Mtime.Span.(30 * s)) ~url path =
  let seconds = Int64.to_int (Int64.div (Int64.add (Mtime.Span.to_uint64_ns timeout) 999_999_999L) 1_000_000_000L) in
  let id = begin_ () in
  let fetch () =
    Eio.Fiber.first
      (fun () -> Eio_unix.run_in_systhread (fun () -> download_raw id url path seconds))
      (fun () -> Fun.protect ~finally:(fun () -> cancel id) Eio.Fiber.await_cancel)
  in
  let result = fetch () in
  Eio.Fiber.check ();
  match result with
  | Ok 0 -> Ok Fetched
  | Ok _ -> Ok Not_found
  | Error message -> Error (`Download message)
