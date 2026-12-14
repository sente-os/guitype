type error = [ `Download of string ]

let error_to_string (`Download message) = "the download failed: " ^ message

type outcome = System.outcome = Fetched | Not_found

let file ?(timeout = Mtime.Span.(30 * s)) ~url path =
  let seconds =
    Int64.to_int
      (Int64.div
         (Int64.add (Mtime.Span.to_uint64_ns timeout) 999_999_999L)
         1_000_000_000L)
  in
  let id = System.begin_download () in
  let fetch () =
    Eio.Fiber.first
      (fun () ->
        Eio_unix.run_in_systhread (fun () ->
            System.download id url path seconds))
      (fun () ->
        Fun.protect
          ~finally:(fun () -> System.cancel_download id)
          Eio.Fiber.await_cancel)
  in
  let result = fetch () in
  Eio.Fiber.check ();
  match result with
  | Ok outcome -> Ok outcome
  | Error message -> Error (`Download message)
