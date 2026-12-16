type value =
  | String of string
  | Int32 of int32
  | Int64 of int64
  | Bool of bool
  | Float of float
  | Rect of float * float * float * float
  | Message of t

and t = (string * value) list

let find name (t : t) =
  List.filter_map
    (fun (n, value) -> if String.equal n name then Some value else None)
    t
