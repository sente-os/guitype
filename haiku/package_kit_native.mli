(** What {!Package_kit} asks of Haiku's Package Kit. [elsewhere/] stands in
    where there is no Haiku: each fails, or finds nothing. *)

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
(** {!Package_kit.package}, which says what each field is. *)

type repository = {
  name : string;
  base_url : string;
  identifier : string;
  packages : package list;
}
(** {!Package_kit.repository}, which says what each field is. *)

type change = Install | Uninstall | Update

val repositories : unit -> (repository list, string) result
(** The configured repositories. *)

val installed : unit -> (package list, string) result
(** The packages active in the system and in the person's home. *)

val files : string list -> package list
(** The packages in package files. *)

val compare_versions : string -> string -> int
(** Package Kit's order of two versions; elsewhere, their order as text. *)

val refresh : string -> (unit, string) result
(** Fetches the repository's cache. It blocks, as {!add_repository} and
    {!remove_repository} do, and is called on a thread of its own. *)

val add_repository : string -> (string, string) result
(** Adds the repository at that URL and refreshes it: its name. *)

val remove_repository : string -> (unit, string) result
(** Drops the repository of that name. *)

(** What happened to a change, in the order of the C++'s [Kind]: those with
    fields first. [Planned] is what it installs and what it uninstalls, and
    waits for {!decide}; [Finished] is why it failed, if it did. *)
type event =
  | Planned of string list * string list
  | Downloading of string * float
  | Finished of string option
  | Applying
  | Declined

val start :
  Unix.file_descr ->
  change ->
  string list ->
  string list ->
  (int, string) result
(** [start wake change names files] begins the change on a thread of its own and
    gives its number. [files] are package files it may take too. A byte is
    written to [wake] whenever events wait for {!poll}. *)

val poll : int -> event list
(** The change's events since the last poll, oldest first. *)

val decide : int -> bool -> unit
(** Answers its [Planned]: whether it goes on. *)

val finish : int -> unit
(** Waits for the change's thread to end and forgets it. One still waiting for
    {!decide} is declined. *)
