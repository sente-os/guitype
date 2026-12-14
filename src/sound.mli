(** A program's sounds, as the system's sound events: each is listed by its name
    among every program's, where a person gives it another file or none, as
    Haiku's Sounds preferences do. *)

type t

val event : string -> file:string -> t
(** [event name ~file] is the sound event [name], listed with [file] as its
    sound if it is not listed yet; one listed keeps the sound the person gave
    it, a file or none. Name it so that it is known among other programs'
    events, as "Solitaire: card placed". It cannot fail: an event that cannot be
    listed is logged, and plays nothing. *)

val play : t -> unit
(** Plays the event's sound, if it has one, on a thread of its own, and returns
    at once, never waiting for the system. *)
