let read file = In_channel.with_open_text file In_channel.input_all
let ocaml = read "../src/native.ml"
let keys = read "../src/key.ml"
let live = read "../src/live.mli" ^ "\n"
let drawing = read "../src/drawing.mli"
let cpp = read "../src/haiku_stubs.cpp"

let between text start stop =
  match Str.search_forward (Str.regexp start) text 0 with
  | exception Not_found -> Alcotest.failf "nothing matches %s" start
  | _ -> (
      let from = Str.match_end () in
      match Str.search_forward (Str.regexp stop) text from with
      | exception Not_found -> Alcotest.failf "nothing matches %s" stop
      | upto -> String.sub text from (upto - from))

let all pattern text f =
  let regexp = Str.regexp pattern in
  let rec next from =
    match Str.search_forward regexp text from with
    | exception Not_found -> []
    | _ ->
        let upto = Str.match_end () in
        let found = f (fun n -> Str.matched_group n text) in
        found :: next upto
  in
  next 0

let factors types =
  let rec split depth from i =
    if i = String.length types then [ String.sub types from (i - from) ]
    else
      match types.[i] with
      | '(' -> split (depth + 1) from (i + 1)
      | ')' -> split (depth - 1) from (i + 1)
      | '*' when depth = 0 ->
          String.sub types from (i - from) :: split depth (i + 1) (i + 1)
      | _ -> split depth from (i + 1)
  in
  List.map String.trim (split 0 0 0)

let constructors ?(source = ocaml) name =
  let body = between source ("type " ^ name ^ " =") "\n\n\\|\ntype " in
  let body = Str.global_replace (Str.regexp "(\\*\\*[^*]*\\*)") "" body in
  List.filter_map
    (fun case ->
      match
        Str.bounded_split (Str.regexp "[ \n]+of[ \n]+") (String.trim case) 2
      with
      | [ name ] -> Some (name, [])
      | [ name; types ] -> Some (name, factors types)
      | _ -> None)
    (String.split_on_char '|' body)

let constant name =
  "k"
  ^ String.concat ""
      (List.map String.capitalize_ascii (String.split_on_char '_' name))

let enum pattern =
  List.map
    (fun name -> String.trim name)
    (all "\\(k[A-Za-z]+\\)" (between cpp pattern "}") (fun group -> group 1))

let names = Alcotest.(list string)

let ops_in_order () =
  Alcotest.check names "Op_tag is Native.op"
    (List.map (fun (name, _) -> constant name) (constructors "op"))
    (enum "enum Op_tag {")

let by_shape constructors =
  List.partition (fun (_, types) -> not (List.is_empty types)) constructors

let keys_in_order () =
  let blocks, constants = by_shape (constructors ~source:keys "t") in
  Alcotest.check names "Key is Key.t"
    (List.map (fun (name, _) -> constant ("key_" ^ name)) (constants @ blocks))
    (enum "enum Key {")

let events_in_order () =
  let blocks, constants = by_shape (constructors "event") in
  Alcotest.check names "Kind is Native.event"
    (List.map (fun (name, _) -> constant name) (blocks @ constants))
    (enum "enum Kind : int32 {");
  let numbers =
    all "= \\([0-9]+\\)" (between cpp "enum Kind : int32 {" "}") (fun group ->
        int_of_string (group 1))
  in
  Alcotest.(check (list int))
    "each has the number of its place"
    (List.init (List.length numbers) Fun.id)
    numbers

let blocks_first constructors =
  let blocks, constants = by_shape constructors in
  List.map fst (blocks @ constants)

let canvas_events_in_order () =
  Alcotest.check names "Canvas_event is Native.canvas_event"
    (List.map constant (blocks_first (constructors "canvas_event")))
    (enum "enum Canvas_event {")

let live_in_order () =
  let named = List.map (fun name -> constant ("live_" ^ name)) in
  Alcotest.check names "Live_event is Live.event"
    (named (blocks_first (constructors ~source:live "event")))
    (enum "enum Live_event {");
  Alcotest.check names "Live_key is Live.key"
    (named (blocks_first (constructors ~source:live "key")))
    (enum "enum Live_key {")

let marks_in_order () =
  Alcotest.check names "Mark is Native.mark"
    (List.map constant (blocks_first (constructors "mark")))
    (enum "struct Mark {[ \n]*enum {")

let choices_in_order () =
  let bare name =
    List.fold_left
      (fun name part -> Str.global_replace (Str.regexp_string part) "" name)
      name
      [ "Media_"; "_symbol"; "_selection"; "_selected" ]
  in
  List.iter
    (fun (type_, there) ->
      Alcotest.check names
        (there ^ " is Native." ^ type_)
        (List.map (fun (name, _) -> constant (bare name)) (constructors type_))
        (enum ("enum " ^ there ^ " {")))
    [
      ("media_symbol", "Symbol");
      ("media_state", "State");
      ("selection", "Selection");
    ]

let system_name = function
  | "Arrow" -> "SYSTEM_DEFAULT"
  | "Hand" -> "FOLLOW_LINK"
  | "Text" -> "I_BEAM"
  | "Crosshair" -> "CROSS_HAIR"
  | "Wait" -> "PROGRESS"
  | "Forbidden" -> "NOT_ALLOWED"
  | "Link" -> "CREATE_LINK"
  | "Menu" -> "CONTEXT_MENU"
  | "Resize_across" -> "RESIZE_EAST_WEST"
  | "Resize_down" -> "RESIZE_NORTH_SOUTH"
  | "Resize_rising" -> "RESIZE_NORTH_EAST_SOUTH_WEST"
  | "Resize_falling" -> "RESIZE_NORTH_WEST_SOUTH_EAST"
  | "Hidden" -> "NO_CURSOR"
  | name -> String.uppercase_ascii name

let cursors_in_order () =
  Alcotest.check names "kCursors is Live.cursor"
    (List.map
       (fun (name, _) -> system_name name)
       (constructors ~source:live "cursor"))
    (all "B_CURSOR_ID_\\([A-Z_]+\\)"
       (between cpp "BCursorID kCursors\\[\\] = {" "}") (fun group -> group 1))

let shapes_in_order () =
  let said = function
    | "Image" -> "kImage"
    | "Tab_row" -> "kTabs"
    | name -> constant name
  in
  let shapes = List.map fst (constructors ~source:drawing "shape") in
  let body = between cpp "\nShape shape_of(value v) {" "\n}" in
  let cases =
    all "case \\([0-9]+\\):[^:]*shape\\.kind = Shape::\\(k[A-Za-z]+\\)" body
      (fun group -> (group 1, group 2))
  in
  List.iteri
    (fun i name ->
      if not (String.equal name "Gradient") then
        Alcotest.(check (option string))
          (name ^ " is read as itself")
          (Some (said name))
          (List.find_map
             (fun (case, kind) ->
               if String.equal case (string_of_int i) then Some kind else None)
             cases))
    shapes

let reader = function
  | "id" | "int" | "selection" | "media_symbol" | "media_state" | "text_command"
  | "Live.cursor" ->
      Some "Int_val"
  | "float" -> Some "Double_val"
  | "bool" -> Some "Bool_val"
  | "string" -> Some "String_val"
  | "spacing" -> Some "spacing_of"
  | "Key.shortcut" -> Some "shortcut_of"
  | "Drawing.color" -> Some "color_of"
  | "Color.t" -> Some "rgb_of"
  | "canvas" -> Some ""
  | type_ when String.ends_with ~suffix:" list" type_ -> Some ""
  | type_ when String.ends_with ~suffix:" option" type_ -> Some "Is_block"
  | "font" | "alignment" | "align" | "alert" | "picture" | "icon_kind" | "arrow"
  | "place" ->
      Some "Int_val"
  | _ -> None

let decoded =
  let body = between cpp "\nOp decode(value v) {" "\n}" in
  let lines = String.split_on_char '\n' body in
  let case = Str.regexp "^    case \\(k[A-Za-z]+\\):" in
  let _, _, found =
    List.fold_left
      (fun (open_, ended, found) line ->
        if Str.string_match case line 0 then
          let name = Str.matched_group 1 line in
          (name :: (if ended then [] else open_), false, found)
        else
          let reads =
            all "\\([A-Za-z_]*\\)(?Field(v, \\([0-9]\\))" line (fun group ->
                (group 1, int_of_string_opt (group 2)))
          in
          let ended =
            String.starts_with ~prefix:"      break;" line
            || String.equal line "    }"
          in
          ( open_,
            ended,
            List.concat_map
              (fun (how, field) ->
                List.filter_map
                  (fun name ->
                    Option.map (fun field -> (name, field, how)) field)
                  open_)
              reads
            @ found ))
      ([], true, []) lines
  in
  found

let fields_are_read_as_they_are () =
  List.iter
    (fun (name, types) ->
      List.iter
        (fun (case, field, _) ->
          if String.equal case (constant name) && field >= List.length types
          then Alcotest.failf "%s has no field %d, which is read" name field)
        decoded;
      List.iteri
        (fun i type_ ->
          match (i, reader type_) with
          | 0, _ -> ()
          | _, None ->
              Alcotest.failf "%s's field %d is a %s, which nothing holds" name i
                type_
          | _, Some how ->
              let reads =
                List.filter_map
                  (fun (case, field, how) ->
                    if String.equal case (constant name) && field = i then
                      Some how
                    else None)
                  decoded
              in
              Alcotest.(check bool)
                (Printf.sprintf "%s's field %d, a %s, read by %s" name i type_
                   how)
                true
                (List.exists (String.equal how) reads))
        types)
    (constructors "op")

let () =
  Alcotest.run "protocol"
    [
      ( "toolkit",
        [
          Alcotest.test_case "ops in order" `Quick ops_in_order;
          Alcotest.test_case "events in order" `Quick events_in_order;
          Alcotest.test_case "keys in order" `Quick keys_in_order;
          Alcotest.test_case "canvas events in order" `Quick
            canvas_events_in_order;
          Alcotest.test_case "a live view's in order" `Quick live_in_order;
          Alcotest.test_case "marks in order" `Quick marks_in_order;
          Alcotest.test_case "choices in order" `Quick choices_in_order;
          Alcotest.test_case "cursors in order" `Quick cursors_in_order;
          Alcotest.test_case "shapes in order" `Quick shapes_in_order;
          Alcotest.test_case "fields read as they are" `Quick
            fields_are_read_as_they_are;
        ] );
    ]
