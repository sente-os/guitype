val start : Unix.file_descr -> string -> Native.about -> Native.started
val stop : unit -> unit
val poll : unit -> Native.event list
val apply : Native.op list -> unit
