module L = (val Logs.src_log Source.src : Logs.LOG)

let level_name : Logs.level -> string = function
  | App -> "app"
  | Error -> "error"
  | Warning -> "warning"
  | Info -> "info"
  | Debug -> "debug"

let one_line message =
  String.split_on_char '\n' message
  |> List.map String.trim
  |> List.filter (fun part -> not (String.equal part ""))
  |> String.concat " | "

let reporter out =
  let report src level ~over k message =
    message (fun ?header:_ ?tags:_ format ->
        Format.kasprintf
          (fun text ->
            out level
              (Printf.sprintf "%s %s: %s" (level_name level) (Logs.Src.name src)
                 (one_line text));
            over ();
            k ())
          format)
  in
  { Logs.report }

let set_source_level (name, level) =
  List.iter
    (fun src ->
      if String.equal (Logs.Src.name src) name then Logs.Src.set_level src level)
    (Logs.Src.list ())

let log_uncaught exn backtrace =
  L.err (fun m ->
      m "%s, uncaught\n%s" (Printexc.to_string exn)
        (Printexc.raw_backtrace_to_string backtrace));
  Printexc.default_uncaught_exception_handler exn backtrace

let setup ?(level = Some Logs.Info) ?(sources = []) ?out () =
  let out =
    match out with
    | Some out -> fun (_ : Logs.level) line -> out line
    | None -> System.log
  in
  Printexc.record_backtrace true;
  Printexc.set_uncaught_exception_handler log_uncaught;
  (Logs.set_reporter
  [@litany.allow
    "restricted-dependency: Log.setup is what a program calls to configure its \
     log"])
    (reporter out);
  (Logs.set_level
  [@litany.allow
    "restricted-dependency: Log.setup is what a program calls to configure its \
     log"])
    level;
  List.iter set_source_level sources;
  System.start_log ()
