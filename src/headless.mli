(** A program run without a screen, for tests: its windows are kept as text, and
    a test acts as the person would. After each act the program is settled, as
    {!settle} says. Each act raises [Invalid_argument] if what it acts on is not
    on the screen, with the screen in its message. *)

type t

val run : (unit -> unit) -> (t -> 'a) -> 'a
(** [run app f] makes the program's windows with [app], settles them, and gives
    [f] the screen; then every view is disposed. Settings are kept in memory for
    the run. Call it inside Eio's event loop. *)

val screen : t -> string
(** What is shown, a line a view, indented as they hold each other: each window,
    palette, popover, dropdown, alert, file panel and asked menu that is open,
    in the order they were made; the window last brought to the front says so,
    and an alert or a file panel says [of] which window it was asked. *)

val settle : t -> unit
(** Lets every fiber run, and applies what changed, until nothing more does.
    Each canvas is then laid out at the size it asks for, 10 pixels to an em, a
    backdrop at 40 by 20 ems; each picture asked for is read as a square of its
    height, or 100 pixels. *)

val read_slowly : t -> (unit -> unit) -> unit
(** Runs [f] while no picture is read; then those still asked for are, and the
    program is settled. *)

val use : t -> string -> unit
(** Makes the window of that title the one in use, as pressing its title does:
    its [on_active] is called, and what is pressed, typed or asked of the screen
    after this is looked for in it before the others. So is a window that opens
    or is brought to the front.

    @raise Invalid_argument if there is none. *)

val press : t -> string -> unit
(** Presses what says the text, in an alert or an asked menu if one that is open
    has it: an enabled button, menu item or checkbox, a tile, though not by what
    a button or a checkbox in it says, a text drawn on an enabled canvas, an
    alert's button, or an item of an asked menu. An enabled canvas whose only
    tip it is comes first.

    @raise Invalid_argument if none is on the screen. *)

val shortcut : t -> string -> unit
(** Presses the shortcut of that name, as {!Key.name} writes it, [Alt+W] or
    [Escape], of the window in use, or else of the latest that has it. A
    dropdown, a popover or a palette shown takes Escape first, and a palette's
    search field, to empty it, before the palette.

    @raise Invalid_argument if no window has one. *)

val key : t -> Key.t -> unit
(** Types the key into the first enabled canvas that takes keys, or else the
    first enabled text field that does, or else the first search field, or else
    the first enabled backdrop that takes them. A field hears the up and down
    arrows and Enter alone, and none of them hears Escape, which is
    {!shortcut}'s.

    @raise Invalid_argument if there is none. *)

val double_press : t -> string -> unit
(** Presses twice the text drawn on an enabled canvas: a press, then the second,
    each let go.

    @raise Invalid_argument if none has it. *)

val point_at : t -> Components.Canvas.pointer -> x:float -> y:float -> unit
(** Points at the first enabled canvas, or backdrop that hears the pointer, at
    [x], [y] pixels. While a part of a canvas is carried, [Dragged] is heard by
    none, and [Released] lets go of it.

    @raise Invalid_argument if there is none. *)

val carry : t -> Components.Canvas.carried -> unit
(** Has the pointer do so with what it carries, to the first canvas given
    [on_carried]. [Taken] lets go of it first.

    @raise Invalid_argument if nothing is carried, or there is none. *)

val put_down : t -> x:float -> y:float -> unit
(** Lets go of what the pointer carries where no canvas takes it, its top left
    corner at [x], [y] on the screen.

    @raise Invalid_argument if nothing is carried. *)

val press_at : t -> x:float -> y:float -> unit
(** Presses the first enabled canvas at [x] and [y] of the way across and down
    it, each 0 to 1.

    @raise Invalid_argument if there is none. *)

val scroll : t -> top:float -> bottom:float -> unit
(** Scrolls the first canvas so that its pixels from [top] to [bottom] are seen.

    @raise Invalid_argument if there is none. *)

val view : t -> first:int -> upto:int -> unit
(** Scrolls the first grid so that its items from [first] to before [upto] are
    in view, which a grid given [as_seen] makes, and no others. Until then all
    are.

    @raise Invalid_argument if there is none. *)

val resize : t -> width:float -> unit
(** Makes the first canvas [width] ems wide, as its window dragged wider or
    narrower does.

    @raise Invalid_argument if there is none. *)

val fold : t -> unit
(** Folds the first sidebar to its icons, or unfolds it: its foot and its folded
    foot take each other's place. It is unfolded at first.

    @raise Invalid_argument if there is none. *)

val slide : t -> float -> unit
(** Moves the first enabled slider to the value, 0 to 1.

    @raise Invalid_argument if there is none. *)

val edit : t -> ?label:string -> string -> unit
(** Puts the text in the enabled text field with that label, or in a form's row
    of that label; with no label, in an unlabelled field or the search field. A
    {!Components.Search}'s label is its hint.

    @raise Invalid_argument if there is none. *)

val submit : t -> unit
(** Presses Enter in the text area that submits.

    @raise Invalid_argument if there is none. *)

val write : t -> ?from:int -> ?upto:int -> string -> unit
(** Puts the text in the text area, the bytes [from] to [upto] selected; given
    one, the cursor there, and given neither, at the end.

    @raise Invalid_argument if there is none. *)

val select : t -> string -> unit
(** Selects the line of that text in a list, table, choice, tabs or menu that is
    enabled, as {!press} answers an asked menu. A menu that was opened goes.

    @raise Invalid_argument if none has it. *)

val menu_on : t -> string -> unit
(** Presses the line of that text in a list with the secondary button.

    @raise Invalid_argument if no list that has a menu has it. *)

val close : t -> string -> unit
(** Closes the window, palette, popover or dropdown of that title, as its close
    button would.

    @raise Invalid_argument if there is none. *)

val click : t -> x:int -> y:int -> unit
(** Presses and lets go of the pixel canvas at its pixel [x], [y].

    @raise Invalid_argument if there is none. *)

val shift_click : t -> x:int -> y:int -> unit
(** {!click}, with Shift held.

    @raise Invalid_argument if there is no pixel canvas. *)

val drop : t -> string list -> x:int -> y:int -> unit
(** Drops the files on the pixel canvas at its pixel [x], [y].

    @raise Invalid_argument if none takes them. *)

val drag : t -> from:int * int -> to_:int * int -> unit
(** Presses the pixel canvas at one pixel, moves to the other and lets go.

    @raise Invalid_argument if there is none. *)

val type_key : t -> char -> unit
(** Types the character into the skin window.

    @raise Invalid_argument if there is none. *)

val choose_files : t -> string list -> unit
(** Answers the file panel that is open with the files.

    @raise Invalid_argument if there is none. *)

val receive : t -> from:string -> name:string -> Message.t -> unit
(** Has the program hear a message from the program whose id is [from], as
    {!Program.on_message} does. Nothing answers it: {!Program.reply} is
    [`Undelivered] here. *)

val live : t -> Live.event -> unit
(** Has the live view hear the event.

    @raise Invalid_argument if there is none. *)
