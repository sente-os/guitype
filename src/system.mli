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

val font_size : unit -> float
val text_width : string -> float -> bool -> face -> float
val field_height : unit -> float
val copy : string -> unit
val settings : settings
val date : int64 -> string
val time : clock -> int64 -> string
val time_parts : clock -> int -> string * (part * int * int) list
val month : int -> int -> string
val first_weekday : unit -> int
val weekday : int -> bool -> string
val country : unit -> string
val activate : string -> bool
val start : string -> string list -> (unit, string) result
val begin_download : unit -> int
val cancel_download : int -> unit
val download : int -> string -> string -> int -> (outcome, string) result

module Haiku : sig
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

  val read_attribute : string -> string -> raw option
  val write_attribute : string -> string -> raw -> (unit, string) result
  val copy_attribute : string -> string -> string -> (unit, string) result
  val remove_attribute : string -> string -> (unit, string) result

  val install_type :
    string ->
    string ->
    string ->
    string ->
    (string * string * kind * bool * float * bool) array ->
    (unit, string) result

  val set_rule : string -> string -> (unit, string) result
  val claim_type : string -> string -> (unit, string) result
  val type_of_file : string -> string option
  val set_type : string -> string -> (unit, string) result
  val find_folder : folder -> string
  val move_to_trash : string -> (unit, string) result
  val show_in_tracker : string -> (unit, string) result
  val set_signature : string -> string -> (unit, string) result
  val is_background : string -> bool
  val add_to_deskbar : string -> string -> (unit, string) result
  val remove_from_deskbar : string -> (unit, string) result
  val deskbar_frame : unit -> float * float * float * float
  val has_thumbnail : string -> bool
  val set_thumbnail : string -> string -> (unit, string) result
  val notify : string -> string -> string -> string -> (unit, string) result
  val read_message : string -> (message, string) result
  val write_message : string -> message -> (unit, string) result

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

  val keyrings : unit -> (string list, keystore_failure) result
  val keys : string -> (key list, keystore_failure) result
  val add_key : string -> key -> (unit, keystore_failure) result
  val remove_key : string -> key -> (unit, keystore_failure) result
  val key_applications : string -> (string list, keystore_failure) result

  val remove_key_application :
    string -> string -> (unit, keystore_failure) result
end
