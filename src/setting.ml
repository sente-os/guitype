type error = [ `Setting of string ]

let error_to_string (`Setting message) = "the setting could not be kept: " ^ message

external read : string -> bool -> bool = "gui_setting_get"
external write : string -> bool -> (unit, string) result = "gui_setting_set"
external read_text : string -> string -> string = "gui_setting_get_text"
external write_text : string -> string -> (unit, string) result = "gui_setting_set_text"

let kept ~read ~write name ~default =
  ignore (Ui.current () : Ui.t);
  let value, setter = Reactive.create_signal (read name default) in
  let set answer =
    Reactive.set setter answer;
    Result.map_error (fun message -> `Setting message) (write name answer)
  in
  (value, set)

let flag name ~default = kept ~read ~write name ~default
let text name ~default = kept ~read:read_text ~write:write_text name ~default
