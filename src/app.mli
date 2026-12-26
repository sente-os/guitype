(** A program: its run, and what the system asks of it as a whole. *)

type about = {
  name : string;
  version : string;
  description : string;
  maker : string;
  since : int;
}
(** What the program menu's About says: the program's name, its version, a line
    on what it does, who made it, and the year they began. The name also names
    the program's settings file. *)

type error = [ `Toolkit of [ `Unavailable | `Unsupported ] ]

val error_to_string : error -> string
(** The error, in a sentence. *)

val main : id:string -> about:about -> (unit -> unit) -> unit
(** {!run}, for a whole program: on an error it logs it, prints it to stderr and
    exits with 1.

    @raise Invalid_argument as {!run} does. *)

val run :
  id:string -> about:about -> (unit -> unit) -> (unit, [> error ]) result
(** [run ~id ~about app] starts the toolkit for the program [id] names to the
    system, a signature on Haiku, calls [app] to make its windows, and returns
    once {!quit} is called, every view disposed. If a copy of the program runs
    already and takes one alone, that copy is given this one's arguments and
    [run] returns [Ok] at once. It is [Error] if the toolkit cannot start, or
    there is none on this system. Call it inside Eio's event loop.

    @raise Invalid_argument if a program runs already in this process. *)

val quit : unit -> unit
(** Ends {!run}.

    @raise Invalid_argument outside {!run}. *)

val on_open : (string list -> unit) -> unit
(** Calls [f] with what the program is given to open, on its command line, from
    the file manager, dropped on its icon or by another program: files, by their
    paths, and addresses, as [https://example.org/], as they are. The main
    window, the one last used if there are several, comes to the front, and back
    if it was hidden. One handler is heard, the latest, until its owner is
    disposed.

    @raise Invalid_argument outside {!run}. *)

val on_reopen : (unit -> unit) -> unit
(** Calls [f] when the program is launched again while it runs; its windows are
    brought back first if they were hidden. One handler is heard, as {!on_open}
    says.

    @raise Invalid_argument outside {!run}. *)

val on_settings : (unit -> unit) -> unit
(** Calls [f] when the program's settings are asked for outside a window's
    Settings… item: by Command+comma in a popover, or by its tray item. One
    handler is heard, as {!on_open} says.

    @raise Invalid_argument outside {!run}. *)

val on_quit : (unit -> unit) -> unit
(** Calls [f] when the program is asked to quit, by its Quit item, Command+Q or
    the system shutting down; every window also hears that it is closed. The
    program goes on until {!quit} is called. One handler is heard, as {!on_open}
    says.

    @raise Invalid_argument outside {!run}. *)

val on_tray : (Drawing.rect -> unit) -> unit
(** Calls [f] with the frame, on the screen, of the program's tray item when it
    is clicked. One handler is heard, as {!on_open} says.

    @raise Invalid_argument outside {!run}. *)

val fork : (unit -> unit) -> unit
(** Runs [f] in a fiber of its own, where it may wait, as effects and the making
    of views may not. It is cancelled when its owner is disposed.

    @raise Invalid_argument outside {!run}. *)
