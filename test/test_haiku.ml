module App = Guitype.App
module Backdrop = Guitype.Backdrop
module Column = Guitype.Column
module Details = Guitype.Details
module Drawing = Guitype.Drawing
module Files = Guitype.Files
module Frame = Guitype.Frame
module Haiku = Guitype_haiku
module Message = Guitype.Message
module Log = Guitype.Log
module Paragraph = Guitype.Paragraph
module Program = Guitype.Program
module Reactive = Guitype.Reactive
module Search_field = Guitype.Search_field
module Setting = Guitype.Setting
module Window = Guitype.Window

let with_file f =
  let path = Filename.temp_file "guitype" ".test" in
  Fun.protect ~finally:(fun () -> Sys.remove path) (fun () -> f path)

let value =
  Alcotest.testable
    (fun ppf (v : Haiku.Attribute.value) ->
      match v with
      | String s -> Format.fprintf ppf "String %S" s
      | Int32 n -> Format.fprintf ppf "Int32 %ld" n
      | Int64 n -> Format.fprintf ppf "Int64 %Ld" n
      | Time t -> Format.fprintf ppf "Time %a" Ptime.pp t)
    (fun a b ->
      match (a, b) with
      | String a, String b -> String.equal a b
      | Int32 a, Int32 b -> Int32.equal a b
      | Int64 a, Int64 b -> Int64.equal a b
      | Time a, Time b -> Ptime.equal a b
      | (String _ | Int32 _ | Int64 _ | Time _), _ -> false)

let ok =
  Alcotest.(
    result unit
      (testable
         (fun ppf e -> Format.pp_print_string ppf (Haiku.error_to_string e))
         (fun (`Storage a) (`Storage b) -> String.equal a b)))

let folder which =
  match Files.folder which with
  | Ok path -> path
  | Error error -> Alcotest.fail (Files.error_to_string error)

let round_trip () =
  with_file @@ fun path ->
  let played =
    match Ptime.of_date_time ((2026, 12, 9), ((1, 30, 15), 0)) with
    | Some t -> t
    | None -> Alcotest.fail "no such date"
  in
  List.iter
    (fun (name, v) ->
      Alcotest.check ok ("write " ^ name) (Ok ())
        (Haiku.Attribute.write ~name path v);
      Alcotest.(check (option value))
        ("read " ^ name) (Some v)
        (Haiku.Attribute.read ~name path))
    [
      ("Test:Title", Haiku.Attribute.String "Caesar III");
      ("Test:Minutes", Int32 95l);
      ("Test:Size", Int64 5_000_000_000L);
      ("Test:Played", Time played);
    ]

let missing () =
  with_file @@ fun path ->
  Alcotest.(check (option value))
    "no attribute" None
    (Haiku.Attribute.read ~name:"Test:None" path);
  Alcotest.(check (option value))
    "no file" None
    (Haiku.Attribute.read ~name:"Test:Title" (path ^ ".gone"));
  Alcotest.(check bool)
    "writing to no file fails" true
    (Result.is_error
       (Haiku.Attribute.write ~name:"Test:Title" (path ^ ".gone") (String "x")))

let file_type () =
  with_file @@ fun path ->
  Alcotest.check ok "set" (Ok ()) (Haiku.File_type.set ~type_:"text/plain" path);
  Alcotest.(check (option value))
    "its type, a MIME string" (Some (String "text/plain"))
    (Haiku.Attribute.read ~name:"BEOS:TYPE" path)

let free_space () =
  Alcotest.(check bool)
    "some room on the boot disk" true
    (match Files.free_space "/boot/home" with Some n -> n > 0 | None -> false);
  Alcotest.(check bool)
    "none for a path that is not there" true
    (Option.is_none (Files.free_space "/boot/home/no-such-folder/file"))

let programs () =
  Alcotest.(check bool)
    "Tracker is installed" true
    (Program.installed "application/x-vnd.Be-TRAK");
  Alcotest.(check bool)
    "nothing is by an unknown signature" false
    (Program.installed "application/x-vnd.sente-nothing");
  Alcotest.(check bool)
    "nothing runs by an unknown signature" false
    (Program.activate "application/x-vnd.sente-nothing");
  Alcotest.(check bool)
    "no program at a missing path" true
    (Result.is_error (Program.start "/boot/home/no-such-program"))

let rec pp_message ppf (t : Message.t) =
  Format.fprintf ppf "[%a]"
    (Format.pp_print_list
       ~pp_sep:(fun ppf () -> Format.pp_print_string ppf "; ")
       (fun ppf (name, (v : Message.value)) ->
         Format.fprintf ppf "%s = " name;
         match v with
         | String s -> Format.fprintf ppf "%S" s
         | Int32 n -> Format.fprintf ppf "%ldl" n
         | Int64 n -> Format.fprintf ppf "%LdL" n
         | Bool b -> Format.pp_print_bool ppf b
         | Float f -> Format.pp_print_float ppf f
         | Rect (l, t, r, b) -> Format.fprintf ppf "(%g, %g, %g, %g)" l t r b
         | Message m -> pp_message ppf m))
    t

let rec equal_message (a : Message.t) (b : Message.t) =
  List.equal
    (fun (na, (va : Message.value)) (nb, (vb : Message.value)) ->
      String.equal na nb
      &&
      match (va, vb) with
      | String a, String b -> String.equal a b
      | Int32 a, Int32 b -> Int32.equal a b
      | Int64 a, Int64 b -> Int64.equal a b
      | Bool a, Bool b -> Bool.equal a b
      | Float a, Float b -> Float.equal a b
      | Rect (a1, a2, a3, a4), Rect (b1, b2, b3, b4) ->
          Float.equal a1 b1 && Float.equal a2 b2 && Float.equal a3 b3
          && Float.equal a4 b4
      | Message a, Message b -> equal_message a b
      | ( (String _ | Int32 _ | Int64 _ | Bool _ | Float _ | Rect _ | Message _),
          _ ) ->
          false)
    a b

let message = Alcotest.testable pp_message equal_message

let message_round_trip () =
  with_file @@ fun path ->
  let game title : Message.value =
    Message [ ("title", String title); ("crc", String "0") ]
  in
  let t : Message.t =
    [
      ("game", game "Earthworm Jim");
      ("game", game "Sonic");
      ("frame", Rect (10., 20., 810., 620.));
      ("minutes", Int32 95l);
      ("size", Int64 5_000_000_000L);
      ("shown", Bool true);
      ("scale", Float 1.5);
    ]
  in
  Alcotest.check ok "written" (Ok ()) (Haiku.Message.write path t);
  Alcotest.(check (result message reject))
    "read back" (Ok t)
    (Result.map_error (fun (`Storage _) -> ()) (Haiku.Message.read path));
  Alcotest.(check int)
    "both games found" 2
    (List.length (Haiku.Message.find "game" t))

let message_missing () =
  with_file @@ fun path ->
  Alcotest.(check bool)
    "no file" true
    (Result.is_error (Haiku.Message.read (path ^ ".gone")));
  Alcotest.(check bool)
    "an empty file is no message" true
    (Result.is_error (Haiku.Message.read path))

let folders () =
  List.iter
    (fun (folder, expected) ->
      Alcotest.(check (result string string))
        expected (Ok expected)
        (Result.map_error Files.error_to_string (Files.folder folder)))
    [
      (Files.Settings, "/boot/home/config/settings");
      (Cache, "/boot/home/config/cache");
      (Data, "/boot/home/config/non-packaged/data");
      (System_data, "/boot/system/data");
      (Home, "/boot/home");
    ]

let trash () =
  let path = Filename.concat (folder Cache) "guitype-trash-test" in
  Out_channel.with_open_bin path (fun out -> output_string out "x");
  Alcotest.check ok "moved" (Ok ()) (Files.trash path);
  Alcotest.(check bool) "gone from its folder" false (Sys.file_exists path);
  let trashed = Filename.concat "/boot/trash" "guitype-trash-test" in
  Alcotest.(check bool) "in the Trash" true (Sys.file_exists trashed);
  Alcotest.(check (option value))
    "where it was, for Restore" (Some (String path))
    (Haiku.Attribute.read ~name:"_trk/original_path" trashed);
  Sys.remove trashed;
  Alcotest.(check bool)
    "nothing to move" true
    (Result.is_error (Files.trash path))

let contains ~sub s =
  let n = String.length sub in
  List.exists
    (fun i -> String.equal sub (String.sub s i n))
    (List.init (Int.max 0 (String.length s - n + 1)) Fun.id)

let date () =
  match Ptime.of_date_time ((2026, 12, 9), ((12, 0, 0), 0)) with
  | None -> Alcotest.fail "no such date"
  | Some t ->
      let written = Guitype.Locale.date t in
      Alcotest.(check bool)
        ("the year in " ^ written) true
        (contains ~sub:"2026" written)

let copy () =
  with_file @@ fun from ->
  with_file @@ fun into ->
  Alcotest.check ok "written" (Ok ())
    (Haiku.Attribute.write ~name:"Test:N" from (Int32 7l));
  Alcotest.check ok "copied" (Ok ()) (Haiku.Attribute.copy ~from ~into "Test:N");
  Alcotest.(check (option value))
    "the same" (Some (Int32 7l))
    (Haiku.Attribute.read ~name:"Test:N" into);
  Alcotest.(check bool)
    "none to copy" true
    (Result.is_error (Haiku.Attribute.copy ~from ~into "Test:None"))

let no_thumbnail_of_no_picture () =
  Eio_main.run @@ fun _env ->
  with_file @@ fun path ->
  with_file @@ fun picture ->
  Alcotest.(check bool)
    "of what is no picture, none" true
    (Result.is_error (Haiku.Thumbnail.set path ~picture))

let thumbnail_and_flags () =
  with_file @@ fun path ->
  Alcotest.(check bool) "no thumbnail" false (Haiku.Thumbnail.valid path);
  Alcotest.(check bool) "a document" false (Haiku.App_file.is_background path);
  Alcotest.(check bool)
    "StyledEdit" false
    (Haiku.App_file.is_background "/boot/system/apps/StyledEdit")

let name_holds () =
  let check name expected text =
    Alcotest.(check string)
      name expected
      (Haiku.Query.holds ~attribute:"name" text)
  in
  check "any case" {|name=="*[sS][cC][rR]*"|} "sCr";
  check "digits and spaces as they are" {|name=="*[aA] 2*"|} "a 2";
  check "wildcards escaped" {|name=="*\*\?\[\]*"|} "*?[]";
  check "quotes and backslashes escaped" {|name=="*\"\\*"|} {|"\|};
  check "empty, every name" {|name=="**"|} "";
  Alcotest.(check string)
    "any attribute" {|Game:Title=="*[sS]*"|}
    (Haiku.Query.holds ~attribute:"Game:Title" "s")

module P = Haiku.Package_kit

let packages_installed () =
  match P.installed () with
  | Error e -> Alcotest.fail (P.error_to_string e)
  | Ok packages ->
      Alcotest.(check bool)
        "Haiku's own" true
        (List.exists
           (fun (p : P.package) -> String.equal p.name "haiku")
           packages)

let repositories_are_read () =
  match P.repositories () with
  | Error e -> Alcotest.fail (P.error_to_string e)
  | Ok repositories ->
      List.iter
        (fun (r : P.repository) ->
          Alcotest.(check bool) "named" false (String.equal "" r.name))
        repositories

let versions_compare () =
  let check name expected a b =
    Alcotest.(check int) name expected (P.compare_versions a b)
  in
  check "by number" 1 "1.2-10" "1.2-9";
  check "the same" 0 "1.2-9" "1.2-9";
  check "older" (-1) "1.2-9" "1.10-1"

let a_document_is_no_package () =
  with_file @@ fun path ->
  Alcotest.(check int) "none" 0 (List.length (P.files [ path; "/none.hpkg" ]))

let a_change_is_declined () =
  Eio_main.run @@ fun _env ->
  let planned = ref [] in
  let confirm (plan : P.plan) =
    planned := plan.uninstall;
    false
  in
  match P.change Uninstall [ "haiku" ] ~confirm ~on_progress:ignore with
  | Error `Declined ->
      Alcotest.(check bool)
        "the plan names it" true
        (List.exists (String.equal "haiku") !planned)
  | Error (`Package_kit _) ->
      Alcotest.(check (list string)) "refused with no plan" [] !planned
  | Ok () -> Alcotest.fail "changed, though declined"

let an_unknown_package_fails () =
  Eio_main.run @@ fun _env ->
  match
    P.change Uninstall [ "guitype_test_none" ]
      ~confirm:(fun _ -> false)
      ~on_progress:ignore
  with
  | Error (`Package_kit message) ->
      Alcotest.(check bool) "it says why" false (String.equal "" message)
  | Error `Declined -> Alcotest.fail "planned"
  | Ok () -> Alcotest.fail "uninstalled"

let settings_name = "guitype-test"

let settings_path =
  Filename.concat (folder Settings) (settings_name ^ " settings")

let with_app f =
  let about =
    {
      App.name = settings_name;
      version = "0";
      description = "A test.";
      maker = "Guitype";
      since = 2026;
    }
  in
  Eio_main.run @@ fun _env ->
  match
    App.run ~id:"application/x-vnd.guitype-test" ~about (fun () ->
        f ();
        App.quit ())
  with
  | Ok () -> ()
  | Error e -> Alcotest.fail (App.error_to_string e)

let with_settings f =
  let remove () =
    List.iter
      (fun path -> if Sys.file_exists path then Sys.remove path)
      [ settings_path; settings_path ^ ".new" ]
  in
  remove ();
  Fun.protect ~finally:remove f

let contents () = In_channel.with_open_bin settings_path In_channel.input_all

let holding text =
  Out_channel.with_open_bin settings_path (fun out -> output_string out text)

let set name text =
  let _, set = Setting.text name ~default:"" in
  Result.map_error (fun (`Setting _) -> ()) (set text)

let saved = Alcotest.(result unit unit)
let frame : Message.value = Rect (10., 20., 810., 620.)

let settings_kept () =
  with_settings @@ fun () ->
  Alcotest.check ok "an earlier version's" (Ok ())
    (Haiku.Message.write settings_path
       [ ("dark", Bool true); ("main window frame", frame) ]);
  with_app (fun () ->
      let dark, _ = Setting.flag "dark" ~default:false in
      Alcotest.(check bool) "read" true (Reactive.get dark);
      Alcotest.check saved "one more" (Ok ()) (set "name" "Ada"));
  Alcotest.(check (result message reject))
    "all of them"
    (Ok
       [
         ("dark", Haiku.Message.Bool true);
         ("main window frame", frame);
         ("name", String "Ada");
       ])
    (Result.map_error
       (fun (`Storage _) -> ())
       (Haiku.Message.read settings_path));
  Alcotest.(check bool)
    "nothing beside them" false
    (Sys.file_exists (settings_path ^ ".new"))

let settings_first () =
  with_settings @@ fun () ->
  with_app (fun () ->
      Alcotest.check saved "with no file" (Ok ()) (set "name" "Ada"));
  holding "";
  with_app (fun () ->
      Alcotest.check saved "with an empty one" (Ok ()) (set "name" "Ada"))

let settings_unreadable () =
  with_settings @@ fun () ->
  holding "not settings";
  with_app (fun () ->
      Alcotest.check saved "refused" (Error ()) (set "name" "Ada"));
  Alcotest.(check string) "as they were" "not settings" (contents ())

let settings_unwritable () =
  with_settings @@ fun () ->
  with_app (fun () ->
      Alcotest.check saved "written" (Ok ()) (set "name" "Ada");
      let before = contents () in
      let blocked = settings_path ^ ".new" in
      Sys.mkdir blocked 0o755;
      Fun.protect
        ~finally:(fun () -> Sys.rmdir blocked)
        (fun () ->
          Alcotest.check saved "refused" (Error ()) (set "name" "Grace"));
      Alcotest.(check string) "as they were" before (contents ()))

let syslog_has text =
  match In_channel.with_open_text "/var/log/syslog" In_channel.input_all with
  | contents ->
      let n = String.length text in
      let rec from i =
        i + n <= String.length contents
        && (String.equal (String.sub contents i n) text || from (i + 1))
      in
      from 0
  | exception Sys_error _ -> false

let a_line_reaches_the_system_log () =
  let src = Logs.Src.create "guitype-test" in
  let line =
    Printf.sprintf "info guitype-test: written by test %d" (Unix.getpid ())
  in
  Log.setup ();
  Logs.info ~src (fun m -> m "written by test %d" (Unix.getpid ()));
  Eio_main.run @@ fun env ->
  let clock = Eio.Stdenv.mono_clock env in
  let rec wait tries =
    syslog_has line
    || tries > 0
       &&
       (Eio.Time.Mono.sleep_span clock Mtime.Span.(100 * ms);
        wait (tries - 1))
  in
  Alcotest.(check bool) "in /var/log/syslog" true (wait 30)

let about name : App.about =
  {
    name;
    version = "0";
    description = "A test.";
    maker = "Guitype";
    since = 2026;
  }

let answering = "application/x-vnd.guitype-test-answering"

let answer () =
  Eio_main.run @@ fun _env ->
  match
    App.run ~id:answering ~about:(about "guitype-answering") (fun () ->
        Program.on_message (fun sender ~name fields ->
            match Program.reply sender ~name fields with
            | Ok () | Error (`Undelivered _) -> App.quit ()))
  with
  | Ok () -> ()
  | Error e -> prerr_endline (App.error_to_string e)

let rec until ~clock ?(tries = 50) holds =
  holds ()
  || tries > 0
     &&
     (Eio.Time.Mono.sleep_span clock Mtime.Span.(100 * ms);
      until ~clock ~tries:(tries - 1) holds)

let while_running f =
  Eio_main.run @@ fun env ->
  match
    App.run ~id:"application/x-vnd.guitype-test" ~about:(about settings_name)
      (fun () ->
        let check = f ~clock:(Eio.Stdenv.mono_clock env) in
        App.fork (fun () -> Fun.protect ~finally:App.quit check))
  with
  | Ok () -> ()
  | Error e -> Alcotest.fail (App.error_to_string e)

let a_program_answers name () =
  let fields : Message.t =
    [ ("text", String "hello"); ("inner", Message [ ("yes", Bool true) ]) ]
  in
  while_running (fun ~clock ->
      let heard = ref None in
      Program.on_message ~from:answering (fun _sender ~name fields ->
          heard := Some (name, fields));
      fun () ->
        (match Program.start Sys.executable_name ~arguments:[ "--answer" ] with
        | Ok () -> ()
        | Error e -> Alcotest.fail (Program.error_to_string e));
        Alcotest.(check bool)
          "delivered" true
          (until ~clock (fun () ->
               Result.is_ok (Program.send answering ~name fields)));
        Alcotest.(check bool)
          "answered" true
          (until ~clock (fun () -> Option.is_some !heard));
        match !heard with
        | None -> ()
        | Some (heard, answered) ->
            Alcotest.(check string) "by the same name" name heard;
            Alcotest.(check bool)
              "with the same fields" true
              (equal_message fields answered))

let a_query_is_followed () =
  let home = folder Home in
  let name = Printf.sprintf "guitype-query-%d" (Unix.getpid ()) in
  let file = Filename.concat home name in
  while_running (fun ~clock ->
      let found =
        Haiku.Query.live ~volumes:[ home ]
          (Derived (fun () -> Some (Printf.sprintf "name==\"%s\"" name)))
      in
      let shows paths () =
        List.equal String.equal paths (Guitype.Reactive.get found)
      in
      fun () ->
        Alcotest.(check bool) "none yet" true (until ~clock (shows []));
        Out_channel.with_open_bin file ignore;
        Fun.protect
          ~finally:(fun () -> Sys.remove file)
          (fun () ->
            Alcotest.(check bool) "come" true (until ~clock (shows [ file ])));
        Alcotest.(check bool) "gone" true (until ~clock (shows [])))

let long = "long enough a text that it wraps in a narrow frame, twice"

let a_frame_holds_what_wraps () =
  while_running (fun ~clock ->
      let narrow = ref None and beside_room = ref None in
      let within width heard child =
        Frame.make ~width:(Const (Frame.Exactly width))
          ~align:(Const Frame.Left) ~valign:(Const Frame.Top)
          ~children:
            [
              Const
                (Backdrop.make
                   ~draw:(Const (fun (_ : Drawing.size) -> []))
                   ~on_size:(fun size -> heard := Some size.height)
                   ~children:[ Const child ] ());
            ]
          ()
      in
      let paragraph () = Paragraph.make ~children:[ Const long ] () in
      Window.make ~title:(Const "Frames") ~on_close:ignore
        ~children:
          [
            Const (within 12. narrow (paragraph ()));
            Const
              (within 40. beside_room
                 (Frame.make ~width:(Const (Frame.Exactly 12.))
                    ~align:(Const Frame.Right)
                    ~children:
                      [
                        Const
                          (Column.make ~children:[ Const (paragraph ()) ] ());
                      ]
                    ()));
          ]
        ();
      fun () ->
        Alcotest.(check bool)
          "both are shown" true
          (until ~clock (fun () ->
               Option.is_some !narrow && Option.is_some !beside_room));
        Alcotest.(check (option (float 1.)))
          "as tall with room beside it" !narrow !beside_room)

external uncovered_edges : string -> int = "test_search_field_uncovered_edges"

let a_search_field_keeps_its_frame () =
  while_running (fun ~clock ->
      Window.make ~title:(Const "Search field") ~on_close:ignore
        ~children:
          [
            Const
              (Search_field.make ~hint:(Const "Search") ~text:(Const "")
                 ~on_change:ignore ());
          ]
        ();
      fun () ->
        Alcotest.(check bool)
          "its frame shows above and below it" true
          (until ~clock (fun () -> uncovered_edges "Search field" = 0)))

let details_leave_no_row_for_nothing () =
  while_running (fun ~clock ->
      let full = ref None and with_empty = ref None in
      let item name value : _ Reactive.fixed =
        Const
          (Details.Item.make ~name:(Const name) ~children:[ Const value ] ())
      in
      let within heard items =
        Reactive.Const
          (Frame.make ~width:(Const (Frame.Exactly 17.))
             ~align:(Const Frame.Left) ~valign:(Const Frame.Top)
             ~children:
               [
                 Const
                   (Backdrop.make
                      ~draw:(Const (fun (_ : Drawing.size) -> []))
                      ~on_size:(fun size -> heard := Some size.height)
                      ~children:[ Const (Details.make ~children:items ()) ]
                      ());
               ]
             ())
      in
      let rows () = [ item "Developer" "Sente"; item "Genre" long ] in
      Window.make ~title:(Const "Details") ~on_close:ignore
        ~children:
          [
            within full (rows ());
            within with_empty (item "Console" "" :: rows ());
          ]
        ();
      fun () ->
        Alcotest.(check bool)
          "both are shown" true
          (until ~clock (fun () ->
               Option.is_some !full && Option.is_some !with_empty));
        Alcotest.(check (option (float 1.))) "as tall" !full !with_empty)

external is_active : string -> bool = "test_front_is_active"
external minimize : string -> unit = "test_front_minimize"
external give : string -> unit = "test_front_give"

let covering_id = "application/x-vnd.guitype-test-covering"

let cover () =
  Eio_main.run @@ fun _env ->
  match
    App.run ~id:covering_id ~about:(about "guitype-covering") (fun () ->
        Program.on_message (fun _sender ~name:_ _fields -> App.quit ());
        Window.make ~title:(Const "Covering") ~on_close:App.quit
          ~children:[ Const (Paragraph.make ~children:[ Const long ] ()) ]
          ())
  with
  | Ok () -> ()
  | Error e -> prerr_endline (App.error_to_string e)

let what_is_opened_comes_to_the_front ~minimized () =
  let title = "Opening"
  and second = "Second"
  and address = "https://example.org/" in
  while_running (fun ~clock ->
      let opened = ref [] in
      App.on_open (fun given -> opened := given);
      let window title =
        Window.make ~title:(Const title) ~on_close:ignore
          ~children:[ Const (Paragraph.make ~children:[ Const long ] ()) ]
          ()
      in
      window title;
      window second;
      fun () ->
        Alcotest.(check bool)
          "its second window in front" true
          (until ~clock (fun () -> is_active second));
        (match Program.start Sys.executable_name ~arguments:[ "--cover" ] with
        | Ok () -> ()
        | Error e -> Alcotest.fail (Program.error_to_string e));
        Fun.protect
          ~finally:(fun () ->
            match Program.send covering_id ~name:"quit" [] with
            | Ok () | Error (`Undelivered _) -> ())
          (fun () ->
            Alcotest.(check bool)
              "behind the other program" true
              (until ~clock (fun () -> not (is_active second)));
            if minimized then minimize title;
            give address;
            Alcotest.(check bool)
              "its main window in front" true
              (until ~clock (fun () -> is_active title));
            Alcotest.(check (list string)) "opened" [ address ] !opened))

let tests () =
  Alcotest.run "haiku"
    [
      ( "settings",
        [
          Alcotest.test_case "kept, with another" `Quick settings_kept;
          Alcotest.test_case "the first" `Quick settings_first;
          Alcotest.test_case "that cannot be read" `Quick settings_unreadable;
          Alcotest.test_case "that cannot be written" `Quick settings_unwritable;
        ] );
      ( "attributes",
        [
          Alcotest.test_case "each type comes back as written" `Quick round_trip;
          Alcotest.test_case "none where there is none" `Quick missing;
          Alcotest.test_case "a file's type" `Quick file_type;
          Alcotest.test_case "copied whatever its type" `Quick copy;
          Alcotest.test_case "no thumbnail, no background" `Quick
            thumbnail_and_flags;
          Alcotest.test_case "no thumbnail of no picture" `Quick
            no_thumbnail_of_no_picture;
        ] );
      ( "programs",
        [ Alcotest.test_case "none found, none started" `Quick programs ] );
      ("free space", [ Alcotest.test_case "on the boot disk" `Quick free_space ]);
      ( "messages",
        [
          Alcotest.test_case "each kind comes back as written" `Quick
            message_round_trip;
          Alcotest.test_case "none from no file" `Quick message_missing;
        ] );
      ( "places",
        [
          Alcotest.test_case "the system's folders" `Quick folders;
          Alcotest.test_case "the Trash, restorable" `Quick trash;
        ] );
      ( "locale",
        [ Alcotest.test_case "a date as the locale writes it" `Quick date ] );
      ( "Package Kit",
        [
          Alcotest.test_case "installed" `Quick packages_installed;
          Alcotest.test_case "repositories" `Quick repositories_are_read;
          Alcotest.test_case "versions" `Quick versions_compare;
          Alcotest.test_case "a document is no package" `Quick
            a_document_is_no_package;
          Alcotest.test_case "declined" `Quick a_change_is_declined;
          Alcotest.test_case "an unknown package" `Quick
            an_unknown_package_fails;
        ] );
      ( "queries",
        [
          Alcotest.test_case "a string held, in any case" `Quick name_holds;
          Alcotest.test_case "followed" `Quick a_query_is_followed;
        ] );
      ( "messages between programs",
        [
          Alcotest.test_case "answered, by a code" `Quick
            (a_program_answers "ask!");
          Alcotest.test_case "answered, by a longer name" `Quick
            (a_program_answers "a question");
        ] );
      ( "frames",
        [
          Alcotest.test_case "as tall as what wraps in it" `Quick
            a_frame_holds_what_wraps;
          Alcotest.test_case "a long value under an empty one" `Quick
            details_leave_no_row_for_nothing;
          Alcotest.test_case "a search field keeps its frame" `Quick
            a_search_field_keeps_its_frame;
        ] );
      ( "opened while it runs",
        [
          Alcotest.test_case "comes to the front" `Quick
            (what_is_opened_comes_to_the_front ~minimized:false);
          Alcotest.test_case "comes back from Deskbar" `Quick
            (what_is_opened_comes_to_the_front ~minimized:true);
        ] );
      ( "log",
        [
          Alcotest.test_case "a line reaches the system log" `Quick
            a_line_reaches_the_system_log;
        ] );
    ]

let () =
  if Array.mem "--answer" Sys.argv then answer ()
  else if Array.mem "--cover" Sys.argv then cover ()
  else tests ()
