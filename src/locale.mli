val date : Ptime.t -> string

val country : unit -> string option

val month : Ptime.date -> string

val first_weekday : unit -> Ptime.weekday

val weekday_initial : Ptime.weekday -> string

val weekday : Ptime.weekday -> string

type clock = System | Twelve_hours | Twenty_four_hours

val time : ?clock:clock -> Ptime.t -> string
