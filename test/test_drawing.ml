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
    ]
