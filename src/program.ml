type error = [ `Launch of string ]

let error_to_string (`Launch message) =
  "the program could not start: " ^ message

let activate = System.activate

let open_url url =
  Result.map_error (fun message -> `Launch message) (System.open_url url)

let start ?(arguments = []) path =
  Result.map_error
    (fun message -> `Launch message)
    (System.start path arguments)
