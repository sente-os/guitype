module Drawing = Guitype.Drawing

let points : Drawing.path -> Drawing.point list =
  List.concat_map (fun (step : Drawing.step) ->
      match step with
      | Move_to p | Line_to p -> [ p ]
      | Curve_to (a, b, c) -> [ a; b; c ]
      | Close -> [])

let ends : Drawing.path -> (float * float) list =
  List.filter_map (fun (step : Drawing.step) ->
      match step with
      | Move_to { x; y } | Line_to { x; y } | Curve_to (_, _, { x; y }) ->
          Some (x, y)
      | Close -> None)

let places = Alcotest.(list (pair (float 0.001) (float 0.001)))
let rect : Drawing.rect = { left = 0.; top = 0.; right = 10.; bottom = 4. }

let sharp () =
  Alcotest.check places "its corners"
    [ (0., 0.); (10., 0.); (10., 4.); (0., 4.) ]
    (ends (Drawing.rounded rect))

let round () =
  Alcotest.check places "a side in and out of each corner"
    [
      (0., 1.);
      (1., 0.);
      (9., 0.);
      (10., 1.);
      (10., 3.);
      (9., 4.);
      (1., 4.);
      (0., 3.);
    ]
    (ends (Drawing.rounded ~radius:1. rect))

let grid_fills () =
  let filled what ~width count expected =
    Alcotest.(check (list (list (float 0.))))
      what expected
      (List.map
         (fun ({ left; top; right; bottom } : Drawing.rect) ->
           [ left; top; right; bottom ])
         (Drawing.grid ~width ~least:200. ~gap:10. ~shape:2. count))
  in
  filled "none" ~width:300. 0 [];
  filled "one, in room for one" ~width:300. 1 [ [ 0.; 0.; 300.; 150. ] ];
  filled "one, in room for many, twice the least at most" ~width:900. 1
    [ [ 0.; 0.; 400.; 200. ] ];
  filled "one, in room for less" ~width:100. 1 [ [ 0.; 0.; 100.; 50. ] ];
  filled "two, just fitting" ~width:410. 2
    [ [ 0.; 0.; 200.; 100. ]; [ 210.; 0.; 410.; 100. ] ];
  filled "two, in room for three" ~width:640. 2
    [ [ 0.; 0.; 315.; 158. ]; [ 325.; 0.; 640.; 158. ] ];
  filled "four, the last in the first column" ~width:640. 4
    [
      [ 0.; 0.; 207.; 103. ];
      [ 217.; 0.; 423.; 103. ];
      [ 433.; 0.; 640.; 103. ];
      [ 0.; 113.; 207.; 216. ];
    ]

let nothing () =
  Alcotest.check places "no corners" [] (ends (Drawing.polygon ~radius:2. []));
  Alcotest.check places "one, twice"
    [ (1., 1.); (1., 1.) ]
    (ends (Drawing.polygon ~radius:2. [ { x = 1.; y = 1. } ]))

let contains () =
  let is expected x y =
    Alcotest.(check bool)
      (Printf.sprintf "%g, %g" x y)
      expected
      (Drawing.contains rect { x; y })
  in
  is true 5. 2.;
  is true 0. 0.;
  is true 10. 4.;
  is false 10.1 4.;
  is false 5. (-0.1)

let stays_inside =
  let side = QCheck.float_range 0.1 100. in
  QCheck.Test.make ~name:"rounded stays inside"
    QCheck.(triple side side (float_range 0. 500.))
    (fun (width, height, radius) ->
      let inside : Drawing.rect =
        {
          left = -0.001;
          top = -0.001;
          right = width +. 0.001;
          bottom = height +. 0.001;
        }
      in
      List.for_all (Drawing.contains inside)
        (points
           (Drawing.rounded ~radius
              { left = 0.; top = 0.; right = width; bottom = height })))

module Color = Guitype.Color

let parts () =
  let packed = Alcotest.(check int) in
  packed "black" 0 Color.(packed black);
  packed "white" 0xffffff Color.(packed white);
  packed "each in its place" 0x3d9c3d
    (Color.packed (Color.rgb ~red:0x3d ~green:0x9c ~blue:0x3d));
  packed "the most" 0xffffff
    (Color.packed (Color.rgb ~red:255 ~green:255 ~blue:255));
  let refused name f =
    match f () with
    | (_ : Color.t) -> Alcotest.failf "%s: a colour" name
    | exception Invalid_argument _ -> ()
  in
  refused "a part under" (fun () -> Color.rgb ~red:(-1) ~green:0 ~blue:0);
  refused "a part over" (fun () -> Color.rgb ~red:0 ~green:256 ~blue:0);
  refused "under" (fun () -> Color.of_hex (-1));
  refused "over" (fun () -> Color.of_hex 0x1000000)

let written_as_read =
  QCheck.Test.make ~name:"written as it was read"
    QCheck.(int_range 0 0xffffff)
    (fun hex -> Color.packed (Color.of_hex hex) = hex)

let font_height () =
  let small = Drawing.font_height ~size:10. ()
  and large = Drawing.font_height ~size:20. () in
  Alcotest.(check bool)
    "taller at a larger size" true
    (Float.compare large.ascent small.ascent > 0
    && Float.compare large.descent small.descent >= 0);
  Alcotest.(check bool)
    "capitals within the ascent" true
    (Float.compare small.capitals 0. > 0
    && Float.compare small.capitals small.ascent <= 0)

let muted () =
  match Drawing.muted ~on:Panel Panel_text with
  | Mixed (Panel_text, Panel, part) ->
      Alcotest.(check bool)
        "nearer the text than what it is on" true
        (Float.compare part 0. > 0 && Float.compare part 0.5 < 0)
  | _ -> Alcotest.fail "not the text mixed with what it is on"

let signs_fit () =
  let is_within low high n =
    Float.compare n (low -. 0.1) >= 0 && Float.compare n (high +. 0.1) <= 0
  in
  let frame : Drawing.rect =
    { left = 10.; top = 10.; right = 42.; bottom = 26. }
  in
  let fits sign =
    match (Guitype.Sign.draw sign Link frame : unit Drawing.t) with
    | Shape (Fill (_, path)) ->
        List.for_all
          (fun (x, y) -> is_within 18. 34. x && is_within 10. 26. y)
          (ends path)
    | Shape _ | Area _ -> false
  in
  Alcotest.(check bool)
    "each in the middle of a wider place" true
    (List.for_all fits
       [
         Arrow_up;
         Bin;
         Bold;
         Bookmark;
         Bookmark_full;
         Bulleted_list;
         Cast;
         Chevron_down;
         Chevron_left;
         Chevron_right;
         Code;
         Copy;
         Cross;
         Dots;
         Download;
         Enter;
         Fast_forward;
         Full_screen;
         Full_screen_leave;
         Globe;
         Italic;
         Link;
         Lock;
         Magnifier;
         Minus;
         Next;
         Numbered_list;
         Page;
         Pause;
         Pencil;
         Picture;
         Play;
         Plus;
         Previous;
         Quote;
         Refresh;
         Repeat;
         Reply;
         Rewind;
         Star;
         Star_full;
         Stop;
         Strikethrough;
         Subtitles;
         Table;
         Task_list;
         Tick;
         Volume;
         Volume_low;
         Volume_off;
         Warning;
       ])

let loudspeakers () =
  let is name (expected : Guitype.Sign.t) volume =
    Alcotest.(check bool)
      name true
      (match (expected, Guitype.Sign.loudspeaker volume) with
      | Volume_off, Volume_off | Volume_low, Volume_low | Volume, Volume -> true
      | _ -> false)
  in
  is "silent" Volume_off 0.;
  is "just heard" Volume_low 0.01;
  is "half" Volume 0.5;
  is "loudest" Volume 1.

let a_picture_is_fitted () =
  let picture : Drawing.picture =
    { file = "a.png"; kept = 0.; width = 200.; height = 100. }
  in
  let square : Drawing.rect =
    { left = 10.; top = 10.; right = 60.; bottom = 60. }
  in
  Alcotest.(check bool)
    "whole, in the middle" true
    (Drawing.same_rect
       { left = 10.; top = 22.5; right = 60.; bottom = 47.5 }
       (Drawing.fitted picture square));
  Alcotest.(check bool)
    "not the square itself" false
    (Drawing.same_rect square (Drawing.fitted picture square))

let shapes_keep_what_they_are_given () =
  let from : Drawing.point * Drawing.color = ({ x = 0.; y = 0. }, Panel) in
  let to_ : Drawing.point * Drawing.color = ({ x = 0.; y = 4. }, Panel_text) in
  Alcotest.(check bool)
    "a gradient" true
    (match Drawing.gradient rect from to_ with
    | Shape (Gradient (frame, (a, Panel), (b, Panel_text))) ->
        Drawing.same_rect rect frame && Float.equal a.y 0. && Float.equal b.y 4.
    | _ -> false);
  Alcotest.(check (option (option int)))
    "a row of tabs, the second in front" (Some (Some 1))
    (match Drawing.tab_row ~front:1 rect [ rect; rect ] with
    | Shape (Tab_row { tabs = [ _; _ ]; front; _ }) -> Some front
    | _ -> None)

let () =
  let case name f = Alcotest.test_case name `Quick f in
  Alcotest.run "drawing"
    [
      ( "outlines",
        [
          case "sharp" sharp;
          case "round" round;
          case "of nothing" nothing;
          QCheck_alcotest.to_alcotest stays_inside;
        ] );
      ("areas", [ case "contains" contains ]);
      ("signs", [ case "fit" signs_fit; case "loudspeakers" loudspeakers ]);
      ("grid", [ case "fills" grid_fills ]);
      ("pictures", [ case "fitted" a_picture_is_fitted ]);
      ("shapes", [ case "gradient and tabs" shapes_keep_what_they_are_given ]);
      ("text", [ case "font height" font_height; case "muted" muted ]);
      ( "colours",
        [ case "parts" parts; QCheck_alcotest.to_alcotest written_as_read ] );
    ]
