let read file = In_channel.with_open_text file In_channel.input_all

let has text part =
  match Str.search_forward (Str.regexp_string part) text 0 with
  | (_ : int) -> true
  | exception Not_found -> false

let notice = Str.regexp "Copyright [0-9]+, \\([^\n<]*[^\n< ]\\)"

let rec holders text from =
  match Str.search_forward notice text from with
  | exception Not_found -> []
  | (_ : int) ->
      let name = Str.matched_group 1 text and upto = Str.match_end () in
      name :: holders text upto

let sources folder =
  Sys.readdir folder |> Array.to_list
  |> List.filter (fun name -> String.equal (Filename.extension name) ".cpp")
  |> List.map (Filename.concat folder)

let others_work_has_its_licence_installed () =
  let installed = read "../guitype.install" and readme = read "../README.md" in
  let licences =
    List.filter
      (fun (name, _) -> has installed ("doc/guitype/" ^ name ^ "\""))
      [
        ("LICENSE.fluent", "../src/signs/LICENSE");
        ("LICENSE.haiku", "../src/LICENSE.haiku");
      ]
  in
  let holders =
    "Microsoft Corporation"
    :: List.concat_map
         (fun file -> holders (read file) 0)
         (sources "../src" @ sources "../haiku")
  in
  Alcotest.(check bool) "a notice is found" true (List.length holders > 1);
  List.iter
    (fun holder ->
      Alcotest.(check bool)
        (holder ^ " is credited in the README")
        true (has readme holder);
      Alcotest.(check bool)
        (holder ^ "'s licence is installed")
        true
        (List.exists (fun (_, file) -> has (read file) holder) licences))
    holders

let () =
  Alcotest.run "licences"
    [
      ( "others' work",
        [
          Alcotest.test_case "has its licence installed" `Quick
            others_work_has_its_licence_installed;
        ] );
    ]
