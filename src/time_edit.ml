type part = Hour | Minute | Half

external written_raw : Locale.clock -> int -> string * (int * int * int) list
  = "gui_locale_time_parts"

let written clock minutes =
  let text, parts = written_raw clock minutes in
  ( text,
    List.filter_map
      (fun (part, start, stop) ->
        match part with
        | 0 -> Some (Hour, start, stop)
        | 1 -> Some (Minute, start, stop)
        | 2 -> Some (Half, start, stop)
        | _ -> None)
      parts )

let half_day = 12 * 60
let day = 2 * half_day

type t = {
  minutes : int;
  at : int;
  typed : int option;
}

let set t minutes = { t with minutes = ((minutes mod day) + day) mod day; typed = None }
let make minutes = set { minutes = 0; at = 0; typed = None } minutes

let go ~parts t at =
  { t with typed = None; at = (if at >= 0 && at < List.length parts then at else t.at) }

let part ~parts t = Option.value (List.nth_opt parts t.at) ~default:Hour

let step ~parts t by =
  let every = 5 in
  match part ~parts t with
  | Hour -> set t (t.minutes + (by * 60))
  | Minute when by > 0 -> set t (((t.minutes / every) + 1) * every)
  | Minute -> set t ((((t.minutes + every - 1) / every) - 1) * every)
  | Half -> set t (t.minutes + half_day)

let page ~parts t by =
  let size = match part ~parts t with Hour -> 2 * 60 | Minute -> 15 | Half -> half_day in
  set t (t.minutes + (by * size))

let is_half = function Half -> true | Hour | Minute -> false

let digit ~parts t d =
  let joined most =
    match t.typed with
    | Some first when (first * 10) + d <= most -> ((first * 10) + d, true)
    | Some _ | None -> (d, false)
  in
  let next t ~number ~whole =
    if whole then go ~parts t (t.at + 1) else { t with typed = Some number }
  in
  match part ~parts t with
  | Half -> t
  | Minute ->
      let number, second = joined 59 in
      next (set t (t.minutes - (t.minutes mod 60) + number)) ~number ~whole:(second || d > 5)
  | Hour ->
      let number, second = joined 23 in
      let twelve = List.exists is_half parts in
      let hour =
        if twelve && number >= 1 && number <= 12 then
          (number mod 12) + if t.minutes >= half_day then 12 else 0
        else number
      in
      let timed =
        if twelve && number = 0 && not second then t
        else set t ((hour * 60) + (t.minutes mod 60))
      in
      next timed ~number ~whole:(second || d > if twelve then 1 else 2)

let typed ~parts t = function
  | '0' .. '9' as c -> digit ~parts t (Char.code c - Char.code '0')
  | ':' | '.' | ' ' -> go ~parts t (t.at + 1)
  | 'a' | 'A' -> set t (t.minutes mod half_day)
  | 'p' | 'P' -> set t ((t.minutes mod half_day) + half_day)
  | _ -> t
