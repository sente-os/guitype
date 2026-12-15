(** What one program tells another, or keeps: named fields, each with a value.
*)

(** A field's value. [Rect] is left, top, right and bottom. *)
type value =
  | String of string
  | Int32 of int32
  | Int64 of int64
  | Bool of bool
  | Float of float
  | Rect of float * float * float * float
  | Message of t

and t = (string * value) list
(** The fields, named and in order; a name may hold several values. *)

val find : string -> t -> value list
(** The values of the fields of that name, in order. *)
