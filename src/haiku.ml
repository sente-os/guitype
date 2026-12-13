module S = System.Haiku

type error = [ `Storage of string ]

let error_to_string (`Storage message) = "the file system: " ^ message

let storage result = Result.map_error (fun message -> `Storage message) result

module Attribute = struct
  type value = String of string | Int32 of int32 | Int64 of int64 | Time of Ptime.t

  let read ~name path =
    match S.read_attribute path name with
    | None -> None
    | Some (S.Raw_string s) -> Some (String s)
    | Some (Raw_int32 n) -> Some (Int32 n)
    | Some (Raw_int64 n) -> Some (Int64 n)
    | Some (Raw_time seconds) ->
        Option.map (fun t -> Time t) (Ptime.of_span (Ptime.Span.of_int_s (Int64.to_int seconds)))

  let write ~name path value =
    let raw =
      match value with
      | String s -> S.Raw_string s
      | Int32 n -> Raw_int32 n
      | Int64 n -> Raw_int64 n
      | Time t -> Raw_time (Int64.of_float (Float.round (Ptime.to_float_s t)))
    in
    storage (S.write_attribute path name raw)

  let copy ~from ~into name = storage (S.copy_attribute from into name)

  let remove ~name path = storage (S.remove_attribute path name)
end

module File_type = struct
  type kind = S.kind = String | Int32 | Int64 | Time

  type attribute = {
    name : string;
    label : string;
    kind : kind;
    shown : bool;
    width : float;
    indexed : bool;
  }

  let install name ~description ?(long_description = "") ~app ?rule ~attributes () =
    ignore (Ui.current () : Ui.t);
    let ( let* ) = Result.bind in
    let* () =
      storage
        (S.install_type name description long_description app
           (Array.of_list
              (List.map
                 (fun a -> (a.name, a.label, a.kind, a.shown, a.width, a.indexed))
                 attributes)))
    in
    match rule with None -> Ok () | Some rule -> storage (S.set_rule name rule)

  let claim name ~app = storage (S.claim_type name app)
  let of_file = S.type_of_file
  let set ~type_ path = storage (S.set_type path type_)
end

module Folder = struct
  type t = S.folder = Settings | Cache | Data | System_data

  let find = S.find_folder
end

module Trash = struct
  let move path = storage (S.move_to_trash path)
end

module Tracker = struct
  let show path = storage (S.show_in_tracker path)
end

module App_file = struct
  let set_signature ~signature path = storage (S.set_signature path signature)
  let is_background = S.is_background
end

module Deskbar = struct
  let frame () : App.frame =
    let left, top, right, bottom = S.deskbar_frame () in
    { left; top; right; bottom }

  let add ~name path = storage (S.add_to_deskbar name path)
  let remove name = storage (S.remove_from_deskbar name)
end

module Thumbnail = struct
  let valid = S.has_thumbnail

  let set path ~picture =
    storage (Eio_unix.run_in_systhread (fun () -> S.set_thumbnail path picture))
end

module Notification = struct
  let show ?(id = "") ~title ?(opens = "") text = storage (S.notify id title text opens)
end

module Message = struct
  type value = S.value =
    | String of string
    | Int32 of int32
    | Int64 of int64
    | Bool of bool
    | Float of float
    | Rect of float * float * float * float
    | Message of t

  and t = (string * value) list

  let read path = storage (S.read_message path)
  let write path t = storage (S.write_message path t)

  let find name (t : t) = List.filter_map (fun (n, v) -> if String.equal n name then Some v else None) t
end

module Query = struct
  let special c = String.contains "*?[]\"\\" c

  let holds ~attribute text =
    let b = Buffer.create (String.length text * 4) in
    String.iter
      (fun c ->
        let lower = Char.lowercase_ascii c and upper = Char.uppercase_ascii c in
        if not (Char.equal lower upper) then (
          Buffer.add_char b '[';
          Buffer.add_char b lower;
          Buffer.add_char b upper;
          Buffer.add_char b ']')
        else (
          if special c then Buffer.add_char b '\\';
          Buffer.add_char b c))
      text;
    Printf.sprintf "%s==\"*%s*\"" attribute (Buffer.contents b)

  let all = Int32.to_int Int32.max_int

  let live ~volumes ?(limit = all) predicate =
    let ui = Ui.current () in
    let paths, set_paths = Reactive.create_signal [] in
    Reactive.create_effect (fun () ->
        match Reactive.get predicate with
        | None -> Reactive.set set_paths []
        | Some predicate ->
            let id = Ui.fresh ui in
            Ui.handle ui id (On_chosen (Reactive.set set_paths));
            Ui.push ui (Query_open (id, volumes, predicate, limit));
            Reactive.on_cleanup (fun () -> Ui.push ui (Query_close id)));
    paths
end

module Keystore = struct
  type error = [ `Keystore of [ `Refused | `Failed of string ] ]

  let error_to_string (`Keystore reason) =
    match reason with
    | `Refused -> "the key store: not let in"
    | `Failed message -> "the key store: " ^ message

  type purpose = S.purpose = Generic | Keyring | Web | Network | Volume
  type secret = Password of string | Data of string | Certificate of string

  type key = {
    purpose : purpose;
    identifier : string;
    secondary_identifier : string option;
    secret : secret;
  }

  let call f =
    match Eio_unix.run_in_systhread f with
    | Ok v -> Ok v
    | Error S.Refused -> Error (`Keystore `Refused)
    | Error (S.Failed message) -> Error (`Keystore (`Failed message))

  let of_raw (k : S.key) =
    let secondary_identifier =
      if String.equal k.secondary_identifier "" then None else Some k.secondary_identifier
    in
    let secret =
      match k.kind with
      | Password_key -> Password k.data
      | Data_key -> Data k.data
      | Certificate_key -> Certificate k.data
    in
    { purpose = k.purpose; identifier = k.identifier; secondary_identifier; secret }

  let to_raw key : S.key =
    let kind, data =
      match key.secret with
      | Password p -> (S.Password_key, p)
      | Data d -> (Data_key, d)
      | Certificate c -> (Certificate_key, c)
    in
    {
      kind;
      purpose = key.purpose;
      identifier = key.identifier;
      secondary_identifier = Option.value key.secondary_identifier ~default:"";
      data;
    }

  let keyrings () = call S.keyrings
  let keys keyring = Result.map (List.map of_raw) (call (fun () -> S.keys keyring))
  let add ~keyring key = call (fun () -> S.add_key keyring (to_raw key))
  let remove ~keyring key = call (fun () -> S.remove_key keyring (to_raw key))
  let applications keyring = call (fun () -> S.key_applications keyring)
  let remove_application ~keyring signature = call (fun () -> S.remove_key_application keyring signature)
end
