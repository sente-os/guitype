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

type shortcut = Escape | Command of t | Shift_command of t

let rec equal (a : t) (b : t) =
  match (a, b) with
  | Left, Left
  | Right, Right
  | Up, Up
  | Down, Down
  | Page_up, Page_up
  | Page_down, Page_down
  | Home, Home
  | End, End
  | Enter, Enter
  | Escape, Escape
  | Backspace, Backspace
  | Delete, Delete ->
      true
  | Char a, Char b ->
      Char.equal (Char.lowercase_ascii a) (Char.lowercase_ascii b)
  | Command a, Command b -> equal a b
  | ( ( Left | Right | Up | Down | Page_up | Page_down | Home | End | Enter
      | Escape | Backspace | Delete | Char _ | Command _ ),
      _ ) ->
      false

let rec name : t -> string = function
  | Left -> "Left"
  | Right -> "Right"
  | Up -> "Up"
  | Down -> "Down"
  | Page_up -> "Page up"
  | Page_down -> "Page down"
  | Home -> "Home"
  | End -> "End"
  | Enter -> "Enter"
  | Escape -> "Escape"
  | Backspace -> "Backspace"
  | Delete -> "Delete"
  | Char ' ' -> "Space"
  | Char c -> String.make 1 (Char.uppercase_ascii c)
  | Command k -> Wording.command (name k)
