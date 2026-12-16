(** Other programs: starting them, bringing them to the front, and the messages
    programs send each other. A program is named by its id, the one it gives
    {!App.main}. *)

type error = [ `Launch of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

val installed : string -> bool
(** [installed id] is whether the program is on this computer, running or not,
    as a program that asks another for something knows before it offers it. *)

val activate : string -> bool
(** [activate id] brings the program to the front; [false] if none runs or it
    cannot be. *)

val start : ?arguments:string list -> string -> (unit, [> error ]) result
(** [start path] launches the program at [path] with [arguments], none unless
    given. It is [Ok] too if the program runs already and takes one copy alone.
*)

val open_url : string -> (unit, [> error ]) result
(** Opens the URL in the program the person prefers for it. *)

(** {1 Messages} *)

type sender
(** A program a message came from, to answer. *)

val id : sender -> string
(** The sender's id, or [""] if it has none. *)

type delivery = [ `Undelivered of string ]
(** The message did not reach the program: it could not be started, or it has
    quit. *)

val delivery_to_string : delivery -> string
(** The error, in a sentence. *)

val send : string -> name:string -> Message.t -> (unit, [> delivery ]) result
(** [send id ~name fields] sends the program the message called [name], starting
    it first if it does not run, and waits until it is delivered, so it is
    called in a fiber, as {!App.fork} makes. The answers come to this program's
    {!on_message}. *)

val reply : sender -> name:string -> Message.t -> (unit, [> delivery ]) result
(** [reply sender ~name fields] answers the program a message came from, as many
    times as there are answers, and waits as {!send} does; [`Undelivered] once
    that program has quit. *)

val on_message :
  ?from:string -> (sender -> name:string -> Message.t -> unit) -> unit
(** Calls [f] with each message another program sends this one: with those of
    the program whose id is [from] alone, if given, so a library that asks a
    server hears its answers beside the program's own handler; else with those
    no other handler hears. One handler is heard for each [from], the latest,
    until its owner is disposed.

    @raise Invalid_argument outside {!App.run}. *)
