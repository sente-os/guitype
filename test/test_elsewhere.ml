module App = Guitype.App
module Clipboard = Guitype.Clipboard
module Download = Guitype.Download
module Files = Guitype.Files
module Haiku = Guitype.Haiku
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
    (Locale.time ~clock:Twelve_hours Ptime.epoch)

let what_needs_haiku_fails () =
  headless (fun () ->
      Clipboard.copy "nothing raised";
      Alcotest.(check bool) "no program" false (Program.activate "none");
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
        "a folder" false
        (String.equal "" (Files.folder Settings)))

let no_download () =
  Eio_main.run @@ fun _env ->
  Alcotest.(check bool)
    "an error" true
    (Result.is_error (Download.file ~url:"file:///none" "/none"))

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
          Alcotest.test_case "what needs Haiku" `Quick what_needs_haiku_fails;
          Alcotest.test_case "downloads" `Quick no_download;
          Alcotest.test_case "no key store" `Quick no_key_store;
          Alcotest.test_case "programs" `Quick no_program_runs;
        ] );
    ]
