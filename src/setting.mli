type error = [ `Setting of string ]

val error_to_string : error -> string

val flag :
  string ->
  default:bool ->
  bool Reactive.accessor * (bool -> (unit, [> error ]) result)

val text :
  string ->
  default:string ->
  string Reactive.accessor * (string -> (unit, [> error ]) result)
