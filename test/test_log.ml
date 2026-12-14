module Log = Guitype.Log

let src = Logs.Src.create "guitype-test" ~doc:"This test's own lines"

module L = (val Logs.src_log src : Logs.LOG)

let lines ?level ?sources f =
  let kept = ref [] in
  Log.setup ?level ?sources ~out:(fun line -> kept := line :: !kept) ();
  f ();
  List.rev !kept

let a_line_says_its_level_and_source () =
  Alcotest.(check (list string))
    "the line"
    [ "warning guitype-test: the disk is nearly full" ]
    (lines (fun () -> L.warn (fun m -> m "the disk is nearly full")))

let below_the_level_is_left_out () =
  Alcotest.(check (list string))
    "info and up"
    [ "info guitype-test: started"; "error guitype-test: lost" ]
    (lines (fun () ->
         L.debug (fun m -> m "how");
         L.info (fun m -> m "started");
         L.err (fun m -> m "lost")))

let a_source_named_has_its_own_level () =
  Alcotest.(check (list string))
    "debug for this source"
    [ "debug guitype-test: how" ]
    (lines ~level:(Some Logs.Warning)
       ~sources:[ ("guitype-test", Some Logs.Debug) ]
       (fun () -> L.debug (fun m -> m "how")))

let a_line_is_one_line () =
  Alcotest.(check (list string))
    "its line ends joined"
    [ "error guitype-test: failed | at one | at two" ]
    (lines (fun () -> L.err (fun m -> m "failed\nat one\n\nat two\n")))

let () =
  Alcotest.run "log"
    [
      ( "lines",
        [
          Alcotest.test_case "say their level and source" `Quick
            a_line_says_its_level_and_source;
          Alcotest.test_case "below the level are left out" `Quick
            below_the_level_is_left_out;
          Alcotest.test_case "a source named has its own level" `Quick
            a_source_named_has_its_own_level;
          Alcotest.test_case "are one line each" `Quick a_line_is_one_line;
        ] );
    ]
