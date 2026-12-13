type error = [ `Storage of string ]

val error_to_string : error -> string

module Attribute : sig
  type value =
    | String of string
    | Int32 of int32
    | Int64 of int64
    | Time of Ptime.t

  val read : name:string -> string -> value option

  val write : name:string -> string -> value -> (unit, [> error ]) result

  val remove : name:string -> string -> (unit, [> error ]) result

  val copy : from:string -> into:string -> string -> (unit, [> error ]) result
end

module File_type : sig
  type kind = String | Int32 | Int64 | Time

  type attribute = {
    name : string;
    label : string;
    kind : kind;
    shown : bool;
    width : float;
    indexed : bool;
  }

  val install :
    string ->
    description:string ->
    ?long_description:string ->
    app:string ->
    ?rule:string ->
    attributes:attribute list ->
    unit ->
    (unit, [> error ]) result

  val claim : string -> app:string -> (unit, [> error ]) result

  val of_file : string -> string option

  val set : type_:string -> string -> (unit, [> error ]) result
end

module Folder : sig
  type t =
    | Settings
    | Cache
    | Data
    | System_data

  val find : t -> string
end

module Trash : sig
  val move : string -> (unit, [> error ]) result
end

module Tracker : sig
  val show : string -> (unit, [> error ]) result
end

module App_file : sig
  val set_signature : signature:string -> string -> (unit, [> error ]) result

  val is_background : string -> bool
end

module Deskbar : sig
  val add : name:string -> string -> (unit, [> error ]) result

  val remove : string -> (unit, [> error ]) result

  val frame : unit -> App.frame
end

module Notification : sig
  val show :
    ?id:string -> title:string -> ?opens:string -> string -> (unit, [> error ]) result
end

module Thumbnail : sig
  val set : string -> picture:string -> (unit, [> error ]) result

  val valid : string -> bool
end

module Message : sig
  type value =
    | String of string
    | Int32 of int32
    | Int64 of int64
    | Bool of bool
    | Float of float
    | Rect of float * float * float * float
    | Message of t

  and t = (string * value) list

  val read : string -> (t, [> error ]) result

  val write : string -> t -> (unit, [> error ]) result

  val find : string -> t -> value list
end

module Query : sig
  val live :
    volumes:string list ->
    ?limit:int ->
    string option Reactive.accessor ->
    string list Reactive.accessor

  val holds : attribute:string -> string -> string
end

module Keystore : sig
  type error = [ `Keystore of [ `Refused | `Failed of string ] ]

  val error_to_string : error -> string

  type purpose = Generic | Keyring | Web | Network | Volume
  type secret = Password of string | Data of string | Certificate of string

  type key = {
    purpose : purpose;
    identifier : string;
    secondary_identifier : string option;
    secret : secret;
  }

  val keyrings : unit -> (string list, [> error ]) result

  val keys : string -> (key list, [> error ]) result

  val add : keyring:string -> key -> (unit, [> error ]) result

  val remove : keyring:string -> key -> (unit, [> error ]) result

  val applications : string -> (string list, [> error ]) result

  val remove_application : keyring:string -> string -> (unit, [> error ]) result
end
