type package = {
  name : string;
  version : string;
  summary : string;
  description : string;
  urls : string list;
  provides : string list;
  copyrights : string list;
  licenses : string list;
}

type repository = {
  name : string;
  base_url : string;
  identifier : string;
  packages : package list;
}

type change = Install | Uninstall | Update

let absent = Error "only on Haiku"
let repositories () = absent
let installed () = absent
let files _files = []
let compare_versions = String.compare
let refresh _name = absent
let add_repository _url = absent
let remove_repository _name = absent

type event =
  | Planned of string list * string list
  | Downloading of string * float
  | Finished of string option
  | Applying
  | Declined

let start _wake (_ : change) _names _files = absent
let poll _id = []
let decide _id _proceed = ()
let finish _id = ()
