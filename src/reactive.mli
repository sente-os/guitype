(** Values that change, and the code that follows them. An effect or a memo
    tracks what it reads, and runs again when one of those changes. It is owned
    by the effect, memo or root it is made in: when that runs again or is
    disposed, what it owns is disposed first, and their cleanups run. Each
    domain has its own.

    An effect, a memo, a cleanup, and what {!untrack}, {!detach} and
    {!create_root} run, never wait: a fiber that waits there raises
    [Invalid_argument], and what waits goes in {!App.fork}. *)

(** A value given once, never followed. *)
type 'a fixed = Const of 'a [@@unboxed]

(** A value, fixed, or read anew each time by its function. *)
type 'a accessor = Const of 'a | Derived of (unit -> 'a)

type 'a setter
(** What changes a signal. *)

val create_signal : ?equals:('a -> 'a -> bool) -> 'a -> 'a accessor * 'a setter
(** A value that changes when it is set, and how to set it. A value [equals] the
    one held, by default the same in memory, changes nothing. *)

val get : 'a accessor -> 'a
(** Its value. Read in an effect or a memo, a signal or a memo is tracked. *)

val fixed : 'a fixed -> 'a
(** Its value. *)

val set : 'a setter -> 'a -> unit
(** Sets the signal. What tracks it runs again before [set] returns, unless in a
    {!batch}; the first exception of theirs is raised here, once they have all
    run.

    @raise Invalid_argument
      if an effect sets what makes it run again, without end: more than a
      thousand times. *)

val update : 'a setter -> ('a -> 'a) -> unit
(** Sets the signal to the function of its value, as {!set} does.

    @raise Invalid_argument as {!set} does. *)

val create_memo : ?equals:('a -> 'a -> bool) -> (unit -> 'a) -> 'a accessor
(** A value computed now by [f], and again whenever what it read changes. What
    reads it runs again only when the value no longer [equals] the last, by
    default the same in memory.

    @raise Invalid_argument as {!set} does, or if [f] waits. *)

val create_effect : (unit -> unit) -> unit
(** Runs [f] now, and again whenever what it read changes.

    @raise Invalid_argument as {!set} does, or if [f] waits. *)

val batch : (unit -> 'a) -> 'a
(** Runs [f], and what its changes make run only once it returns, each once. If
    [f] waits, the batch ends there.

    @raise Invalid_argument as {!set} does. *)

val untrack : (unit -> 'a) -> 'a
(** Runs [f] without tracking what it reads; what it makes is owned as usual.

    @raise Invalid_argument if [f] waits. *)

val detach : (unit -> 'a) -> 'a
(** Runs [f] without tracking what it reads, and without an owner: what it makes
    is never disposed with the current one.

    @raise Invalid_argument if [f] waits. *)

val on_cleanup : (unit -> unit) -> unit
(** Runs [f] when the current owner runs again or is disposed; nothing outside
    an owner. *)

val create_root : ((unit -> unit) -> 'a) -> 'a
(** Runs [f], giving it the function that disposes what it makes, which lives
    until that is called. [f] may wait, but not inside an effect or a view. *)
