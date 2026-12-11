external start : Unix.file_descr -> string -> Native.about -> Native.started
  = "gui_start"

external stop : unit -> unit = "gui_stop"
external poll : unit -> Native.event list = "gui_poll"
external apply : Native.op list -> unit = "gui_apply"

external picture : float -> float -> Drawing.shape list -> int * int * string
  = "gui_picture"
