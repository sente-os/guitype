let date t = System.date (Int64.of_float (Float.round (Ptime.to_float_s t)))

type clock = System.clock = System | Twelve_hours | Twenty_four_hours


let first_weekday () : Ptime.weekday =
  match System.first_weekday () with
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

let weekday day = System.weekday (place day) true
let weekday_initial day = System.weekday (place day) false
let time ?(clock = System) t = System.time clock (Int64.of_float (Float.round (Ptime.to_float_s t)))

let month ((year, month, _) : Ptime.date) = System.month year month


let country () = match System.country () with "" -> None | code -> Some code
