type error = [ `Notification of string ]

let error_to_string (`Notification message) =
  "the notification could not be shown: " ^ message

let show ?(id = "") ~title ?(opens = "") text =
  Result.map_error
    (fun message -> `Notification message)
    (System.notify id title text opens)
