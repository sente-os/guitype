module App = Guitype.App
module Backdrop = Guitype.Backdrop
module Button = Guitype.Button
module Canvas = Guitype.Canvas
module Checkbox = Guitype.Checkbox
module Choice = Guitype.Choice
module Color = Guitype.Color
module Column = Guitype.Column
module Details = Guitype.Details
module Dialog = Guitype.Dialog
module Drawing = Guitype.Drawing
module Dropdown = Guitype.Dropdown
module Files = Guitype.Files
module Frame = Guitype.Frame
module Haiku = Guitype_haiku
module Label = Guitype.Label
module List_view = Guitype.List_view
module Log = Guitype.Log
module Menu = Guitype.Menu
module Message = Guitype.Message
module Navigator = Guitype.Navigator
module Palette = Guitype.Palette
module Paragraph = Guitype.Paragraph
module Program = Guitype.Program
module Reactive = Guitype.Reactive
module Search_field = Guitype.Search_field
module Setting = Guitype.Setting
module Sidebar = Guitype.Sidebar
module Show = Guitype.Show
module Tabs = Guitype.Tabs
module Tile = Guitype.Tile
module Window = Guitype.Window
module Wrap = Guitype.Wrap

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
  let ran = ref false in
  match
    App.run ~id:"application/x-vnd.guitype-test" ~about:(about settings_name)
      (fun () ->
        let check = f ~clock:(Eio.Stdenv.mono_clock env) in
        ran := true;
        App.fork (fun () -> Fun.protect ~finally:App.quit check))
  with
  | Ok () -> Alcotest.(check bool) "it ran" true !ran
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

external selected_in : string -> int = "test_search_field_selected"

let a_search_field_given_the_keyboard_is_typed_over () =
  let title = "Typed over" in
  while_running (fun ~clock ->
      let text, set_text = Reactive.create_signal "first" in
      let field =
        Search_field.make ~hint:(Const "Search")
          ~text:(Derived (fun () -> Reactive.get text))
          ~on_change:ignore ()
      in
      Window.make ~title:(Const title) ~on_close:ignore
        ~children:[ Const field ] ();
      fun () ->
        let is_selected what length =
          Guitype.View.focus field;
          Alcotest.(check bool)
            what true
            (until ~clock (fun () -> Int.equal length (selected_in title)))
        in
        is_selected "all of it" 5;
        (* It has the keyboard still, and its text is given by the program. *)
        Reactive.set set_text "another";
        Alcotest.(check bool)
          "none of it" true
          (until ~clock (fun () -> Int.equal 0 (selected_in title)));
        is_selected "all of it again" 7)

external unlike_in_a_part : string -> int = "test_front_unlike_in_a_part"

(* As when a window that covered a part of it goes. Where the system's sizes are
   doubled, a canvas is drawn another way, which this does not try. *)
let a_part_uncovered_is_drawn draw () =
  let title = "Uncovered" in
  while_running (fun ~clock ->
      let whole (size : Drawing.size) : unit Drawing.t list =
        [
          draw
            ({ left = 0.; top = 0.; right = size.width; bottom = size.height }
              : Drawing.rect);
        ]
      in
      Window.make ~title:(Const title) ~on_close:ignore
        ~children:
          [
            Const
              (Canvas.make ~width:(Const 40.)
                 ~height:(Const (fun _ -> 3.))
                 ~draw:(Const whole) ());
          ]
        ();
      fun () ->
        Alcotest.(check bool)
          "it is drawn" true
          (until ~clock (fun () -> unlike_in_a_part title >= 0));
        Alcotest.(check int)
          "the part is as the rest" 0 (unlike_in_a_part title))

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

external look : string -> int = "test_front_look"
external width : string -> int = "test_front_width"
external menu_is_open : unit -> bool = "test_front_menu_is_open"

type asked = Relaunch | Settings | Quit | Tray

external ask : asked -> unit = "test_front_ask"

let words text = Reactive.Const (Paragraph.make ~children:[ Const text ] ())

let a_document_comes_back_from_full_screen () =
  let title = "Full document" in
  while_running (fun ~clock ->
      let full, set_full = Reactive.create_signal false in
      Window.make ~title:(Const title) ~document:(Const true)
        ~full_screen:(Derived (fun () -> Reactive.get full))
        ~on_close:ignore
        ~children:[ words long ]
        ();
      fun () ->
        Alcotest.(check bool)
          "shown" true
          (until ~clock (fun () -> is_active title));
        let before = look title in
        Reactive.set set_full true;
        Alcotest.(check bool)
          "full" true
          (until ~clock (fun () -> look title <> before));
        Reactive.set set_full false;
        Alcotest.(check bool)
          "a document's window again" true
          (until ~clock ~tries:20 (fun () -> look title = before)))

let a_fitted_window_stays_full () =
  let title = "Full and fitted" in
  while_running (fun ~clock ->
      let full, set_full = Reactive.create_signal false in
      let text, set_text = Reactive.create_signal "short" in
      Window.make ~title:(Const title) ~resizable:(Const false)
        ~full_screen:(Derived (fun () -> Reactive.get full))
        ~on_close:ignore
        ~children:
          [
            Const
              (Paragraph.make
                 ~children:[ Derived (fun () -> Reactive.get text) ]
                 ());
          ]
        ();
      fun () ->
        Alcotest.(check bool)
          "shown" true
          (until ~clock (fun () -> is_active title));
        let fitted = width title in
        Reactive.set set_full true;
        Alcotest.(check bool)
          "full" true
          (until ~clock (fun () -> width title > fitted));
        let whole = width title in
        Reactive.set set_text long;
        Eio.Time.Mono.sleep_span clock Mtime.Span.(300 * ms);
        Alcotest.(check int) "as wide with other text" whole (width title);
        Reactive.set set_full false;
        Alcotest.(check bool)
          "fitted again" true
          (until ~clock ~tries:20 (fun () -> width title < whole)))

let a_cancelled_menu_closes () =
  while_running (fun ~clock ->
      Window.make ~title:(Const "Asking") ~on_close:ignore
        ~children:[ words long ]
        ();
      fun () ->
        Alcotest.(check bool)
          "shown" true
          (until ~clock (fun () -> is_active "Asking"));
        let chosen =
          Eio.Fiber.first
            (fun () -> Dialog.menu [ [ ("Rock", ()); ("Paper", ()) ] ])
            (fun () ->
              Alcotest.(check bool) "open" true (until ~clock menu_is_open);
              None)
        in
        Alcotest.(check bool) "none chosen" true (Option.is_none chosen);
        Alcotest.(check bool)
          "gone" true
          (until ~clock ~tries:20 (fun () -> not (menu_is_open ()))))

let menus_go_with_their_window () =
  while_running (fun ~clock ->
      let opened title =
        Reactive.create_root (fun dispose ->
            Window.make ~title:(Const title) ~on_close:ignore
              ~menus:
                (Const
                   [
                     Menu.make ~title:(Const "Edit")
                       ~children:
                         [
                           Const
                             (Menu.Item.make ~on_click:ignore
                                ~children:[ Const "Copy" ] ());
                         ]
                       ();
                   ])
              ~children:[ Const (Navigator.Menu.make ()); words long ]
              ();
            dispose)
      in
      let dispose = opened "With menus" in
      fun () ->
        Alcotest.(check bool)
          "shown" true
          (until ~clock (fun () -> is_active "With menus"));
        dispose ();
        Alcotest.(check bool)
          "gone" true
          (until ~clock (fun () -> look "With menus" = -1)))

let what_the_system_asks_is_heard () =
  while_running (fun ~clock ->
      let heard = ref [] in
      let hear name = heard := name :: !heard in
      let frame = ref None in
      App.on_reopen (fun () -> hear "reopen");
      App.on_settings (fun () -> hear "settings");
      App.on_quit (fun () -> hear "quit");
      App.on_tray (fun at ->
          frame := Some at;
          hear "tray");
      Window.make ~title:(Const "Asked")
        ~on_close:(fun () -> hear "close")
        ~children:[ words long ]
        ();
      fun () ->
        Alcotest.(check bool)
          "shown" true
          (until ~clock (fun () -> is_active "Asked"));
        List.iter ask [ Relaunch; Settings; Tray; Quit ];
        Alcotest.(check bool)
          "all heard" true
          (until ~clock (fun () -> List.length !heard >= 5));
        Alcotest.(check (list string))
          "each once, the windows' closing with the quitting"
          [ "reopen"; "settings"; "tray"; "quit"; "close" ]
          (List.rev !heard);
        Alcotest.(check bool)
          "the tray item's frame" true
          (match !frame with
          | None -> false
          | Some at ->
              Drawing.same_rect at
                { left = 1.; top = 2.; right = 3.; bottom = 4. }))

exception Failed

let fail () =
  Eio_main.run @@ fun env ->
  match
    App.run ~id:"application/x-vnd.guitype-test-failing"
      ~about:(about "guitype-failing") (fun () ->
        let never : _ Reactive.accessor = Const false in
        Window.make ~title:(Const "Failing") ~on_close:ignore
          ~children:[ words long ]
          ();
        Palette.make ~shown:never ~on_dismiss:ignore ~children:[ words long ] ();
        App.fork (fun () ->
            Eio.Time.Mono.sleep_span
              (Eio.Stdenv.mono_clock env)
              Mtime.Span.(300 * ms);
            raise Failed))
  with
  | Ok () | Error _ -> exit 1
  | exception Failed -> exit 7

type ending = Ended of Unix.process_status | Hung

let ending_of ?(program = Sys.executable_name) arguments =
  Eio_main.run @@ fun env ->
  let clock = Eio.Stdenv.mono_clock env in
  let pid =
    Unix.create_process program
      (Array.of_list (program :: arguments))
      Unix.stdin Unix.stdout Unix.stderr
  in
  let ended = ref None in
  let has_ended () =
    (match Unix.waitpid [ WNOHANG ] pid with
    | 0, _ -> ()
    | _, status -> ended := Some status);
    Option.is_some !ended
  in
  if until ~clock ~tries:200 has_ended then
    Option.fold !ended ~none:Hung ~some:(fun status -> Ended status)
  else (
    Unix.kill pid Sys.sigkill;
    ignore (Unix.waitpid [] pid : int * Unix.process_status);
    Hung)

let ending =
  Alcotest.testable
    (fun ppf -> function
      | Hung -> Format.pp_print_string ppf "hung"
      | Ended (WEXITED code) -> Format.fprintf ppf "exited with %d" code
      | Ended (WSIGNALED signal | WSTOPPED signal) ->
          Format.fprintf ppf "ended by signal %d" signal)
    (fun a b ->
      match (a, b) with
      | Hung, Hung -> true
      | Ended (WEXITED a), Ended (WEXITED b) -> Int.equal a b
      | (Hung | Ended _), _ -> false)

let a_failure_ends_the_program () =
  Alcotest.check ending "by its own exception" (Ended (WEXITED 7))
    (ending_of [ "--fail" ])

let says_where_it_is_installed expected =
  match Files.installation () with
  | Ok folder when String.equal folder expected -> exit 0
  | Ok folder ->
      prerr_endline folder;
      exit 1
  | Error e ->
      prerr_endline (Files.error_to_string e);
      exit 2

let installation () =
  Alcotest.(check bool)
    "none where it was built" true
    (Result.is_error (Files.installation ()));
  let data = folder Data in
  let program = Filename.concat data "guitype-installation-test" in
  Fun.protect
    ~finally:(fun () -> Sys.remove program)
    (fun () ->
      Out_channel.with_open_gen
        [ Open_wronly; Open_creat; Open_trunc; Open_binary ] 0o755 program
        (fun out ->
          In_channel.with_open_bin Sys.executable_name (fun from ->
              Out_channel.output_string out (In_channel.input_all from)));
      Alcotest.check ending "the person's own" (Ended (WEXITED 0))
        (ending_of ~program [ "--installed-in"; Filename.dirname data ]))

external no_debugger : unit -> unit = "test_front_no_debugger"
external press_box : string -> int = "test_front_press_box"
external box : string -> int = "test_front_box"
external invoke_choice : string -> int -> int = "test_front_invoke_choice"
external choice : string -> int = "test_front_choice"
external choice_width : string -> int = "test_front_choice_width"
external open_choice : string -> int = "test_front_open_choice"
external click_button : string -> int = "test_front_click_button"
external choice_is_open : string -> bool = "test_front_choice_is_open"
external menu_items : string -> int = "test_front_menu_items"
external is_tracked : unit -> bool = "test_front_is_tracked"
external windows_shown : unit -> int = "test_front_windows_shown"
external type_in_choice : string -> int -> bool = "test_front_type_in_choice"
external select_line : string -> int -> int = "test_front_select_line"
external line : string -> int = "test_front_line"
external select_tab : string -> int -> int = "test_front_select_tab"
external tab : string -> int = "test_front_tab"
external press_text : string -> bool -> int = "test_front_press_text"
external color_of : string -> int = "test_front_color"

let is what holds = Alcotest.(check bool) what true holds
let wait clock n = Eio.Time.Mono.sleep_span clock Mtime.Span.(n * ms)
let get = Reactive.get

let window ?program_menu title children =
  Window.make ~title:(Const title) ~on_close:ignore ?program_menu ~children ()

let quits_with_a_menu_open () =
  for _ = 1 to 3 do
    while_running (fun ~clock ->
        window "Asking" [ words long ];
        fun () ->
          is "shown" (until ~clock (fun () -> is_active "Asking"));
          App.fork (fun () ->
              ignore
                (Dialog.menu [ [ ("Rock", ()); ("Paper", ()) ] ] : _ option));
          is "open" (until ~clock menu_is_open));
    is "closed with the program" (not (menu_is_open ()))
  done

let big_picture path =
  Out_channel.with_open_bin path (fun out ->
      let side = 2000 in
      Printf.fprintf out "P6 %d %d 255\n" side side;
      let row = String.make (3 * side) '\x80' in
      for _ = 1 to side do
        Out_channel.output_string out row
      done)

let quits_while_pictures_are_read () =
  with_file @@ fun path ->
  big_picture path;
  for run = 0 to 7 do
    while_running (fun ~clock ->
        window "Pictures"
          [
            Const
              (Canvas.make ~width:(Const 10.)
                 ~height:(Const (fun _ -> 100.))
                 ~draw:
                   (Const
                      (fun (size : Drawing.size) ->
                        List.iter
                          (fun height ->
                            ignore
                              (size.read ~height path : Drawing.picture option))
                          [ 900.; 901.; 902. ];
                        ([] : unit Drawing.t list)))
                 ());
          ];
        fun () ->
          is "shown" (until ~clock (fun () -> is_active "Pictures"));
          wait clock (30 * run));
    Thread.delay 0.2
  done

let a_menu_button_goes_with_its_window () =
  while_running (fun ~clock ->
      let opened () =
        Reactive.create_root (fun dispose ->
            window "Program menu"
              ~program_menu:
                (Const
                   (List.init 5 (fun i ->
                        Menu.Item.make ~on_click:ignore
                          ~children:[ Const (Int.to_string i) ]
                          ())))
              [ Derived (fun () -> Navigator.Menu.make ()); words long ];
            dispose)
      in
      fun () ->
        for _ = 1 to 5 do
          let dispose = opened () in
          is "shown" (until ~clock (fun () -> is_active "Program menu"));
          dispose ();
          is "gone" (until ~clock (fun () -> look "Program menu" = -1))
        done)

let a_menu_button_made_again_has_its_menu () =
  let title = "Made again" in
  while_running (fun ~clock ->
      let made, make = Reactive.create_signal 0 in
      window title
        ~program_menu:
          (Const
             [
               Menu.Item.make ~on_click:ignore ~children:[ Const "Refresh" ] ();
             ])
        [
          Derived
            (fun () ->
              ignore (get made : int);
              Navigator.Menu.make ());
          words long;
        ];
      fun () ->
        is "shown" (until ~clock (fun () -> is_active title));
        let items = menu_items title in
        is "it has a menu" (items > 0);
        for again = 1 to 3 do
          Reactive.set make again;
          wait clock 100;
          Alcotest.(check int) "the same menu" items (menu_items title)
        done)

let choose_from ~clock title chosen =
  Alcotest.(check int) "opened" 0 (open_choice title);
  is "open" (until ~clock (fun () -> choice_is_open title));
  let down = 0x1f and enter = 0x0a in
  List.iter
    (fun key ->
      wait clock 100;
      is "typed" (type_in_choice title key))
    [ down; enter ];
  is "chosen" (until ~clock ~tries:20 chosen)

let pair_choice ~chosen ~on_choose =
  Choice.make ~choices:(Const [ ("One", 1); ("Two", 2) ]) ~chosen ~on_choose ()

let many_labels () =
  Column.make
    ~children:
      (List.init 300 (fun i ->
           Reactive.Const (Label.make ~children:[ Const (Int.to_string i) ] ())))
    ()

let a_choice_goes_as_it_is_chosen_from () =
  while_running (fun ~clock ->
      let chosen, choose = Reactive.create_signal 0 in
      window "Choosing"
        [
          Derived
            (fun () ->
              if get chosen > 0 then many_labels ()
              else Label.make ~children:[ Const "none" ] ());
          Derived
            (fun () ->
              if get chosen > 0 then Label.make ~children:[ Const "gone" ] ()
              else
                pair_choice
                  ~chosen:(Const (Int.equal 1))
                  ~on_choose:(Reactive.set choose));
        ];
      fun () ->
        is "shown" (until ~clock (fun () -> is_active "Choosing"));
        for _ = 1 to 4 do
          choose_from ~clock "Choosing" (fun () -> get chosen > 0);
          is "gone" (until ~clock (fun () -> choice "Choosing" = -1));
          Reactive.set choose 0;
          is "back" (until ~clock (fun () -> choice "Choosing" <> -1))
        done)

let a_choice_goes_while_it_is_open () =
  let title = "Open choice" in
  while_running (fun ~clock ->
      let shown, show = Reactive.create_signal true in
      window title
        [
          Derived
            (fun () ->
              if get shown then
                pair_choice ~chosen:(Const (Int.equal 1)) ~on_choose:ignore
              else Label.make ~children:[ Const "gone" ] ());
        ];
      fun () ->
        is "shown" (until ~clock (fun () -> is_active title));
        for _ = 1 to 4 do
          Alcotest.(check int) "opened" 0 (open_choice title);
          is "open" (until ~clock (fun () -> choice_is_open title));
          wait clock 100;
          Reactive.set show false;
          is "gone" (until ~clock (fun () -> choice title = -1));
          is "its menu too" (until ~clock (fun () -> not (is_tracked ())));
          Reactive.set show true;
          is "back" (until ~clock (fun () -> choice title <> -1))
        done)

(* A press outside an open menu is the menu's; one after it has gone, with the
   field it was opened from too, is what it lands on's. *)
let a_press_outside_a_menu () =
  let title = "Outside a menu" in
  let clicks = ref 0 in
  while_running (fun ~clock ->
      let shown, show = Reactive.create_signal true in
      window title
        [
          Const
            (Button.make
               ~on_click:(fun () -> incr clicks)
               ~children:[ Const "Click" ] ());
          Derived
            (fun () ->
              if get shown then
                pair_choice ~chosen:(Const (Int.equal 1)) ~on_choose:ignore
              else Label.make ~children:[ Const "gone" ] ());
        ];
      fun () ->
        let click () = Alcotest.(check int) "pressed" 0 (click_button title) in
        is "shown" (until ~clock (fun () -> is_active title));
        click ();
        is "clicked" (until ~clock (fun () -> !clicks = 1));
        Alcotest.(check int) "opened" 0 (open_choice title);
        is "open" (until ~clock (fun () -> choice_is_open title));
        click ();
        wait clock 300;
        Alcotest.(check int) "not clicked under the menu" 1 !clicks;
        Reactive.set show false;
        is "gone" (until ~clock (fun () -> choice title = -1));
        is "its menu too" (until ~clock (fun () -> not (is_tracked ())));
        click ();
        is "clicked again" (until ~clock (fun () -> !clicks = 2)))

let a_window_goes_as_its_choice_is_chosen_from () =
  while_running (fun ~clock ->
      let shown, show = Reactive.create_signal true in
      window "Staying" [ words long ];
      Window.while_
        (Derived (fun () -> get shown))
        (fun () ->
          window "Leaving"
            [
              Const
                (pair_choice
                   ~chosen:(Const (Int.equal 1))
                   ~on_choose:(fun _ -> Reactive.set show false));
            ]);
      fun () ->
        for _ = 1 to 8 do
          is "shown" (until ~clock (fun () -> is_active "Leaving"));
          choose_from ~clock "Leaving" (fun () -> not (get shown));
          is "gone" (until ~clock (fun () -> look "Leaving" = -1));
          Reactive.set show true
        done)

let a_second_run_draws () =
  List.iter
    (fun (title, red, green) ->
      while_running (fun ~clock ->
          let fill = Drawing.Rgb (Color.rgb ~red ~green ~blue:0) in
          window title
            [
              Const
                (Canvas.make ~width:(Const 20.)
                   ~height:(Const (fun _ -> 20.))
                   ~draw:
                     (Const
                        (fun (size : Drawing.size) ->
                          [
                            (Drawing.fill fill
                               (Drawing.rounded ~radius:0.
                                  {
                                    left = 0.;
                                    top = 0.;
                                    right = size.width;
                                    bottom = size.height;
                                  })
                              : unit Drawing.t);
                          ]))
                   ());
            ];
          fun () ->
            is "shown" (until ~clock (fun () -> is_active title));
            is (title ^ " is drawn")
              (until ~clock (fun () ->
                   Int.equal (color_of title) ((red lsl 16) lor (green lsl 8))))))
    [ ("First run", 0, 160); ("Second run", 220, 0) ]

external signal_all_along : bool -> unit = "test_front_signal_all_along"
external threads_named : string -> int = "test_front_threads_named"

(* As a program it started sends when it ends. A signal wakes a thread that
   waits for another, which is then not over. It seldom comes at that moment, so
   each is ended over and over, for a while. *)
let signalled_over_and_over thread end_it =
  let clock = Eio_main.run Eio.Stdenv.mono_clock in
  let since = Eio.Time.Mono.now clock in
  let goes_on () =
    Mtime.Span.is_shorter
      (Mtime.span since (Eio.Time.Mono.now clock))
      ~than:Mtime.Span.(3 * s)
  in
  signal_all_along true;
  while goes_on () do
    end_it ();
    is "its thread is over" (Int.equal 0 (threads_named thread))
  done;
  signal_all_along false

let signals_come_as_it_starts_and_ends () =
  signalled_over_and_over "gui application" (fun () ->
      while_running (fun ~clock:_ -> ignore))

let signals_come_as_a_change_is_called_off () =
  signalled_over_and_over "package change" (fun () ->
      Eio_main.run @@ fun env ->
      let soon =
        Eio.Time.Timeout.v (Eio.Stdenv.mono_clock env) Mtime.Span.(2 * ms)
      in
      match
        Eio.Time.Timeout.run soon (fun () ->
            Ok
              (P.change Uninstall [ "haiku" ]
                 ~confirm:(fun _ -> false)
                 ~on_progress:ignore))
      with
      | Error `Timeout | Ok (Ok () | Error (`Declined | `Package_kit _)) -> ())

let scenarios =
  [
    ("a menu open", quits_with_a_menu_open);
    ("pictures being read", quits_while_pictures_are_read);
    ("a menu button", a_menu_button_goes_with_its_window);
    ("a menu button made again", a_menu_button_made_again_has_its_menu);
    ("a choice chosen from", a_choice_goes_as_it_is_chosen_from);
    ("a choice open", a_choice_goes_while_it_is_open);
    ("outside a menu", a_press_outside_a_menu);
    ("a window chosen from", a_window_goes_as_its_choice_is_chosen_from);
    ("a second run", a_second_run_draws);
    ("signals", signals_come_as_it_starts_and_ends);
    ("signals as a change is called off", signals_come_as_a_change_is_called_off);
  ]

let alone name =
  no_debugger ();
  match List.assoc_opt name scenarios with
  | Some scenario -> scenario ()
  | None -> exit 3

let ends_well name () =
  Alcotest.check ending "it ends by itself" (Ended (WEXITED 0))
    (ending_of [ "--alone"; name ])

let what_is_refused_is_not_shown () =
  let title = "Refusing" in
  while_running (fun ~clock ->
      let heard = ref [] in
      let hear what = heard := what :: !heard in
      let entry value =
        Sidebar.Entry { icon = Type "text/plain"; text = value; value }
      in
      let page name : _ Reactive.fixed =
        Const (Tabs.Tab.make ~title:(Const name) ~children:[ words name ] ())
      in
      window title
        [
          Const
            (Checkbox.make ~checked:(Const false)
               ~on_toggle:(fun _ -> hear "box")
               ~children:[ Const "Refused" ] ());
          Const
            (pair_choice
               ~chosen:(Const (Int.equal 1))
               ~on_choose:(fun _ -> hear "choice"));
          Const
            (List_view.make
               ~lines:(Const (List.map entry [ "a"; "b" ]))
               ~selected:(Const (String.equal "a"))
               ~on_select:(fun _ -> hear "list")
               ());
          Const
            (Tabs.make ~selected:(Const 0)
               ~on_select:(fun _ -> hear "tabs")
               ~children:[ page "First"; page "Second" ]
               ());
        ];
      fun () ->
        let state () = (box title, choice title, line title, tab title) in
        let as_it_is (a, b, c, d) = a = 0 && b = 0 && c = 0 && d = 0 in
        is "shown" (until ~clock (fun () -> as_it_is (state ())));
        List.iter
          (fun (what, press) ->
            Alcotest.(check int) (what ^ " pressed") 0 (press ());
            is (what ^ " heard")
              (until ~clock (fun () -> List.exists (String.equal what) !heard));
            is
              (what ^ " as the program has it")
              (until ~clock ~tries:20 (fun () -> as_it_is (state ()))))
          [
            ("box", fun () -> press_box title);
            ("choice", fun () -> invoke_choice title 1);
            ("list", fun () -> select_line title 1);
            ("tabs", fun () -> select_tab title 1);
          ])

let a_choice_of_none_shows_none () =
  let title = "None chosen" in
  while_running (fun ~clock ->
      let chosen, choose = Reactive.create_signal 1 in
      window title
        [
          Const
            (pair_choice
               ~chosen:(Derived (fun () -> Int.equal (get chosen)))
               ~on_choose:ignore);
        ];
      fun () ->
        is "the first" (until ~clock (fun () -> choice title = 0));
        Reactive.set choose 2;
        is "the second" (until ~clock (fun () -> choice title = 1));
        Reactive.set choose 7;
        is "none" (until ~clock ~tries:20 (fun () -> choice title = -2)))

let a_dropdown_closes_though_its_view_has_gone () =
  let title = "Dropping" in
  while_running (fun ~clock ->
      let shown, show = Reactive.create_signal true in
      let under = Label.make ~children:[ Const "Under" ] () in
      let other = Label.make ~children:[ Const "Other" ] () in
      window title
        [ Derived (fun () -> if get shown then under else other); words long ];
      Dropdown.make ~under:(Const under)
        ~shown:(Derived (fun () -> get shown))
        ~on_dismiss:ignore
        ~children:[ words "Dropped" ]
        ();
      fun () ->
        is "both shown" (until ~clock (fun () -> windows_shown () = 2));
        Reactive.set show false;
        is "the window alone"
          (until ~clock ~tries:20 (fun () -> windows_shown () = 1)))

let a_fitted_choice_is_as_wide_as_its_widest () =
  let title = "Fitted" in
  while_running (fun ~clock ->
      let chosen, choose = Reactive.create_signal 1 in
      let wide, set_wide = Reactive.create_signal true in
      window title
        [
          Const
            (Choice.make ~fitted:(Const true)
               ~choices:
                 (Derived
                    (fun () ->
                      [
                        ("A", 1);
                        ((if get wide then "A much longer choice" else "B"), 2);
                      ]))
               ~chosen:(Derived (fun () -> Int.equal (get chosen)))
               ~on_choose:ignore ());
          words long;
        ];
      fun () ->
        is "shown" (until ~clock (fun () -> choice title = 0));
        let width = choice_width title in
        Reactive.set choose 2;
        is "the longer chosen" (until ~clock (fun () -> choice title = 1));
        wait clock 200;
        Alcotest.(check int) "as wide" width (choice_width title);
        Reactive.set set_wide false;
        is "narrower with shorter choices"
          (until ~clock ~tries:20 (fun () -> choice_width title < width)))

let a_paragraph_in_a_tile_is_pressed_with_it () =
  let title = "A tile" in
  while_running (fun ~clock ->
      let pressed = ref 0 in
      window title
        [
          Const
            (Tile.make
               ~on_click:(fun () -> incr pressed)
               ~children:
                 [
                   Const
                     (Paragraph.make ~selectable:(Const false)
                        ~children:[ Const "Told in a tile" ] ());
                 ]
               ());
        ];
      fun () ->
        is "shown" (until ~clock (fun () -> is_active title));
        Alcotest.(check int) "lit with the tile" 1 (press_text title true);
        Alcotest.(check int) "and out again" 0 (press_text title false);
        is "the tile is clicked" (until ~clock (fun () -> !pressed = 1)))

let a_type_is_installed () =
  let type_ = "text/x-vnd.guitype-test"
  and app = "application/x-vnd.guitype-test" in
  let kept = Filename.concat (folder Settings) ("mime_db/" ^ type_) in
  Fun.protect ~finally:(fun () -> if Sys.file_exists kept then Sys.remove kept)
  @@ fun () ->
  while_running (fun ~clock:_ ->
      let opener = Alcotest.(check (option string)) in
      Alcotest.check ok "installed" (Ok ())
        (Haiku.File_type.install type_ ~description:"A test's file" ~app
           ~attributes:
             [
               {
                 name = "Test:Title";
                 label = "Title";
                 kind = String;
                 shown = true;
                 width = 10.;
                 indexed = false;
               };
             ]
           ());
      opener "opened by its program" (Some app) (Haiku.File_type.opener type_);
      let tracker = "application/x-vnd.Be-TRAK" in
      Alcotest.check ok "claimed" (Ok ())
        (Haiku.File_type.claim type_ ~app:tracker);
      opener "from one that is not installed" (Some tracker)
        (Haiku.File_type.opener type_);
      Alcotest.check ok "claimed again" (Ok ())
        (Haiku.File_type.claim type_ ~app);
      opener "not from one that is" (Some tracker)
        (Haiku.File_type.opener type_);
      Alcotest.check ok "set" (Ok ()) (Haiku.File_type.set_opener type_ ~app);
      opener "whatever opened it" (Some app) (Haiku.File_type.opener type_);
      ignore)

let a_file_has_a_type () =
  with_file @@ fun path ->
  Alcotest.check ok "set" (Ok ()) (Haiku.File_type.set ~type_:"text/html" path);
  Alcotest.(check (option string))
    "as it is set" (Some "text/html")
    (Haiku.File_type.of_file path);
  Alcotest.(check (option string))
    "none of no file" None
    (Haiku.File_type.of_file (path ^ ".gone"))

let a_program_is_signed () =
  with_file @@ fun path ->
  let program =
    In_channel.with_open_bin "/boot/system/bin/true" In_channel.input_all
  in
  Out_channel.with_open_bin path (fun out ->
      Out_channel.output_string out program);
  let signature = "application/x-vnd.guitype-test-signed" in
  Alcotest.check ok "signed" (Ok ())
    (Haiku.App_file.set_signature ~signature path);
  Alcotest.(check (option value))
    "its signature" (Some (String signature))
    (Haiku.Attribute.read ~name:"BEOS:APP_SIG" path)

external most_width : string -> int = "test_front_most_width"

let what_is_hidden_does_not_hold_a_window () =
  while_running (fun ~clock ->
      let some, set_some = Reactive.create_signal false in
      let title = "Hidden" in
      let shown () =
        Show.make
          ~when_:(Derived (fun () -> Reactive.get some))
          ~children:
            [ Const (fun () -> Paragraph.make ~children:[ Const long ] ()) ]
          ()
      in
      Window.make ~title:(Const title) ~on_close:ignore
        ~children:
          [
            Const (Paragraph.make ~children:[ Const long ] ());
            Const (Column.make ~children:[ Const (shown ()) ] ());
            Const (Wrap.make ~children:[ Const (shown ()) ] ());
          ]
        ();
      fun () ->
        let as_wide_as_wished () = most_width title > 10_000 in
        Alcotest.(check bool)
          "with nothing in them" true
          (until ~clock as_wide_as_wished);
        Reactive.set set_some true;
        Alcotest.(check bool)
          "with something in them" true
          (until ~clock as_wide_as_wished))

let deskbar_has_a_place () =
  while_running (fun ~clock:_ () ->
      let { Drawing.left; top; right; bottom } = Haiku.Deskbar.frame () in
      is "it has a size" (right > left && bottom > top))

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
          Alcotest.test_case "where the program is installed" `Quick
            installation;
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
          Alcotest.test_case "a search field given the keyboard is typed over"
            `Quick a_search_field_given_the_keyboard_is_typed_over;
          Alcotest.test_case "a part of a row of tabs uncovered" `Quick
            (a_part_uncovered_is_drawn (fun row -> Drawing.tab_row row []));
          Alcotest.test_case "a part of a field uncovered" `Quick
            (a_part_uncovered_is_drawn (fun frame ->
                 let left = frame.right *. 0.45 in
                 Drawing.field Document { frame with left }));
        ] );
      ( "opened while it runs",
        [
          Alcotest.test_case "comes to the front" `Quick
            (what_is_opened_comes_to_the_front ~minimized:false);
          Alcotest.test_case "comes back from Deskbar" `Quick
            (what_is_opened_comes_to_the_front ~minimized:true);
        ] );
      ( "windows",
        [
          Alcotest.test_case "a document back from full screen" `Quick
            a_document_comes_back_from_full_screen;
          Alcotest.test_case "a fitted one stays full" `Quick
            a_fitted_window_stays_full;
          Alcotest.test_case "a cancelled menu closes" `Quick
            a_cancelled_menu_closes;
          Alcotest.test_case "menus go with their window" `Quick
            menus_go_with_their_window;
          Alcotest.test_case "what the system asks is heard" `Quick
            what_the_system_asks_is_heard;
          Alcotest.test_case "a failure ends the program" `Quick
            a_failure_ends_the_program;
          Alcotest.test_case "what is refused is not shown" `Quick
            what_is_refused_is_not_shown;
          Alcotest.test_case "a choice of none shows none" `Quick
            a_choice_of_none_shows_none;
          Alcotest.test_case "a dropdown closes though its view has gone" `Quick
            a_dropdown_closes_though_its_view_has_gone;
          Alcotest.test_case "what is hidden does not hold a window" `Quick
            what_is_hidden_does_not_hold_a_window;
          Alcotest.test_case "a fitted choice is as wide as its widest" `Quick
            a_fitted_choice_is_as_wide_as_its_widest;
          Alcotest.test_case "a paragraph in a tile is pressed with it" `Quick
            a_paragraph_in_a_tile_is_pressed_with_it;
        ] );
      ( "ends well with",
        List.map
          (fun (name, _) -> Alcotest.test_case name `Quick (ends_well name))
          scenarios );
      ( "files and programs",
        [
          Alcotest.test_case "a type is installed" `Quick a_type_is_installed;
          Alcotest.test_case "a file has a type" `Quick a_file_has_a_type;
          Alcotest.test_case "a program is signed" `Quick a_program_is_signed;
          Alcotest.test_case "Deskbar has a place" `Quick deskbar_has_a_place;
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
  else if Array.mem "--fail" Sys.argv then fail ()
  else if Array.mem "--alone" Sys.argv then alone Sys.argv.(2)
  else if Array.mem "--installed-in" Sys.argv then
    says_where_it_is_installed Sys.argv.(2)
  else tests ()
