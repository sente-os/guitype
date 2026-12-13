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

external font_size : unit -> float = "gui_font_size"

external text_width : string -> float -> bool -> face -> float
  = "gui_text_width"

external field_height : unit -> float = "gui_field_height"
external copy : string -> unit = "gui_clipboard_copy"
external flag : string -> bool -> bool = "gui_setting_get"
external set_flag : string -> bool -> (unit, string) result = "gui_setting_set"
external text : string -> string -> string = "gui_setting_get_text"

external set_text : string -> string -> (unit, string) result
  = "gui_setting_set_text"

let settings = { flag; set_flag; text; set_text }

external date : int64 -> string = "gui_locale_date"
external time : clock -> int64 -> string = "gui_locale_time"

external time_parts : clock -> int -> string * (part * int * int) list
  = "gui_locale_time_parts"

external month : int -> int -> string = "gui_locale_month"
external first_weekday : unit -> int = "gui_locale_first_weekday"
external weekday : int -> bool -> string = "gui_locale_weekday"
external country : unit -> string = "gui_locale_country"
external activate : string -> bool = "gui_program_activate"

external start : string -> string list -> (unit, string) result
  = "gui_program_start"

external begin_download : unit -> int = "gui_download_begin"
external cancel_download : int -> unit = "gui_download_cancel"

external download : int -> string -> string -> int -> (outcome, string) result
  = "gui_download"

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

  external read_attribute : string -> string -> raw option
    = "gui_attribute_read"

  external write_attribute : string -> string -> raw -> (unit, string) result
    = "gui_attribute_write"

  external copy_attribute : string -> string -> string -> (unit, string) result
    = "gui_attribute_copy"

  external remove_attribute : string -> string -> (unit, string) result
    = "gui_attribute_remove"

  external install_type :
    string ->
    string ->
    string ->
    string ->
    (string * string * kind * bool * float * bool) array ->
    (unit, string) result = "gui_type_install_bytecode" "gui_type_install"

  external set_rule : string -> string -> (unit, string) result
    = "gui_type_set_rule"

  external claim_type : string -> string -> (unit, string) result
    = "gui_type_claim"

  external type_of_file : string -> string option = "gui_type_of_file"
  external set_type : string -> string -> (unit, string) result = "gui_type_set"
  external find_folder : folder -> string = "gui_folder_find"
  external move_to_trash : string -> (unit, string) result = "gui_trash_move"

  external show_in_tracker : string -> (unit, string) result
    = "gui_tracker_show"

  external set_signature : string -> string -> (unit, string) result
    = "gui_app_file_set_signature"

  external is_background : string -> bool = "gui_app_file_is_background"

  external add_to_deskbar : string -> string -> (unit, string) result
    = "gui_deskbar_add"

  external remove_from_deskbar : string -> (unit, string) result
    = "gui_deskbar_remove"

  external deskbar_frame : unit -> float * float * float * float
    = "gui_deskbar_frame"

  external has_thumbnail : string -> bool = "gui_thumbnail_valid"

  external set_thumbnail : string -> string -> (unit, string) result
    = "gui_thumbnail_set"

  external notify :
    string -> string -> string -> string -> (unit, string) result
    = "gui_notification_show"

  external read_message : string -> (message, string) result
    = "gui_message_read"

  external write_message : string -> message -> (unit, string) result
    = "gui_message_write"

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

  external keyrings : unit -> (string list, keystore_failure) result
    = "gui_keystore_keyrings"

  external keys : string -> (key list, keystore_failure) result
    = "gui_keystore_keys"

  external add_key : string -> key -> (unit, keystore_failure) result
    = "gui_keystore_add"

  external remove_key : string -> key -> (unit, keystore_failure) result
    = "gui_keystore_remove"

  external key_applications : string -> (string list, keystore_failure) result
    = "gui_keystore_applications"

  external remove_key_application :
    string -> string -> (unit, keystore_failure) result
    = "gui_keystore_remove_application"
end
