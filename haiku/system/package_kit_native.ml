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

external repositories : unit -> (repository list, string) result
  = "package_kit_repositories"

external installed : unit -> (package list, string) result
  = "package_kit_installed"

external files : string list -> package list = "package_kit_files"

external compare_versions : string -> string -> int
  = "package_kit_compare_versions"

external refresh : string -> (unit, string) result = "package_kit_refresh"

external add_repository : string -> (string, string) result
  = "package_kit_add_repository"

external remove_repository : string -> (unit, string) result
  = "package_kit_drop_repository"

type event =
  | Planned of string list * string list
  | Downloading of string * float
  | Finished of string option
  | Applying
  | Declined

external start :
  Unix.file_descr ->
  change ->
  string list ->
  string list ->
  (int, string) result = "package_kit_change_start"

external poll : int -> event list = "package_kit_change_poll"
external decide : int -> bool -> unit = "package_kit_change_decide"
external finish : int -> unit = "package_kit_change_finish"
