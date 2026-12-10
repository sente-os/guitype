type about = {
  name : string;
  version : string;
  description : string;
  maker : string;
  since : int;
}

type error = [ `Toolkit of [ `Unavailable | `Unsupported ] ]

val error_to_string : error -> string

type frame = { left : float; top : float; right : float; bottom : float }

val main : id:string -> about:about -> (unit -> unit) -> unit

val run : id:string -> about:about -> (unit -> unit) -> (unit, [> error ]) result

val quit : unit -> unit

val on_open : (string list -> unit) -> unit

val on_reopen : (unit -> unit) -> unit

val on_settings : (unit -> unit) -> unit

val on_quit : (unit -> unit) -> unit

val on_tray : (frame -> unit) -> unit

val fork : (unit -> unit) -> unit
