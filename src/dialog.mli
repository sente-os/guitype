type kind =
  | Info
  | Idea
  | Warning
  | Stop

val alert : ?kind:kind -> text:string -> buttons:(string * 'a) list -> unit -> 'a

val open_files : title:string -> ?button:string -> unit -> string list

val choose_folder : title:string -> unit -> string option

val save_file : title:string -> ?folder:string -> name:string -> unit -> string option

val menu : (string * 'a) list list -> 'a option
