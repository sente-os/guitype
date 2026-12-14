(** A system's toolkit: the windows and controls {!Native.op}s describe, on a
    thread of the toolkit's own. OCaml never runs on that thread: it hears what
    happened through {!poll}, woken by a byte on a pipe. A backend implements it
    for its system; [elsewhere/] stands in where there is none. *)

val start : Unix.file_descr -> string -> Native.about -> Native.started
(** [start wake signature about] starts the toolkit for the program [signature]
    names, and returns once it is ready or has failed. While it runs, a byte is
    written to [wake] whenever events wait for {!poll}. The program menu's About
    shows [about]. It is [Already_running] if another copy of the program runs
    and takes one alone: that copy is given the arguments, and this one should
    end. It is [Unavailable] if the toolkit cannot start, and [Unsupported]
    where there is no toolkit.

    @raise Invalid_argument if the toolkit runs already. *)

val stop : unit -> unit
(** Closes every window, stops the toolkit and forgets what it held; nothing if
    it is not running. *)

val poll : unit -> Native.event list
(** The events that happened since the last poll, oldest first. It never waits.
*)

val apply : Native.op list -> unit
(** Applies the ops in order, every window locked, so that none is drawn with
    the batch half done. {!poll} then gives an [Applied] for the batch, ahead of
    every event that happened after it began. *)

val picture : float -> float -> Drawing.shape list -> int * int * string
(** [picture width height shapes] draws [shapes] on the panel's colour in a
    picture [width] by [height] pixels, at the screen's density, and gives its
    width and height in the screen's pixels, at least 1 each, and its pixels as
    {!Picture.make} takes them. Without a screen, or before {!start}, the pixels
    are white. It may be called on any thread. *)
