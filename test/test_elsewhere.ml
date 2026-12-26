module App = Guitype.App
module Clipboard = Guitype.Clipboard
module Dialog = Guitype.Dialog
module Files = Guitype.Files
module Haiku = Guitype_haiku
module Headless = Guitype.Headless
module Locale = Guitype.Locale
module Program = Guitype.Program
module R = Guitype.Reactive
module Setting = Guitype.Setting

let headless f =
  Eio_main.run @@ fun _env ->
  Headless.run (fun () -> f ()) (fun (_ : Headless.t) -> ())

let ok =
  Alcotest.(
    result unit
      (testable
         (fun ppf e -> Format.pp_print_string ppf (Setting.error_to_string e))
         (fun (`Setting a) (`Setting b) -> String.equal a b)))

let settings_are_kept_for_a_run () =
  headless (fun () ->
      let _, set_dark = Setting.flag "dark" ~default:false in
      let _, set_name = Setting.text "name" ~default:"none" in
      Alcotest.check ok "a flag" (Ok ()) (set_dark true);
      Alcotest.check ok "a text" (Ok ()) (set_name "Ada");
      let dark, _ = Setting.flag "dark" ~default:false in
      let name, _ = Setting.text "name" ~default:"none" in
      Alcotest.(check bool) "the flag kept" true (R.get dark);
      Alcotest.(check string) "the text kept" "Ada" (R.get name));
  headless (fun () ->
      let dark, _ = Setting.flag "dark" ~default:false in
      Alcotest.(check bool) "nothing kept for the next" false (R.get dark))

let dates_are_written () =
  Alcotest.(check string) "a date" "1 Jan 1970" (Locale.date Ptime.epoch);
  Alcotest.(check string) "a time" "0:00" (Locale.time Ptime.epoch);
  Alcotest.(check string)
    "on a twelve-hour clock" "12:00 AM"
    (Locale.time ~clock:Twelve_hours Ptime.epoch);
  let last_moment =
    Option.bind
      (Ptime.of_date_time ((2026, 12, 31), ((23, 59, 59), 0)))
      (fun t -> Ptime.add_span t (Ptime.Span.v (0, 900_000_000_000L)))
  in
  match last_moment with
  | None -> Alcotest.fail "no such moment"
  | Some t ->
      Alcotest.(check string)
        "its own day to the end" "31 Dec 2026" (Locale.date t);
      Alcotest.(check string) "and its own minute" "23:59" (Locale.time t)

let calendars_are_named () =
  Alcotest.(check string)
    "a month" "December 2026"
    (Locale.month (2026, 12, 23));
  Alcotest.(check string) "a day" "Wednesday" (Locale.weekday `Wed);
  Alcotest.(check string) "its initial" "W" (Locale.weekday_initial `Wed);
  Alcotest.(check bool)
    "the week starts on Monday" true
    (match Locale.first_weekday () with
    | `Mon -> true
    | `Tue | `Wed | `Thu | `Fri | `Sat | `Sun -> false);
  Alcotest.(check (option string)) "no country known" None (Locale.country ())

let a_file_is_saved_where_asked () =
  Eio_main.run @@ fun _env ->
  let saved = ref [] in
  let ask () =
    let path = Dialog.save_file ~title:"Save" ~name:"a" () in
    saved := path :: !saved
  in
  Headless.run
    (fun () ->
      App.fork ask;
      App.fork ask)
    (fun t ->
      Headless.choose_files t [ "/tmp/a" ];
      Headless.choose_files t [];
      Alcotest.(check (list (option string)))
        "one chosen, one dismissed" [ None; Some "/tmp/a" ] !saved)

let what_is_undelivered_is_said () =
  headless @@ fun () ->
  match Program.send "application/x-vnd.sente-none" ~name:"ask" [] with
  | Ok () -> Alcotest.fail "delivered"
  | Error (#Program.delivery as e) ->
      Alcotest.(check bool)
        "in words" false
        (String.equal "" (Program.delivery_to_string e))

let a_message_is_heard () =
  Eio_main.run @@ fun _env ->
  let heard = ref [] in
  Headless.run
    (fun () ->
      Program.on_message (fun sender ~name fields ->
          heard := (Program.id sender, name, fields) :: !heard;
          Alcotest.(check bool)
            "no answer reaches a program that is not there" true
            (Result.is_error (Program.reply sender ~name:"done" []))))
    (fun t ->
      Headless.receive t ~from:"application/x-vnd.sente-asker" ~name:"ask!"
        [ ("text", String "hello") ];
      Alcotest.(check int) "heard once" 1 (List.length !heard);
      match !heard with
      | [ (from, name, [ ("text", String "hello") ]) ] ->
          Alcotest.(check (option string))
            "from" (Some "application/x-vnd.sente-asker") from;
          Alcotest.(check string) "name" "ask!" name
      | _ -> Alcotest.fail "the message changed on its way")

let a_sender_may_have_no_id () =
  Eio_main.run @@ fun _env ->
  let heard = ref [] in
  Headless.run
    (fun () ->
      Program.on_message (fun sender ~name:_ _fields ->
          heard := Program.id sender :: !heard))
    (fun t ->
      Headless.receive t ~from:"" ~name:"ask!" [];
      Alcotest.(check (list (option string))) "none" [ None ] !heard)

let a_message_is_heard_by_its_sender's_handler () =
  Eio_main.run @@ fun _env ->
  let heard = ref [] in
  let hear who _sender ~name _fields = heard := (who ^ " " ^ name) :: !heard in
  Headless.run
    (fun () ->
      Program.on_message (hear "program");
      Program.on_message ~from:"application/x-vnd.sente-server" (hear "library"))
    (fun t ->
      Headless.receive t ~from:"application/x-vnd.sente-server" ~name:"text" [];
      Headless.receive t ~from:"application/x-vnd.sente-other" ~name:"open" [];
      Alcotest.(check (list string))
        "each by its own"
        [ "library text"; "program open" ]
        (List.rev !heard))

let the_latest_handler_outlives_the_one_before () =
  Eio_main.run @@ fun _env ->
  let heard = ref [] and dispose_first = ref ignore in
  let hear who _sender ~name:_ _fields = heard := who :: !heard in
  Headless.run
    (fun () ->
      dispose_first :=
        R.create_root (fun dispose ->
            Program.on_message (hear "first");
            dispose);
      Program.on_message (hear "second"))
    (fun t ->
      !dispose_first ();
      Headless.receive t ~from:"application/x-vnd.sente-asker" ~name:"ask!" [];
      Alcotest.(check (list string)) "the latest" [ "second" ] !heard)

let copying_needs_a_program () =
  Alcotest.check_raises "outside a program"
    (Invalid_argument "Guitype: views are made inside Guitype.App.run")
    (fun () -> Clipboard.copy "nobody's")

let what_needs_haiku_fails () =
  headless (fun () ->
      Clipboard.copy "nothing raised";
      Alcotest.(check bool) "no program" false (Program.activate "none");
      Alcotest.(check bool) "none installed" false (Program.installed "none");
      Alcotest.(check bool)
        "no free space told" true
        (Option.is_none (Files.free_space "/"));
      Alcotest.(check bool)
        "none started" true
        (Result.is_error (Program.start "/none"));
      Alcotest.(check bool)
        "no attribute" true
        (Option.is_none (Haiku.Attribute.read ~name:"none" "/none"));
      Alcotest.(check bool)
        "no Trash" true
        (Result.is_error (Files.trash "/none"));
      Alcotest.(check bool)
        "installed nowhere" true
        (Result.is_error (Files.installation ()));
      Alcotest.(check bool)
        "a folder" true
        (Result.is_ok (Files.folder Settings)))

let no_key_store () =
  Eio_main.run @@ fun _env ->
  let not_here what = function
    | Error (`Keystore (`Failed _)) -> ()
    | Error (`Keystore `Refused) -> Alcotest.failf "%s: refused" what
    | Ok _ -> Alcotest.failf "%s: a key store" what
  in
  let key =
    {
      Haiku.Keystore.purpose = Web;
      identifier = "example.com";
      secondary_identifier = None;
      secret = Password "none";
    }
  in
  not_here "keyrings" (Haiku.Keystore.keyrings ());
  not_here "keys" (Haiku.Keystore.keys "Master");
  not_here "added" (Haiku.Keystore.add ~keyring:"Master" key);
  not_here "removed" (Haiku.Keystore.remove ~keyring:"Master" key);
  not_here "programs" (Haiku.Keystore.applications "Master");
  not_here "a program removed"
    (Haiku.Keystore.remove_application ~keyring:"Master"
       "application/x-vnd.none")

let no_package_kit () =
  Eio_main.run @@ fun _env ->
  let module P = Haiku.Package_kit in
  let not_here what = function
    | Error (`Package_kit _) -> ()
    | Ok _ -> Alcotest.failf "%s: a Package Kit" what
  in
  not_here "repositories" (P.repositories ());
  not_here "installed" (P.installed ());
  not_here "refreshed" (P.refresh "HaikuPorts");
  not_here "added" (P.add_repository "https://example.org");
  not_here "removed" (P.remove_repository "HaikuPorts");
  Alcotest.(check int) "no file" 0 (List.length (P.files [ "/none.hpkg" ]));
  match
    P.change Install [ "none" ]
      ~confirm:(fun _ -> Alcotest.fail "a plan")
      ~on_progress:(fun _ -> Alcotest.fail "progress")
  with
  | Error (`Package_kit _) -> ()
  | Error `Declined -> Alcotest.fail "declined"
  | Ok () -> Alcotest.fail "installed"

let a_change_with_no_descriptor_left () =
  let rec fill held =
    match Unix.openfile Filename.null [ O_RDONLY ] 0 with
    | descriptor -> fill (descriptor :: held)
    | exception Unix.Unix_error ((EMFILE | ENFILE), _, _) -> held
  in
  let held = fill [] in
  let changed =
    Fun.protect
      ~finally:(fun () -> List.iter Unix.close held)
      (fun () ->
        Haiku.Package_kit.change Install [ "none" ]
          ~confirm:(fun _ -> Alcotest.fail "a plan")
          ~on_progress:(fun _ -> Alcotest.fail "progress"))
  in
  match changed with
  | Error (`Package_kit message) ->
      Alcotest.(check string) "says why" (Unix.error_message EMFILE) message
  | Error `Declined -> Alcotest.fail "declined"
  | Ok () -> Alcotest.fail "installed"

let a_repository's_folder () =
  let check name expected url =
    Alcotest.(check (option string))
      name expected
      (Haiku.Package_kit.local_folder url)
  in
  check "a file URL" (Some "/boot/data/Sente") "file:///boot/data/Sente";
  check "a path" (Some "/boot/data") "/boot/data";
  check "elsewhere" None "https://example.org";
  check "nothing" None ""

let no_program_runs () =
  Eio_main.run @@ fun _env ->
  let about =
    {
      App.name = "None";
      version = "0";
      description = "A test.";
      maker = "Guitype";
      since = 2026;
    }
  in
  match App.run ~id:"none" ~about ignore with
  | Error (`Toolkit `Unsupported) -> ()
  | Error (`Toolkit `Unavailable) | Ok () -> Alcotest.fail "it ran"

let () =
  Alcotest.run "elsewhere"
    [
      ( "off Haiku",
        [
          Alcotest.test_case "settings" `Quick settings_are_kept_for_a_run;
          Alcotest.test_case "dates" `Quick dates_are_written;
          Alcotest.test_case "calendars" `Quick calendars_are_named;
          Alcotest.test_case "a file saved" `Quick a_file_is_saved_where_asked;
          Alcotest.test_case "undelivered" `Quick what_is_undelivered_is_said;
          Alcotest.test_case "copying needs a program" `Quick
            copying_needs_a_program;
          Alcotest.test_case "what needs Haiku" `Quick what_needs_haiku_fails;
          Alcotest.test_case "a message is heard" `Quick a_message_is_heard;
          Alcotest.test_case "a sender may have no id" `Quick
            a_sender_may_have_no_id;
          Alcotest.test_case "a message is heard by its sender's handler" `Quick
            a_message_is_heard_by_its_sender's_handler;
          Alcotest.test_case "the latest handler outlives the one before" `Quick
            the_latest_handler_outlives_the_one_before;
          Alcotest.test_case "no Package Kit" `Quick no_package_kit;
          Alcotest.test_case "a change with no descriptor left" `Quick
            a_change_with_no_descriptor_left;
          Alcotest.test_case "a repository's folder" `Quick
            a_repository's_folder;
          Alcotest.test_case "no key store" `Quick no_key_store;
          Alcotest.test_case "programs" `Quick no_program_runs;
        ] );
    ]
