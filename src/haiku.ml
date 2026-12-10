type error = [ `Storage of string ]

let error_to_string (`Storage message) = "the file system: " ^ message

type raw = Raw_string of string | Raw_int32 of int32 | Raw_int64 of int64 | Raw_time of int64

external read_raw : string -> string -> raw option = "gui_attribute_read"
external write_raw : string -> string -> raw -> (unit, string) result = "gui_attribute_write"
external copy_raw : string -> string -> string -> (unit, string) result = "gui_attribute_copy"

external remove_raw : string -> string -> (unit, string) result = "gui_attribute_remove"

external install_raw :
  string -> string -> string -> string -> (string * string * int * bool * float * bool) array ->
  (unit, string) result = "gui_type_install_bytecode" "gui_type_install"

external rule_raw : string -> string -> (unit, string) result = "gui_type_set_rule"
external claim_raw : string -> string -> (unit, string) result = "gui_type_claim"
external of_file_raw : string -> string option = "gui_type_of_file"
external set_raw : string -> string -> (unit, string) result = "gui_type_set"

let storage result = Result.map_error (fun message -> `Storage message) result

module Attribute = struct
  type value = String of string | Int32 of int32 | Int64 of int64 | Time of Ptime.t

  let read ~name path =
    match read_raw path name with
    | None -> None
    | Some (Raw_string s) -> Some (String s)
    | Some (Raw_int32 n) -> Some (Int32 n)
    | Some (Raw_int64 n) -> Some (Int64 n)
    | Some (Raw_time seconds) ->
        Option.map (fun t -> Time t) (Ptime.of_span (Ptime.Span.of_int_s (Int64.to_int seconds)))

  let write ~name path value =
    let raw =
      match value with
      | String s -> Raw_string s
      | Int32 n -> Raw_int32 n
      | Int64 n -> Raw_int64 n
      | Time t -> Raw_time (Int64.of_float (Float.round (Ptime.to_float_s t)))
    in
    storage (write_raw path name raw)

  let copy ~from ~into name = storage (copy_raw from into name)

  let remove ~name path = storage (remove_raw path name)
end

module File_type = struct
  type kind = String | Int32 | Int64 | Time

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
    let kind = function String -> 0 | Int32 -> 1 | Int64 -> 2 | Time -> 3 in
    let ( let* ) = Result.bind in
    let* () =
      storage
        (install_raw name description long_description app
           (Array.of_list
              (List.map
                 (fun a -> (a.name, a.label, kind a.kind, a.shown, a.width, a.indexed))
                 attributes)))
    in
    match rule with None -> Ok () | Some rule -> storage (rule_raw name rule)

  let claim name ~app = storage (claim_raw name app)
  let of_file = of_file_raw
  let set ~type_ path = storage (set_raw path type_)
end

module Folder = struct
  type t = Settings | Cache | Data | System_data

  external find_raw : int -> string = "gui_folder_find"

  let find t =
    find_raw (match t with Settings -> 0 | Cache -> 1 | Data -> 2 | System_data -> 3)
end

module Trash = struct
  external move_raw : string -> (unit, string) result = "gui_trash_move"

  let move path = storage (move_raw path)
end

module Tracker = struct
  external show_raw : string -> (unit, string) result = "gui_tracker_show"

  let show path = storage (show_raw path)
end

module App_file = struct
  external set_signature_raw : string -> string -> (unit, string) result
    = "gui_app_file_set_signature"

  let set_signature ~signature path = storage (set_signature_raw path signature)

  external is_background : string -> bool = "gui_app_file_is_background"
end

module Deskbar = struct
  external add_raw : string -> string -> (unit, string) result = "gui_deskbar_add"
  external remove_raw : string -> (unit, string) result = "gui_deskbar_remove"
  external frame_raw : unit -> float * float * float * float = "gui_deskbar_frame"

  let frame () : App.frame =
    let left, top, right, bottom = frame_raw () in
    { left; top; right; bottom }

  let add ~name path = storage (add_raw name path)
  let remove name = storage (remove_raw name)
end

module Thumbnail = struct
  external valid : string -> bool = "gui_thumbnail_valid"
  external set_raw : string -> string -> (unit, string) result = "gui_thumbnail_set"

  let set path ~picture =
    storage (Eio_unix.run_in_systhread (fun () -> set_raw path picture))
end

module Notification = struct
  external show_raw : string -> string -> string -> string -> (unit, string) result
    = "gui_notification_show"

  let show ?(id = "") ~title ?(opens = "") text = storage (show_raw id title text opens)
end

module Message = struct
  type value =
    | String of string
    | Int32 of int32
    | Int64 of int64
    | Bool of bool
    | Float of float
    | Rect of float * float * float * float
    | Message of t

  and t = (string * value) list

  external read_raw : string -> (t, string) result = "gui_message_read"
  external write_raw : string -> t -> (unit, string) result = "gui_message_write"

  let read path = storage (read_raw path)
  let write path t = storage (write_raw path t)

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
