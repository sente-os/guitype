let lines file =
  String.split_on_char '\n'
    (In_channel.with_open_text file In_channel.input_all)

let indent line = String.length line - String.length (String.trim line)

let values file ~visit =
  let _, found =
    List.fold_left
      (fun (path, found) line ->
        match String.split_on_char ' ' (String.trim line) with
        | "module" :: name :: ":" :: "sig" :: _ ->
            ((indent line, name) :: path, found)
        | "end" :: _ -> (
            match path with
            | (depth, _) :: rest when depth = indent line -> (rest, found)
            | _ -> (path, found))
        | "val" :: value :: _ -> (
            let value =
              match String.split_on_char ':' value with
              | v :: _ -> v
              | [] -> value
            in
            match visit (List.rev_map snd path) value with
            | Some name -> (path, name :: found)
            | None -> (path, found))
        | _ -> (path, found))
      ([], []) (lines file)
  in
  List.rev found

let exported ~prefix file =
  values file ~visit:(fun names value ->
      Some (prefix ^ String.concat "." (names @ [ value ])))

let components file =
  values file ~visit:(fun names value ->
      match (names, value) with
      | [ "View" ], _ -> Some ("View." ^ value)
      | _ :: _, "make" -> Some (String.concat "." names)
      | _ -> None)

let exports =
  ("Picture" :: components "../src/components.mli")
  @ exported ~prefix:"App." "../src/app.mli"
  @ exported ~prefix:"Setting." "../src/setting.mli"
  @ exported ~prefix:"Dialog." "../src/dialog.mli"
  @ exported ~prefix:"Program." "../src/program.mli"
  @ exported ~prefix:"Files." "../src/files.mli"
  @ exported ~prefix:"Notification." "../src/notification.mli"
  @ exported ~prefix:"Sound." "../src/sound.mli"
  @ exported ~prefix:"Guitype_haiku." "../haiku/guitype_haiku.mli"
  @ exported ~prefix:"Guitype_haiku.Package_kit." "../haiku/package_kit.mli"
  @ exported ~prefix:"Locale." "../src/locale.mli"
  @ exported ~prefix:"Guitype_web." "../web/guitype_web.mli"
  @ exported ~prefix:"Clipboard." "../src/clipboard.mli"

type state = Done | Partial | Not_yet | Not_planned

let state_of cell =
  let starts prefix = String.starts_with ~prefix cell in
  if starts "done" then Some Done
  else if starts "partial" then Some Partial
  else if starts "not yet" then Some Not_yet
  else if starts "not planned" then Some Not_planned
  else None

type row = { line : int; names : string list; state : string }

let guitype_names cell =
  List.filteri (fun i _ -> i mod 2 = 1) (String.split_on_char '`' cell)
  |> List.filter (fun name ->
      match String.to_seq name () with
      | Seq.Cons ('A' .. 'Z', _) -> true
      | Seq.Cons _ | Seq.Nil -> false)

let rows =
  List.mapi (fun i line -> (i + 1, String.trim line)) (lines "../COVERAGE.md")
  |> List.filter_map (fun (line, text) ->
      match String.split_on_char '|' text with
      | "" :: covered :: guitype :: rest -> (
          let covered = String.trim covered in
          match List.rev rest with
          | "" :: state :: _
            when not
                   (String.equal covered "Haiku"
                   || String.equal covered "What"
                   || String.starts_with ~prefix:"-" covered) ->
              Some
                {
                  line;
                  names = guitype_names guitype;
                  state = String.trim state;
                }
          | _ -> None)
      | _ -> None)

let where (r : row) = Printf.sprintf "COVERAGE.md line %d" r.line

let has_rows () =
  Alcotest.(check bool) "the table has rows" false (List.is_empty rows)

let each_row_has_a_state () =
  List.iter
    (fun (r : row) ->
      Alcotest.(check bool)
        (where r ^ ": done, partial, not yet or not planned")
        true
        (Option.is_some (state_of r.state)))
    rows

let made (r : row) =
  match state_of r.state with
  | Some (Done | Partial) -> true
  | Some (Not_yet | Not_planned) | None -> false

let each_export_has_a_row () =
  List.iter
    (fun name ->
      Alcotest.(check bool)
        (name ^ " is named in a row marked done or partial")
        true
        (List.exists
           (fun r -> made r && List.exists (String.equal name) r.names)
           rows))
    exports

let each_name_is_exported () =
  List.iter
    (fun (r : row) ->
      List.iter
        (fun name ->
          Alcotest.(check bool)
            (where r ^ ": " ^ name ^ " is exported")
            true
            (List.exists (String.equal name) exports))
        r.names)
    rows

let nothing_unmade_is_named () =
  List.iter
    (fun (r : row) ->
      if not (made r) then
        Alcotest.(check (list string))
          (where r ^ ": names nothing it lacks")
          [] r.names)
    rows

let () =
  Alcotest.run "coverage"
    [
      ( "table",
        [
          Alcotest.test_case "has rows" `Quick has_rows;
          Alcotest.test_case "each row has a state" `Quick each_row_has_a_state;
          Alcotest.test_case "each export has a row" `Quick
            each_export_has_a_row;
          Alcotest.test_case "each name is exported" `Quick
            each_name_is_exported;
          Alcotest.test_case "nothing missing is named" `Quick
            nothing_unmade_is_named;
        ] );
    ]
