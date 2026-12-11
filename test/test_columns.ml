external fit : float -> float -> float -> (float * float) array = "columns_fit"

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
         && Array.for_all (fun (_, width) -> snd found.(0) -. width <= 1.) found))

let () =
  Alcotest.run "columns"
    [
      ( "fit",
        [
          Alcotest.test_case "even" `Quick even;
          Alcotest.test_case "odd" `Quick odd;
          Alcotest.test_case "narrow" `Quick narrow;
          reaches_the_edge;
        ] );
    ]
