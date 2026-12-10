type error = [ `Launch of string ]

val error_to_string : error -> string

val activate : string -> bool

val start : ?arguments:string list -> string -> (unit, [> error ]) result
