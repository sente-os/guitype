(** A key as a program hears it, and the shortcuts made of keys. *)

(** A key pressed. [Command k] is [k] held with the Command key, Alt on Haiku.
*)
type t =
  | Left
  | Right
  | Up
  | Down
  | Page_up
  | Page_down
  | Home
  | End
  | Enter
  | Escape
  | Backspace
  | Delete
  | Char of char
  | Command of t

(** What a menu item or a window answers to. [Escape] needs no Command key;
    [Command k] and [Shift_command k] are [k] with Command, and with Shift too.
*)
type shortcut = Escape | Command of t | Shift_command of t

val equal : t -> t -> bool
(** Whether two keys are the same, a letter's case aside. *)

val name : t -> string
(** How a person names the key, as the system writes it: [Alt+Left] or [Page up]
    on Haiku. *)
