(** A colour of the screen, opaque. *)

type t

val rgb : red:int -> green:int -> blue:int -> t
(** The colour of those parts, each 0 to 255.

    @raise Invalid_argument if a part is outside 0 to 255. *)

val of_hex : int -> t
(** [of_hex 0x3d9c3d] is the colour written so in a style sheet.

    @raise Invalid_argument if it is outside 0x000000 to 0xffffff. *)

val black : t
(** Black, [0x000000]. *)

val white : t
(** White, [0xffffff]. *)

val packed : t -> int
(** The colour as {!of_hex} takes it: [0xrrggbb]. *)
