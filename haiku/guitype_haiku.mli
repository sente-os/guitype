(** What Haiku alone has: attributes, file types, the Deskbar, thumbnails,
    message files, live queries, the key store and Package Kit. A program that
    uses it is Haiku's. Elsewhere it builds, so that it can be tested, and each
    fails, or finds nothing. *)

type error = [ `Storage of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

(** A file's attributes: values kept beside its contents under a name. *)
module Attribute : sig
  (** An attribute's value; a [Time] is kept to the second. *)
  type value =
    | String of string
    | Int32 of int32
    | Int64 of int64
    | Time of Ptime.t

  val read : name:string -> string -> value option
  (** [read ~name path] is the file's attribute [name], if it has one of these
      types. *)

  val write : name:string -> string -> value -> (unit, [> error ]) result
  (** [write ~name path value] sets the file's attribute [name]. *)

  val remove : name:string -> string -> (unit, [> error ]) result
  (** [remove ~name path] removes the file's attribute [name]; [Ok] if it has
      none. *)

  val copy : from:string -> into:string -> string -> (unit, [> error ]) result
  (** [copy ~from ~into name] copies the attribute [name], whatever its type,
      from one file to the other. *)
end

(** File types, as the system knows them. *)
module File_type : sig
  (** An attribute's type. *)
  type kind = String | Int32 | Int64 | Time

  type attribute = {
    name : string;
    label : string;
    kind : kind;
    shown : bool;
    width : float;
    indexed : bool;
  }
  (** An attribute files of a type have: its [name], the [label] the file
      manager heads its column with, its [kind], whether that column is [shown]
      at first and how many ems [width] it is, and whether it is [indexed] so
      that queries find it. *)

  val install :
    string ->
    description:string ->
    ?long_description:string ->
    app:string ->
    ?rule:string ->
    attributes:attribute list ->
    unit ->
    (unit, [> error ]) result
  (** [install name ~description ~app ~attributes ()] installs the file type
      [name], or updates it: its descriptions, the program whose signature is
      [app] to open it, the sniffer [rule] that recognises its files, and its
      attributes. An indexed attribute is indexed on the boot volume.

      @raise Invalid_argument outside {!Guitype.App.run}. *)

  val claim : string -> app:string -> (unit, [> error ]) result
  (** [claim name ~app] installs the file type [name] if it is missing, and
      makes the program whose signature is [app] open it, unless one that is
      installed does. *)

  val opener : string -> string option
  (** The signature of the program that opens files of the type, whether or not
      it is installed; [None] if none was set. *)

  val set_opener : string -> app:string -> (unit, [> error ]) result
  (** [set_opener name ~app] makes the program whose signature is [app] open the
      files of the type [name], whatever opened them before. An address is
      opened by the type [application/x-vnd.Be.URL.] and its scheme. *)

  val of_file : string -> string option
  (** The file's type, as it is set or as the system guesses it; [None] if there
      is no such file, or no guess. *)

  val set : type_:string -> string -> (unit, [> error ]) result
  (** [set ~type_ path] sets the file's type. *)
end

(** A program's file. *)
module App_file : sig
  val set_signature : signature:string -> string -> (unit, [> error ]) result
  (** [set_signature ~signature path] sets the signature of the program at
      [path]. *)

  val is_background : string -> bool
  (** Whether the program at the path runs in the background, with no Deskbar
      entry; [false] if it is not a program. *)
end

(** The Deskbar's tray. *)
module Deskbar : sig
  val add : name:string -> string -> (unit, [> error ]) result
  (** [add ~name path] puts the item of the program at [path] in the tray,
      unless an item [name] is there already, and keeps it there until
      [remove name]: Deskbar drops an item when its file is replaced, as an
      update of its package replaces it, and the item is then made again from
      the new file. *)

  val remove : string -> (unit, [> error ]) result
  (** Takes the item of that name out of the tray; [Ok] if it is not there. *)

  val frame : unit -> Guitype.Drawing.rect
  (** Where the Deskbar is on the screen. *)
end

(** A picture of a file the file manager shows as its icon. *)
module Thumbnail : sig
  val set : string -> picture:string -> (unit, [> error ]) result
  (** [set path ~picture] makes the picture in the file [picture], fitted to 128
      pixels, the thumbnail of the file [path]. *)

  val valid : string -> bool
  (** Whether the file has a thumbnail made since it last changed. *)
end

(** A file holding a {!Guitype.Message}, as programs keep their settings. *)
module Message : sig
  (** A field's value. [Rect] is left, top, right and bottom. *)
  type value = Guitype.Message.value =
    | String of string
    | Int32 of int32
    | Int64 of int64
    | Bool of bool
    | Float of float
    | Rect of float * float * float * float
    | Message of t

  and t = (string * value) list
  (** The fields, named and in order; a name may hold several values. *)

  val read : string -> (t, [> error ]) result
  (** The message in the file, without the fields of other types. *)

  val write : string -> t -> (unit, [> error ]) result
  (** Writes the message into the file, in place of what it held. *)

  val find : string -> t -> value list
  (** The values of the fields of that name, in order. *)
end

(** Queries over the files' attributes. *)
module Query : sig
  val live :
    volumes:string list ->
    ?limit:int ->
    string option Guitype.Reactive.accessor ->
    string list Guitype.Reactive.accessor
  (** [live ~volumes predicate] is the paths of the files that match the
      predicate on the volumes the paths [volumes] are on, at most [limit], and
      follows them as files come, go and change. It is empty while the predicate
      is [None].

      @raise Invalid_argument outside {!Guitype.App.run}. *)

  val holds : attribute:string -> string -> string
  (** [holds ~attribute text] is the predicate that the attribute contains
      [text], whatever its case. *)
end

(** The key store: the person's keyrings, their keys, and the programs each lets
    in. The person is asked before a program is let in, so each waits for them,
    in a thread of its own. *)
module Keystore : sig
  type error = [ `Keystore of [ `Refused | `Failed of string ] ]
  (** [`Refused] if the person does not let the program in. *)

  val error_to_string : error -> string
  (** The error, in a sentence. *)

  (** What a key is for. *)
  type purpose = Generic | Keyring | Web | Network | Volume

  (** A key's secret: a password, other data, or a certificate. *)
  type secret = Password of string | Data of string | Certificate of string

  type key = {
    purpose : purpose;
    identifier : string;
    secondary_identifier : string option;
    secret : secret;
  }
  (** A key: what it is for, the names it is found by, the second only if it has
      one, and its secret. *)

  val keyrings : unit -> (string list, [> error ]) result
  (** The keyrings' names. *)

  val keys : string -> (key list, [> error ]) result
  (** The keys in the keyring. *)

  val add : keyring:string -> key -> (unit, [> error ]) result
  (** Adds the key to the keyring. *)

  val remove : keyring:string -> key -> (unit, [> error ]) result
  (** Removes the key from the keyring. *)

  val applications : string -> (string list, [> error ]) result
  (** The signatures of the programs the keyring lets in. *)

  val remove_application : keyring:string -> string -> (unit, [> error ]) result
  (** [remove_application ~keyring signature] stops the keyring letting the
      program in. *)
end

module Package_kit = Package_kit
