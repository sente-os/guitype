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
      ("text", [ case "font height" font_height; case "muted" muted ]);
      ( "colours",
        [ case "parts" parts; QCheck_alcotest.to_alcotest written_as_read ] );
    ]
