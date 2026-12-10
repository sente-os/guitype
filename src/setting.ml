type error = [ `Setting of string ]

let error_to_string (`Setting message) = "the setting could not be kept: " ^ message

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
