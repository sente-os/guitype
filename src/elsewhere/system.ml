type face = Regular | Italic | Fixed
type clock = System | Twelve_hours | Twenty_four_hours
type part = Hour | Minute | Half
type outcome = Fetched | Not_found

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

let text_width text size _bold (_ : face) =
  Float.of_int (letters text) *. size /. 2.

let field_height () = 2.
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

let activate (_ : string) = false
let start (_ : string) (_ : string list) = absent
let begin_download () = 0
let cancel_download (_ : int) = ()
let download (_ : int) (_ : string) (_ : string) (_ : int) = absent

module Haiku = struct
  type raw =
    | Raw_string of string
    | Raw_int32 of int32
    | Raw_int64 of int64
    | Raw_time of int64

  type kind = String | Int32 | Int64 | Time
  type folder = Settings | Cache | Data | System_data

  type value =
    | String of string
    | Int32 of int32
    | Int64 of int64
    | Bool of bool
    | Float of float
    | Rect of float * float * float * float
    | Message of message

  and message = (string * value) list

  let read_attribute _path _name = None
  let write_attribute _path _name (_ : raw) = absent
  let copy_attribute _from _into _name = absent
  let remove_attribute _path _name = absent

  let install_type _name _description _long_description _app _attributes =
    absent

  let set_rule _name _rule = absent
  let claim_type _name _app = absent
  let type_of_file _path = None
  let set_type _path _name = absent

  let find_folder folder =
    Filename.concat
      (Filename.get_temp_dir_name ())
      (match folder with
      | Settings -> "settings"
      | Cache -> "cache"
      | Data -> "data"
      | System_data -> "system data")

  let move_to_trash _path = absent
  let show_in_tracker _path = absent
  let set_signature _path _signature = absent
  let is_background _path = false
  let add_to_deskbar _name _path = absent
  let remove_from_deskbar _name = absent
  let deskbar_frame () = (0., 0., 0., 0.)
  let has_thumbnail _path = false
  let set_thumbnail _path _picture = absent
  let notify _id _title _text _opens = absent
  let read_message _path = absent
  let write_message _path (_ : message) = absent

  type key_kind = Password_key | Data_key | Certificate_key
  type purpose = Generic | Keyring | Web | Network | Volume
  type keystore_failure = Refused | Failed of string

  type key = {
    kind : key_kind;
    purpose : purpose;
    identifier : string;
    secondary_identifier : string;
    data : string;
  }

  let not_here = Error (Failed "only on Haiku")
  let keyrings () = not_here
  let keys _keyring = not_here
  let add_key _keyring (_ : key) = not_here
  let remove_key _keyring (_ : key) = not_here
  let key_applications _keyring = not_here
  let remove_key_application _keyring _signature = not_here
end
