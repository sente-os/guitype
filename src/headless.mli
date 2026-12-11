type t

val run : (unit -> unit) -> (t -> 'a) -> 'a

val screen : t -> string

val settle : t -> unit

val press : t -> string -> unit

val shortcut : t -> string -> unit

val key : t -> Components.Canvas.key -> unit

val double_press : t -> string -> unit

val point_at : t -> Components.Canvas.pointer -> x:float -> y:float -> unit

val press_at : t -> x:float -> y:float -> unit

val scroll : t -> top:float -> bottom:float -> unit

val slide : t -> float -> unit

val edit : t -> ?label:string -> string -> unit

val write : t -> ?from:int -> ?upto:int -> string -> unit

val select : t -> string -> unit

val close : t -> string -> unit

val click : t -> x:int -> y:int -> unit

val shift_click : t -> x:int -> y:int -> unit

val drop : t -> string list -> x:int -> y:int -> unit

val drag : t -> from:int * int -> to_:int * int -> unit

val type_key : t -> char -> unit

val choose_files : t -> string list -> unit
