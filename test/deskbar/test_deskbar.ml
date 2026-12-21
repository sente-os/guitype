module Haiku = Guitype_haiku

let name = "guitype test item"

let item name =
  let listing = Unix.open_process_in "desklink --list" in
  let lines = In_channel.input_lines listing in
  ignore (Unix.close_process_in listing : Unix.process_status);
  List.find_map
    (fun line ->
      Scanf.sscanf_opt line "Item %d: '%[^']'" (fun id named ->
          if String.equal named name then Some id else None)
      |> Option.join)
    lines
  |> Option.value ~default:(-1)

let until ~clock ready =
  let rec go tries =
    ready ()
    || tries > 0
       &&
       (Eio.Time.Mono.sleep_span clock Mtime.Span.(50 * ms);
        go (tries - 1))
  in
  go 200

let ok what = function
  | Ok () -> ()
  | Error e -> Alcotest.failf "%s: %s" what (Haiku.error_to_string e)

let copy ~into =
  let bytes = In_channel.with_open_bin "tray_item" In_channel.input_all in
  Out_channel.with_open_bin into (fun out ->
      Out_channel.output_string out bytes)

let an_item_outlives_an_update () =
  Eio_main.run @@ fun env ->
  let clock = Eio.Stdenv.mono_clock env in
  let folder = Filename.temp_dir "guitype" "deskbar" in
  let path = Filename.concat folder "Deskbar item" in
  let update = Filename.concat folder "Deskbar item.new" in
  copy ~into:path;
  Fun.protect
    ~finally:(fun () ->
      ignore (Haiku.Deskbar.remove name : (unit, Haiku.error) result);
      List.iter
        (fun file -> if Sys.file_exists file then Sys.remove file)
        [ path; update ];
      Sys.rmdir folder)
    (fun () ->
      ok "added" (Haiku.Deskbar.add ~name path);
      let first = item name in
      Alcotest.(check bool) "in the tray" true (first >= 0);
      copy ~into:update;
      Sys.rename update path;
      Alcotest.(check bool)
        "made again from the new file" true
        (until ~clock (fun () ->
             let now = item name in
             now >= 0 && now <> first));
      ok "removed" (Haiku.Deskbar.remove name);
      Alcotest.(check int) "gone once removed" (-1) (item name))

let () =
  Alcotest.run "deskbar"
    [
      ( "tray",
        [
          Alcotest.test_case "an item outlives an update" `Quick
            an_item_outlives_an_update;
        ] );
    ]
