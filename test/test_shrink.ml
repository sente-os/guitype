external average : string -> int * int -> int * int -> bool -> string
  = "shrink_average"

let pixel (b, g, r, a) =
  String.of_seq (Seq.map Char.chr (List.to_seq [ b; g; r; a ]))

let picture pixels = String.concat "" (List.map pixel pixels)

let check name expected found =
  Alcotest.(check string) name (picture expected) found

let black = (0, 0, 0, 255)
let white = (255, 255, 255, 255)
let grey = (128, 128, 128, 255)

let every_pixel () =
  let stripes =
    picture
      (List.init (16 * 16) (fun i -> if i mod 2 = 0 then black else white))
  in
  check "stripes a pixel wide turn grey" [ grey; grey; grey; grey ]
    (average stripes (16, 16) (2, 2) true)

let uneven () =
  check "a pixel shared by two counts for its part in each"
    [ (80, 80, 80, 255); (40, 40, 40, 255) ]
    (average
       (picture [ (60, 60, 60, 255); (120, 120, 120, 255); (0, 0, 0, 255) ])
       (3, 1) (2, 1) true)

let clear () =
  check "a clear pixel lends its transparency, not its colour"
    [ (0, 0, 200, 128) ]
    (average
       (picture [ (0, 0, 200, 255); (255, 255, 255, 0) ])
       (2, 1) (1, 1) true)

let opaque () =
  check "a picture without transparency stays whole"
    [ (0, 0, 200, 255) ]
    (average (picture [ (0, 0, 200, 0); (0, 0, 200, 0) ]) (2, 1) (1, 1) false)

let () =
  Alcotest.run "shrink"
    [
      ( "a picture made smaller",
        [
          Alcotest.test_case "of every pixel" `Quick every_pixel;
          Alcotest.test_case "by an uneven part" `Quick uneven;
          Alcotest.test_case "clear at its edge" `Quick clear;
          Alcotest.test_case "with no transparency" `Quick opaque;
        ] );
    ]
