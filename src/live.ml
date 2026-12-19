type frame = { memory : int; stride : int; width : int; height : int }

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

type button = Primary | Secondary | Middle | Back | Forward
type held = { shift : bool; control : bool; option : bool; command : bool }
type key = Tab | Insert | Function of int | Named of Key.t | Text of string

type event =
  | Resized of int * int * float
  | Focused of bool
  | Moved of int * int * held
  | Pressed of button * int * int * int * held
  | Released of button * int * int * held
  | Scrolled of float * float * int * int * held
  | Key_down of key * bool * held
  | Key_up of key * held
  | Shown
  | Left
