(** What a {!Components.Live_view} shows and hears. *)

type frame = { memory : int; stride : int; width : int; height : int }
(** A picture in memory that a program shares, as it or another draws it:
    [memory] is the system's number for that memory, which starts with the
    picture; its rows start [stride] bytes apart; and each of its [width] by
    [height] pixels is four bytes, blue, green, red and one unused. *)

(** What the pointer looks like over it. *)
type cursor =
  | Arrow
  | Hand
  | Text
  | Crosshair
  | Wait
  | Progress
  | Help
  | Move
  | Grab
  | Grabbing
  | Forbidden
  | Copy
  | Link
  | Menu
  | Zoom_in
  | Zoom_out
  | Resize_across
  | Resize_down
  | Resize_rising
  | Resize_falling
  | Hidden

(** A button of the pointer's. [Back] and [Forward] are those at its side. *)
type button = Primary | Secondary | Middle | Back | Forward

type held = { shift : bool; control : bool; option : bool; command : bool }
(** The modifier keys held. *)

(** A key: [Text] is what it types, in UTF-8, or what it would without the
    Control or Command key held; the others type nothing. *)
type key = Tab | Insert | Function of int | Named of Key.t | Text of string

(** What happened to the view. Places and sizes are in the screen's pixels, from
    its top left. *)
type event =
  | Resized of int * int * float
      (** Its width and height, and how many pixels a point of the system's
          takes. The first comes as it is first shown. *)
  | Focused of bool  (** Whether what is typed comes to it. *)
  | Moved of int * int * held
  | Pressed of button * int * int * int * held
      (** The button, the place, and how many presses in a row. *)
  | Released of button * int * int * held
  | Scrolled of float * float * int * int * held
      (** How far across and down, in the wheel's steps, and the place. *)
  | Key_down of key * bool * held  (** [true] if it is held down and repeats. *)
  | Key_up of key * held
  | Shown
      (** The frame last given is on the screen, and its memory no longer read:
          one for each frame. *)
  | Left  (** The pointer is no longer over it. *)
