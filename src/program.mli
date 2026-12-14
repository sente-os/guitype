(** Other programs: starting them, and bringing them to the front. *)

type error = [ `Launch of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

val activate : string -> bool
(** [activate signature] brings the running program of that signature to the
    front; [false] if none runs or it cannot be. *)

val start : ?arguments:string list -> string -> (unit, [> error ]) result
(** [start path] launches the program at [path] with [arguments], none unless
    given. It is [Ok] too if the program runs already and takes one copy alone.
*)

val open_url : string -> (unit, [> error ]) result
(** Opens the URL in the program the person prefers for it. *)
