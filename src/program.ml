type error = [ `Launch of string ]

let error_to_string (`Launch message) = "the program could not start: " ^ message

external activate : string -> bool = "gui_program_activate"
external start_raw : string -> string list -> (unit, string) result = "gui_program_start"

let start ?(arguments = []) path =
  Result.map_error (fun message -> `Launch message) (start_raw path arguments)
