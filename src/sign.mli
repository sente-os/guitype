(** The signs every program draws alike, in one colour: what is on an
    {!Components.Icon_button}, or beside a line. They are Fluent's, sharp at any
    size. A coloured icon, of a file or a program, is {!Drawing.icon}. *)

type t =
  | Arrow_up
  | Bin
  | Bold
  | Bookmark
  | Bookmark_full  (** What is bookmarked; {!Bookmark} is what can be. *)
  | Bulleted_list
  | Cast  (** What plays on another screen. *)
  | Chevron_down
  | Chevron_left
  | Chevron_right
  | Code
  | Copy
  | Cross
  | Dots
  | Download
  | Enter
  | Fast_forward  (** Some way on, as {!Rewind} is back. *)
  | Full_screen
  | Full_screen_leave  (** What ends {!Full_screen}. *)
  | Globe
  | Italic
  | Link
  | Lock
  | Magnifier
  | Minus
  | Next  (** The next song or channel, as {!Previous} is the one before. *)
  | Numbered_list
  | Page  (** A page to read. *)
  | Pause
  | Pencil
  | Picture
  | Play
  | Plus
  | Previous
  | Quote
  | Refresh
  | Repeat
  | Reply
  | Rewind
  | Star
  | Star_full  (** What is a favourite; {!Star} is what can be. *)
  | Stop  (** What stops work under way, or what plays. *)
  | Strikethrough
  | Subtitles
  | Table
  | Task_list
  | Tick
  | Volume
  | Volume_low
  | Volume_off
  | Warning

val loudspeaker : float -> t
(** The loudspeaker at a volume of 0 to 1: silent, low or loud. *)

val path : t -> Drawing.path
(** Its outline, on a square of 16 by 16 from its top left. *)

val draw : t -> Drawing.color -> Drawing.rect -> 'a Drawing.t
(** The sign in the middle of the rectangle, as large as fits. *)

val centred : t -> Drawing.color -> Drawing.size -> 'a Drawing.t
(** The sign in the middle of a canvas, at the size it has beside text: 1.2 of
    an em. *)
