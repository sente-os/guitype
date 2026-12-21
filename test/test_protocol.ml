let read file = In_channel.with_open_text file In_channel.input_all
let ocaml = read "../src/native.ml"
let keys = read "../src/key.ml"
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

let constructors ?(source = ocaml) name =
  let body = between source ("type " ^ name ^ " =") "\n\n" in
  let body = Str.global_replace (Str.regexp "(\\*\\*[^*]*\\*)") "" body in
  List.filter_map
    (fun case ->
      match
        Str.bounded_split (Str.regexp "[ \n]+of[ \n]+") (String.trim case) 2
      with
      | [ name ] -> Some (name, [])
      | [ name; types ] ->
          Some (name, List.map String.trim (String.split_on_char '*' types))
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
    (enum "enum Kind : int32 {")

let reader = function
  | "id" | "int" -> Some "Int_val"
  | "float" -> Some "Double_val"
  | "bool" -> Some "Bool_val"
  | "string" -> Some "String_val"
  | "spacing" -> Some "spacing_of"
  | "Key.shortcut" -> Some "shortcut_of"
  | "Key.shortcut option" -> Some "Is_block"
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
      List.iteri
        (fun i type_ ->
          match (i, reader type_) with
          | 0, _ | _, None -> ()
          | _, Some how ->
              let reads =
                List.filter_map
                  (fun (case, field, how) ->
                    if String.equal case (constant name) && field = i then
                      Some how
                    else None)
                  decoded
              in
              if not (String.equal name "Popover_show") then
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
          Alcotest.test_case "fields read as they are" `Quick
            fields_are_read_as_they_are;
        ] );
    ]
