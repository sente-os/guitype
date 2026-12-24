(* Where a grid's rows are, and which are in view, while only some have been
   seen: the rest are as tall as the tallest of those. *)

external height : float option array -> float -> float = "rows_height"
external top : float option array -> int -> float -> float = "rows_top"

external between : float option array -> float -> float -> float -> int * int
  = "rows_between"

external forgotten : float option array -> int -> float -> float
  = "rows_forgotten"

external learnt_again :
  float option array -> float option array -> int -> float -> float
  = "rows_learnt_again"

let near = Alcotest.(check (float 0.01))
let spacing = 10.

let all_seen =
  QCheck.Test.make ~name:"rows all seen are where they are laid out"
    QCheck.(list_size (Gen.int_range 1 60) (int_range 1 90))
    (fun talls ->
      let rows =
        Array.of_list (List.map (fun t -> Some (Float.of_int t)) talls)
      in
      let bottom =
        List.fold_left
          (fun (i, y) tall ->
            if Float.abs (top rows i spacing -. y) > 0.01 then
              QCheck.Test.fail_reportf "row %d" i;
            (i + 1, y +. Float.of_int tall +. spacing))
          (0, 0.) talls
        |> snd
      in
      Float.abs (height rows spacing -. (bottom -. spacing)) < 0.01)

let in_view =
  QCheck.Test.make ~name:"what is in view is found, and no row twice as far"
    QCheck.(
      triple
        (list_size (Gen.int_range 1 60) (option (int_range 20 90)))
        (int_range 0 5000) (int_range 1 600))
    (fun (talls, from, tall) ->
      let rows = Array.of_list (List.map (Option.map Float.of_int) talls) in
      QCheck.assume (Array.exists Option.is_some rows);
      let above = Float.of_int from in
      let below = above +. Float.of_int tall in
      let first, upto = between rows above below spacing in
      let usual =
        Array.fold_left
          (fun most tall -> Float.max most (Option.value tall ~default:0.))
          0. rows
      in
      Array.for_all Fun.id
        (Array.mapi
           (fun i tall ->
             let row = top rows i spacing in
             let is_seen =
               row <= below && row +. Option.value tall ~default:usual >= above
             in
             (not is_seen) || (i >= first && i < upto))
           rows))

let unseen () =
  let rows = Array.make 740 None in
  rows.(0) <- Some 77.;
  near "as if all were there"
    ((740. *. 77.) +. (739. *. spacing))
    (height rows spacing);
  rows.(300) <- Some 75.;
  near "one shorter is its own"
    ((740. *. 77.) +. (739. *. spacing) -. 2.)
    (height rows spacing);
  Alcotest.(check (pair int int))
    "none past the end" (0, 0)
    (between rows 1e6 2e6 spacing)

let refreshed () =
  near "a list given again is about as tall until it is seen"
    ((50. *. 77.) +. (49. *. spacing))
    (forgotten [| Some 77.; Some 75. |] 50 spacing);
  near "and then as tall as it is"
    ((50. *. 60.) +. (49. *. spacing))
    (learnt_again [| Some 77. |] [| Some 60. |] 50 spacing)

let () =
  Alcotest.run "rows"
    [
      ( "rows",
        Alcotest.test_case "those not seen are as those that are" `Quick unseen
        :: Alcotest.test_case "a list given again keeps its height" `Quick
             refreshed
        :: List.map QCheck_alcotest.to_alcotest [ all_seen; in_view ] );
    ]
