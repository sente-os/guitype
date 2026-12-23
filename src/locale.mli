(** Dates and times as the person's locale writes them, in the local time zone.
*)

val date : Ptime.t -> string
(** The day of the instant, in its medium form, such as [13 Dec 2026]. It is
    [""] if it cannot be written. *)

val country : unit -> string option
(** The person's country, as its ISO 3166 code such as [GB], if it is known. *)

val month : Ptime.date -> string
(** The month and year of the date, as a calendar heads it: [December 2026]. It
    is [""] if it cannot be written. *)

val first_weekday : unit -> Ptime.weekday
(** The day a week starts on. *)

val weekday_initial : Ptime.weekday -> string
(** The day's shortest name, as a calendar's column heads it. It is [""] if it
    cannot be written. *)

val weekday : Ptime.weekday -> string
(** The day's name in full. It is [""] if it cannot be written. *)

(** How a time of day is written: as the person's settings say, or always in
    twelve or in twenty-four hours. *)
type clock = System | Twelve_hours | Twenty_four_hours

val time : ?clock:clock -> Ptime.t -> string
(** The time of day of the instant, in hours and minutes, as [clock] writes it,
    [System] unless given. It is [""] if it cannot be written. *)
