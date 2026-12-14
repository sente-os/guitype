type box = int * int * int * int

external touching : box list -> int = "snap_touching"
external hanging : box list -> int = "snap_hanging"
external nearest : box list -> box list -> box -> int * int = "snap_nearest"
external stretched : box -> box list -> box -> int * int = "snap_stretched"

let screen = (0, 0, 999, 999)
let main = (100, 100, 199, 199)

let what_touches_goes_along () =
  let check name expected others =
    Alcotest.(check int) name expected (touching (main :: others))
  in
  check "alone" 1 [];
  check "under it" 2 [ (100, 200, 199, 299) ];
  check "beside it" 2 [ (200, 150, 299, 249) ];
  check "by a corner alone" 1 [ (200, 200, 299, 299) ];
  check "a point off" 1 [ (100, 201, 199, 299) ];
  check "through another" 3 [ (100, 300, 199, 399); (100, 200, 199, 299) ]

let what_is_under_hangs () =
  let check name expected others =
    Alcotest.(check int) name expected (hanging (main :: others))
  in
  check "one under another" 3 [ (100, 300, 199, 399); (150, 200, 249, 299) ];
  check "over it" 1 [ (100, 0, 199, 99) ];
  check "beside it" 1 [ (200, 100, 299, 199) ]

let an_edge_is_met () =
  let check name expected ?(others = [ main ]) held =
    Alcotest.(check (pair int int))
      name expected
      (nearest [ held ] others screen)
  in
  check "under it, in line" (-4, 5) (104, 195, 203, 294);
  check "far off" (0, 0) (400, 400, 499, 499);
  check "past it" (0, 0) (400, 195, 499, 294);
  check "the screen's corner" (-3, -8) ~others:[] (3, 8, 102, 107);
  check "met" (0, 0) (100, 200, 199, 299)

let a_dragged_corner_lines_up () =
  let check name expected ?(others = [ main ]) held =
    Alcotest.(check (pair int int)) name expected (stretched held others screen)
  in
  check "with the foot of one beside it" (0, 7) (200, 100, 499, 192);
  check "with the head of one under it" (0, -4) (300, 10, 499, 103);
  check "with the sides of one over it" (-5, 0) (150, 200, 204, 299);
  check "far off" (0, 0) (200, 100, 499, 299);
  check "with the screen" (3, -2) ~others:[] (200, 100, 996, 1001)

let () =
  Alcotest.run "snap"
    [
      ( "snap",
        [
          Alcotest.test_case "what touches goes along" `Quick
            what_touches_goes_along;
          Alcotest.test_case "what is under hangs" `Quick what_is_under_hangs;
          Alcotest.test_case "an edge is met" `Quick an_edge_is_met;
          Alcotest.test_case "a dragged corner lines up" `Quick
            a_dragged_corner_lines_up;
        ] );
    ]
