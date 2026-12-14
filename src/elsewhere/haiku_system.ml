let absent = Error "only on Haiku"

type raw =
  | Raw_string of string
  | Raw_int32 of int32
  | Raw_int64 of int64
  | Raw_time of int64

type kind = String | Int32 | Int64 | Time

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
let install_type _name _description _long_description _app _attributes = absent
let set_rule _name _rule = absent
let claim_type _name _app = absent
let type_of_file _path = None
let set_type _path _name = absent
let set_signature _path _signature = absent
let is_background _path = false
let add_to_deskbar _name _path = absent
let remove_from_deskbar _name = absent
let deskbar_frame () = (0., 0., 0., 0.)
let has_thumbnail _path = false
let set_thumbnail _path _picture = absent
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
