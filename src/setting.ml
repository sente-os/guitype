type error = [ `Setting of string ]

let error_to_string (`Setting message) =
  "the setting could not be kept: " ^ message

let kept ~read ~write name ~default =
  let value, setter = Reactive.create_signal (read name default) in
  let set answer =
    Reactive.set setter answer;
    Result.map_error (fun message -> `Setting message) (write name answer)
  in
  (value, set)

let flag name ~default =
  let settings = (Ui.current ()).settings in
  kept ~read:settings.flag ~write:settings.set_flag name ~default

let text name ~default =
  let settings = (Ui.current ()).settings in
  kept ~read:settings.text ~write:settings.set_text name ~default

let value name ~default ~of_string ~to_string =
  let settings = (Ui.current ()).settings in
  let read name default =
    Option.value (of_string (settings.text name (to_string default))) ~default
  in
  let write name answer = settings.set_text name (to_string answer) in
  kept ~read ~write name ~default

let number name ~default =
  value name ~default ~of_string:Float.of_string_opt ~to_string:Float.to_string

let int name ~default =
  value name ~default ~of_string:int_of_string_opt ~to_string:Int.to_string
