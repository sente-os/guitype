(** A picture made in code, pixel by pixel. *)

type t = private { id : int; width : int; height : int; pixels : string }
(** A picture [width] by [height] pixels. [pixels] holds four bytes a pixel,
    blue, green, red and one unused, row by row from the top left. [id] is the
    picture's own, so that a view sends its pixels once. *)

val make : width:int -> height:int -> string -> t
(** A new picture of the pixels.

    @raise Invalid_argument
      if [width] or [height] is not positive, or the pixels are not [width] by
      [height]. *)

val width : t -> int
(** Its width, in pixels. *)

val height : t -> int
(** Its height, in pixels. *)
