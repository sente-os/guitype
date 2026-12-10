type t = private { id : int; width : int; height : int; pixels : string }

val make : width:int -> height:int -> string -> t

val width : t -> int
val height : t -> int
