(** What {!Guitype_haiku} asks of the system: attributes, file types, the
    Deskbar, thumbnails, message files, live queries and the key store. Each
    [Error] says what failed and why. [elsewhere/] stands in where there is no
    Haiku: each fails, or finds nothing. *)

(** An attribute's value as it is kept; a [Raw_time] is seconds after 1970 UTC.
*)
type raw =
  | Raw_string of string
  | Raw_int32 of int32
  | Raw_int64 of int64
  | Raw_time of int64

(** An attribute's type. *)
type kind = String | Int32 | Int64 | Time

val read_attribute : string -> string -> raw option
(** [read_attribute path name] is the file's attribute [name], if it has one of
    these types. *)

val write_attribute : string -> string -> raw -> (unit, string) result
(** [write_attribute path name value] sets the file's attribute [name]. *)

val copy_attribute : string -> string -> string -> (unit, string) result
(** [copy_attribute from into name] copies the attribute, whatever its type. *)

val remove_attribute : string -> string -> (unit, string) result
(** [remove_attribute path name] removes it; [Ok] if there is none. *)

val install_type :
  string ->
  string ->
  string ->
  string ->
  (string * string * kind * bool * float * bool) array ->
  (unit, string) result
(** [install_type name description long_description app attributes] installs the
    file type or updates it, as {!Guitype_haiku.File_type.install} says; an
    empty [long_description] leaves it as it is. Each attribute is its name,
    label, kind, whether it is shown, its width in ems and whether it is
    indexed. *)

val set_rule : string -> string -> (unit, string) result
(** [set_rule name rule] sets the file type's sniffer rule. *)

val claim_type : string -> string -> (unit, string) result
(** [claim_type name app] does what {!Guitype_haiku.File_type.claim} says. *)

val type_opener : string -> string option
(** The signature of the program that opens the file type. *)

val set_type_opener : string -> string -> (unit, string) result
(** [set_type_opener name app] has the program [app] open the file type. *)

val type_of_file : string -> string option
(** The file's type, set or guessed. *)

val set_type : string -> string -> (unit, string) result
(** [set_type path name] sets the file's type. *)

val set_signature : string -> string -> (unit, string) result
(** [set_signature path signature] sets the program file's signature. *)

val is_background : string -> bool
(** Whether the program at the path runs in the background. *)

val add_to_deskbar : string -> string -> (unit, string) result
(** [add_to_deskbar name path] does what {!Guitype_haiku.Deskbar.add} says. *)

val remove_from_deskbar : string -> (unit, string) result
(** Takes the item of that name out of the tray; [Ok] if it is not there. *)

val deskbar_frame : unit -> float * float * float * float
(** The Deskbar's left, top, right and bottom on the screen. *)

val has_thumbnail : string -> bool
(** Whether the file has a thumbnail made since it last changed. *)

val set_thumbnail : string -> string -> (unit, string) result
(** [set_thumbnail path picture] does what {!Guitype_haiku.Thumbnail.set} says.
    It blocks, and is called on a thread of its own. *)

val open_query : int -> string list -> string -> int -> unit
(** [open_query id volumes predicate limit] follows the files that match the
    predicate, as {!Guitype_haiku.Query.live} says: each time they change, a
    [Chosen] of [id] gives their paths. Nothing unless the toolkit runs. *)

val close_query : int -> unit
(** Stops following the query of that [id]; nothing if there is none. *)

val read_message : string -> (Guitype.Message.t, string) result
(** The message in the file, without the fields of other types. *)

val write_message : string -> Guitype.Message.t -> (unit, string) result
(** Writes the message into the file, in place of what it held. *)

(** What a key's secret is. *)
type key_kind = Password_key | Data_key | Certificate_key

(** What a key is for. *)
type purpose = Generic | Keyring | Web | Network | Volume

(** Why the key store failed: the person did not let the program in, or another
    reason. *)
type keystore_failure = Refused | Failed of string

type key = {
  kind : key_kind;
  purpose : purpose;
  identifier : string;
  secondary_identifier : string;
  data : string;
}
(** A key; an empty [secondary_identifier] is none. *)

val keyrings : unit -> (string list, keystore_failure) result
(** The keyrings' names. Each of the key store's functions may wait for the
    person, so is called on a thread of its own. *)

val keys : string -> (key list, keystore_failure) result
(** The keys in the keyring. *)

val add_key : string -> key -> (unit, keystore_failure) result
(** [add_key keyring key] adds the key. *)

val remove_key : string -> key -> (unit, keystore_failure) result
(** [remove_key keyring key] removes the key. *)

val key_applications : string -> (string list, keystore_failure) result
(** The signatures of the programs the keyring lets in. *)

val remove_key_application : string -> string -> (unit, keystore_failure) result
(** [remove_key_application keyring signature] stops the keyring letting the
    program in. *)
