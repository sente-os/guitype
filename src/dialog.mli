(** Questions put to the person in a window of their own. Each waits for the
    answer, so it is asked from a handler or a fiber of {!App.fork}: from an
    effect, or while a view is made, it raises [Invalid_argument]. Cancelling
    the fiber takes the question away.

    An alert and a file panel belong to the window the question came from: the
    one whose button, menu or key the handler answers, whatever fibers it forked
    and however long it waited since. A system shows them as that window's, a
    sheet or a window over it. One asked from no window, as when a message from
    another program is heard, is the window's last used, unless it is asked in
    {!Components.View.asking}. *)

(** The icon an alert shows: information, an idea, a warning, or a stop. *)
type kind = Info | Idea | Warning | Stop

val alert :
  ?kind:kind -> text:string -> buttons:(string * 'a) list -> unit -> 'a
(** Says [text] with the buttons, labelled as given and in that order, and waits
    until one is pressed: its value. Escape presses the first. [kind] is [Info]
    unless given.

    @raise Invalid_argument
      if there are not one to three buttons, or outside {!App.run}. *)

val tell : ?kind:kind -> string -> unit
(** Says the text, and waits until the person answers OK.

    @raise Invalid_argument outside {!App.run}. *)

val open_files : title:string -> ?button:string -> unit -> string list
(** Asks for files or folders to open, in a file panel with that title and
    [button], [Open] unless given, and waits: their paths, or none if it is
    cancelled.

    @raise Invalid_argument outside {!App.run}. *)

val choose_folder : title:string -> unit -> string option
(** Asks for a folder, in a file panel with that title, and waits: its path, or
    [None] if it is cancelled.

    @raise Invalid_argument outside {!App.run}. *)

val save_file :
  title:string -> ?folder:string -> name:string -> unit -> string option
(** Asks where to save a file, in a save panel with that title, open on [folder]
    if given and offering [name], and waits: the path, or [None] if it is
    cancelled.

    @raise Invalid_argument outside {!App.run}. *)

val menu : ?marked:('a -> bool) -> (string * 'a) list list -> 'a option
(** Shows a menu of the items at the pointer, a line between each group, and
    waits: the value of the item chosen, or [None] if none is, or there are no
    items. Those [marked] have a tick.

    @raise Invalid_argument outside {!App.run}. *)
