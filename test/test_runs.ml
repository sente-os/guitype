external differing : (int * int) array -> (int * int) array -> int -> int array
  = "runs_differing"

let check name expected found = Alcotest.(check (array int)) name expected found
let body = 0
let muted = 1
let bold = 2

let typed_on () =
  check "the last run is set again, to the end" [| 0 |]
    (differing [| (0, body); (1, muted) |] [| (0, body) |] 2);
  check "and so is the last of several" [| 1 |]
    (differing
       [| (0, muted); (4, bold); (5, body) |]
       [| (0, muted); (4, bold) |]
       9)

let alike () =
  check "nothing is set again" [||]
    (differing [| (0, muted); (4, bold) |] [| (0, muted); (4, bold) |] 9);
  check "nor runs of one style kept as one" [||]
    (differing [| (0, body) |] [| (0, body); (3, body) |] 9)

let unstyled () =
  check "every run is set" [| 0; 1 |]
    (differing [||] [| (0, muted); (4, bold) |] 9)

let look size runs =
  let styles = Array.make size (-1) in
  Array.iteri
    (fun i (from, style) ->
      let upto = if i + 1 < Array.length runs then fst runs.(i + 1) else size in
      Array.fill styles from (upto - from) style)
    runs;
  styles

let runs_of styles =
  List.mapi (fun i style -> (i, style)) styles
  |> List.filter (fun (i, _) -> i mod 2 = 0)
  |> Array.of_list

let comes_to_look =
  let styles = QCheck2.Gen.(list_size (return 12) (int_range 0 2)) in
  QCheck_alcotest.to_alcotest
    (QCheck2.Test.make ~name:"setting those alone gives the look wanted"
       ~count:1000
       ~print:QCheck2.Print.(pair (list int) (list int))
       (QCheck2.Gen.pair styles styles)
       (fun (had, wanted) ->
         let had = Array.of_list (List.mapi (fun i s -> (i, s)) had)
         and wanted = runs_of wanted in
         let shown = look 12 had and goal = look 12 wanted in
         Array.iter
           (fun i ->
             let from = fst wanted.(i) in
             let upto =
               if i + 1 < Array.length wanted then fst wanted.(i + 1) else 12
             in
             Array.fill shown from (upto - from) (snd wanted.(i)))
           (differing had wanted 12);
         Array.for_all2 Int.equal shown goal))

let () =
  Alcotest.run "runs"
    [
      ( "the runs of a text to style again",
        [
          Alcotest.test_case "typed on in another style" `Quick typed_on;
          Alcotest.test_case "that look as they should" `Quick alike;
          Alcotest.test_case "with none before" `Quick unstyled;
          comes_to_look;
        ] );
    ]
