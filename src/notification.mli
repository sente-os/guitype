(** A notification, shown by the system beside the desktop. *)

type error = [ `Notification of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

val show :
  ?id:string ->
  title:string ->
  ?opens:string ->
  string ->
  (unit, [> error ]) result
(** [show ~title text] shows [text] under [title]. A later notification of the
    same [id] replaces it; clicking it opens [opens], a file or a program. *)
