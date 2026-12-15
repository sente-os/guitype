(** What a library of one system's own builds on, as [guitype.haiku] does: how
    it hears, in a program's handlers, what its system tells it. A program has
    no use for it. *)

val inside_app : unit -> unit
(** Nothing, inside {!App.run}.

    @raise Invalid_argument outside it. *)

val hear_paths : (string list -> unit) -> int
(** [hear_paths f] is a new number the backend may report paths to: [f] is
    called with each report, in a fiber as a handler is, until the owner is
    disposed.

    @raise Invalid_argument outside {!App.run}. *)
