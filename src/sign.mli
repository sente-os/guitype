(** The signs every program draws alike, in one colour: what is on an
    {!Components.Icon_button}, or beside a line. They are Fluent's, sharp at any
    size. A coloured icon, of a file or a program, is {!Drawing.icon}. *)

type t =
  | Arrow_up
  | Bin
  | Cross
  | Dots
  | Download
  | Magnifier
  | Play
  | Refresh
  | Star
  | Star_full  (** What is a favourite; {!Star} is what can be. *)
  | Stop  (** What stops work under way. *)
  | Volume
  | Volume_low
  | Volume_off

val loudspeaker : float -> t
(** The loudspeaker at a volume of 0 to 1: silent, low or loud. *)

val path : t -> Drawing.path
(** Its outline, on a square of 16 by 16 from its top left. *)

val draw : t -> Drawing.color -> Drawing.rect -> 'a Drawing.t
(** The sign in the middle of the rectangle, as large as fits. *)

val centred : t -> Drawing.color -> Drawing.size -> 'a Drawing.t
(** The sign in the middle of a canvas, at the size it has beside text: 1.2 of
    an em. *)
