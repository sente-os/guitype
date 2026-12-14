module L = (val Logs.src_log Source.src : Logs.LOG)

type t = { name : string; listed : bool }

let event name ~file =
  match System.add_sound name file with
  | Ok () -> { name; listed = true }
  | Error message ->
      L.warn (fun m -> m "the sound %S could not be listed: %s" name message);
      { name; listed = false }

let play { name; listed } =
  if listed then
    match System.play_sound name with
    | Ok () -> ()
    | Error message ->
        L.warn (fun m -> m "the sound %S could not be played: %s" name message)
