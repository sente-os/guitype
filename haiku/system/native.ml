type raw =
  | Raw_string of string
  | Raw_int32 of int32
  | Raw_int64 of int64
  | Raw_time of int64

type kind = String | Int32 | Int64 | Time

external read_attribute : string -> string -> raw option = "gui_attribute_read"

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

external type_opener : string -> string option = "gui_type_opener"

external set_type_opener : string -> string -> (unit, string) result
  = "gui_type_set_opener"

external type_of_file : string -> string option = "gui_type_of_file"
external set_type : string -> string -> (unit, string) result = "gui_type_set"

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

external open_query : int -> string list -> string -> int -> unit
  = "gui_query_open"

external close_query : int -> unit = "gui_query_close"

external read_message : string -> (Guitype.Message.t, string) result
  = "gui_message_read"

external write_message : string -> Guitype.Message.t -> (unit, string) result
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
