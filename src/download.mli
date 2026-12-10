type error = [ `Download of string ]

val error_to_string : error -> string

type outcome =
  | Fetched
  | Not_found

val file : ?timeout:Mtime.Span.t -> url:string -> string -> (outcome, [> error ]) result
