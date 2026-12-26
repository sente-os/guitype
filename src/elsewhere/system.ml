type face = Regular | Italic | Fixed
type font_height = { ascent : float; descent : float; capitals : float }
type clock = System | Twelve_hours | Twenty_four_hours
type part = Hour | Minute | Half

type settings = {
  flag : string -> bool -> bool;
  set_flag : string -> bool -> (unit, string) result;
  text : string -> string -> string;
  set_text : string -> string -> (unit, string) result;
}

let absent = Error "only on Haiku"

let letters text =
  String.fold_left
    (fun n c -> if Char.code c land 0xc0 = 0x80 then n else n + 1)
    0 text

let font_size () = 10.

let font_height size _bold (_ : face) =
  { ascent = size; descent = size /. 4.; capitals = size *. 0.7 }

let text_width text size _bold (_ : face) =
  Float.of_int (letters text) *. size /. 2.

let field_height () = 2.
let field_border () = 2.
let copy (_ : string) = ()

let settings =
  {
    flag = (fun _name default -> default);
    set_flag = (fun _name _answer -> absent);
    text = (fun _name default -> default);
    set_text = (fun _name _text -> absent);
  }

let month_name = function
  | 1 -> "January"
  | 2 -> "February"
  | 3 -> "March"
  | 4 -> "April"
  | 5 -> "May"
  | 6 -> "June"
  | 7 -> "July"
  | 8 -> "August"
  | 9 -> "September"
  | 10 -> "October"
  | 11 -> "November"
  | _ -> "December"

let month year month = Printf.sprintf "%s %d" (month_name month) year
let first_weekday () = 1

let weekday_name = function
  | 1 -> "Monday"
  | 2 -> "Tuesday"
  | 3 -> "Wednesday"
  | 4 -> "Thursday"
  | 5 -> "Friday"
  | 6 -> "Saturday"
  | _ -> "Sunday"

let weekday day full =
  let name = weekday_name day in
  if full then name else String.sub name 0 1

let country () = ""

let time_parts clock minutes =
  let hour = minutes / 60 in
  let shown, half =
    match clock with
    | Twelve_hours ->
        (((hour + 11) mod 12) + 1, if hour < 12 then " AM" else " PM")
    | System | Twenty_four_hours -> (hour, "")
  in
  let text = Printf.sprintf "%d:%02d%s" shown (minutes mod 60) half in
  let colon = String.length (Int.to_string shown) in
  let parts = [ (Hour, 0, colon); (Minute, colon + 1, colon + 3) ] in
  ( text,
    match clock with
    | Twelve_hours -> parts @ [ (Half, colon + 4, colon + 6) ]
    | System | Twenty_four_hours -> parts )

let date_time seconds =
  Option.map Ptime.to_date_time (Ptime.of_float_s (Int64.to_float seconds))

let date seconds =
  match date_time seconds with
  | None -> ""
  | Some ((year, month, day), _) ->
      Printf.sprintf "%d %s %d" day (String.sub (month_name month) 0 3) year

let time clock seconds =
  match date_time seconds with
  | None -> ""
  | Some (_, ((hour, minute, _), _)) ->
      fst (time_parts clock ((hour * 60) + minute))

let free_space (_ : string) = None
let installed (_ : string) = false
let activate (_ : string) = false
let start (_ : string) (_ : string list) = absent
let send _id _name (_ : Message.t) = absent
let reply _sender _name (_ : Message.t) = absent

type folder = Settings | Cache | Data | System_data | Home

let find_folder folder =
  Ok
    (Filename.concat
       (Filename.get_temp_dir_name ())
       (match folder with
       | Settings -> "settings"
       | Cache -> "cache"
       | Data -> "data"
       | System_data -> "system data"
       | Home -> "home"))

let find_installation () = absent
let move_to_trash _path = absent
let reveal _path = absent
let notify _id _title _text _opens = absent
let add_sound _name _file = Ok ()
let play_sound _name = Ok ()
let open_url _url = absent
let log (_ : Logs.level) (_ : string) = ()
let start_log () = ()
let command key = "Alt+" ^ key
let systems = "Haiku"
