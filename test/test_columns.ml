external fit : float -> float -> float -> (float * float) array = "columns_fit"
external widest : int -> float -> float -> float = "columns_widest"
external narrowest : int -> float -> float -> float = "columns_narrowest"

let frames = Alcotest.(array (pair (float 0.) (float 0.)))
let check name expected found = Alcotest.check frames name expected found

let even () =
  check "two, evenly" [| (0., 262.); (273., 262.) |] (fit 535. 200. 11.)

let odd () =
  check "the point left over is the first's"
    [| (0., 263.); (274., 262.) |]
    (fit 536. 200. 11.)

let narrow () = check "one, however narrow" [| (0., 50.) |] (fit 50. 200. 11.)

let reaches_the_edge =
  QCheck_alcotest.to_alcotest
    (QCheck2.Test.make ~name:"whole points, equal gaps, ending at the edge"
       ~count:1000
       ~print:QCheck2.Print.(triple int int int)
       QCheck2.Gen.(
         triple (int_range 0 4000) (int_range 20 400) (int_range 0 40))
       (fun (room, least, spacing) ->
         let found =
           fit (float_of_int room) (float_of_int least) (float_of_int spacing)
         in
         let last = Array.length found - 1 in
         let ends (left, width) = left +. width in
         Array.for_all
           (fun (left, width) ->
             Float.is_integer left && Float.is_integer width)
           found
         && Float.equal (ends found.(last)) (float_of_int room)
         && Array.for_all
              (fun i ->
                Float.equal
                  (fst found.(i + 1) -. ends found.(i))
                  (float_of_int spacing))
              (Array.init last Fun.id)
         && Array.for_all
              (fun (_, width) -> Float.compare (snd found.(0) -. width) 1. <= 0)
              found))

let single x = Int32.float_of_bits (Int32.bits_of_float x)

let widths =
  QCheck2.Gen.(
    oneof
      [
        map single (float_range 20. 400.);
        map2
          (fun whole hairs ->
            Int32.float_of_bits
              (Int32.add
                 (Int32.bits_of_float (float_of_int whole))
                 (Int32.of_int hairs)))
          (int_range 20 400) (int_range (-3) 3);
      ])

let spacings = QCheck2.Gen.(map single (float_range 0. 40.))

let as_many_as_fit =
  QCheck_alcotest.to_alcotest
    (QCheck2.Test.make ~name:"as many columns as fit, and no more" ~count:5000
       ~print:QCheck2.Print.(triple int float float)
       QCheck2.Gen.(triple (int_range 0 4000) widths spacings)
       (fun (room, least, spacing) ->
         let count = Array.length (fit (float_of_int room) least spacing) in
         let needed n =
           (float_of_int n *. least)
           +. (float_of_int (n - 1) *. Float.round spacing)
         in
         (count = 1 || Float.compare (needed count) (float_of_int room) <= 0)
         && Float.compare (needed (count + 1)) (float_of_int room) > 0))

let widest_by_a_hair () =
  let least = single 242.444471182 in
  Alcotest.(check (float 0.)) "to the point" 2294. (widest 8 least 14.);
  Alcotest.(check int)
    "eight at the widest" 8
    (Array.length (fit 2294. least 14.));
  Alcotest.(check int)
    "nine a point wider" 9
    (Array.length (fit 2295. least 14.))

let widest_three () =
  Alcotest.(check (float 0.)) "a point short of four" 838. (widest 3 200. 13.)

let widest_then_one_more =
  QCheck_alcotest.to_alcotest
    (QCheck2.Test.make ~name:"so many columns, and a point wider, one more"
       ~count:5000
       ~print:QCheck2.Print.(triple int float float)
       QCheck2.Gen.(triple (int_range 1 8) widths spacings)
       (fun (count, least, spacing) ->
         let room = widest count least spacing in
         Array.length (fit room least spacing) = count
         && Array.length (fit (room +. 1.) least spacing) = count + 1))

let narrowest_of_three () =
  Alcotest.(check (float 0.))
    "one column, as wide as each of three at their widest" 270.
    (narrowest 3 200. 13.)

let narrowest_as_at_widest =
  QCheck_alcotest.to_alcotest
    (QCheck2.Test.make ~name:"as narrow as the narrowest column at the widest"
       ~count:5000
       ~print:QCheck2.Print.(triple int float float)
       QCheck2.Gen.(triple (int_range 1 8) widths spacings)
       (fun (count, least, spacing) ->
         let at_widest = fit (widest count least spacing) least spacing in
         Float.equal
           (narrowest count least spacing)
           (Array.fold_left
              (fun w (_, width) -> Float.min w width)
              infinity at_widest)))

let () =
  Alcotest.run "columns"
    [
      ( "fit",
        [
          Alcotest.test_case "even" `Quick even;
          Alcotest.test_case "odd" `Quick odd;
          Alcotest.test_case "narrow" `Quick narrow;
          reaches_the_edge;
          as_many_as_fit;
        ] );
      ( "widest",
        [
          Alcotest.test_case "three" `Quick widest_three;
          Alcotest.test_case "by a hair" `Quick widest_by_a_hair;
          widest_then_one_more;
        ] );
      ( "narrowest",
        [
          Alcotest.test_case "of three" `Quick narrowest_of_three;
          narrowest_as_at_widest;
        ] );
    ]
