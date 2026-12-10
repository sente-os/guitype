external date_raw : int64 -> string = "gui_locale_date"

let date t = date_raw (Int64.of_float (Float.round (Ptime.to_float_s t)))

external first_weekday_index : unit -> int = "gui_locale_first_weekday"
external weekday_of : int -> bool -> string = "gui_locale_weekday"
type clock = System | Twelve_hours | Twenty_four_hours

external time_of : clock -> int64 -> string = "gui_locale_time"
external month_of : int -> int -> string = "gui_locale_month"

let first_weekday () : Ptime.weekday =
  match first_weekday_index () with
  | 2 -> `Tue
  | 3 -> `Wed
  | 4 -> `Thu
  | 5 -> `Fri
  | 6 -> `Sat
  | 7 -> `Sun
  | _ -> `Mon

let place : Ptime.weekday -> int = function
  | `Mon -> 1
  | `Tue -> 2
  | `Wed -> 3
  | `Thu -> 4
  | `Fri -> 5
  | `Sat -> 6
  | `Sun -> 7

let weekday day = weekday_of (place day) true
let weekday_initial day = weekday_of (place day) false
let time ?(clock = System) t = time_of clock (Int64.of_float (Float.round (Ptime.to_float_s t)))

let month ((year, month, _) : Ptime.date) = month_of year month

external country_code : unit -> string = "gui_locale_country"

let country () = match country_code () with "" -> None | code -> Some code
