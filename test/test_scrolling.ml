(* A page that scrolls to where its cards are, never to where they are not yet:
   made here of a bar, a top and the places whose cards are ready. *)

external open_ : unit -> unit = "page_open"
external drag : int -> unit = "page_drag"
external make : int -> unit = "page_make"
external shift : int -> unit = "page_shift"
external top : unit -> int = "page_top"
external bar : unit -> int = "page_bar"
external waits : unit -> bool = "page_waits"
external shown : unit -> int list = "page_shown"

external show : int option array -> bool -> bool array -> int * int -> bool
  = "places_show"

external together : int * int -> int * int -> (int * int) list
  = "ranges_together"

let int = Alcotest.(check int)
let yes = Alcotest.(check bool)
let places = Alcotest.(check (list int))

let page f () =
  open_ ();
  f ()

let ready_at_once =
  page (fun () ->
      make 40;
      drag 40;
      places "it moves, once" [ 40 ] (shown ());
      yes "and waits for nothing" false (waits ()))

let held_until_ready =
  page (fun () ->
      drag 500;
      int "the page stays" 0 (top ());
      int "the bar is where it was dragged" 500 (bar ());
      make 40;
      int "cards elsewhere move nothing" 0 (top ());
      make 500;
      int "its own do" 500 (top ()))

let dragged_on =
  page (fun () ->
      drag 300;
      drag 600;
      make 300;
      places "the first place is shown" [ 300 ] (shown ());
      int "the bar stays at the last" 600 (bar ());
      make 600;
      places "then the last" [ 300; 600 ] (shown ()))

let dragged_back =
  page (fun () ->
      make 0;
      drag 300;
      drag 0;
      make 300;
      int "it ends where the bar is" 0 (top ());
      int "which has not moved" 0 (bar ());
      yes "and waits for nothing" false (waits ()))

let past_the_end =
  page (fun () ->
      make 1000;
      drag 5000;
      int "it stops at the end" 1000 (top ());
      yes "and waits for nothing" false (waits ()))

let rows_measured_meanwhile =
  page (fun () ->
      drag 500;
      shift (-20);
      make 500;
      int "the old place is no longer it" 0 (top ());
      make 480;
      yes "the same card is shown" true (List.mem 480 (shown ())))

let cards_in_place () =
  let given = [| Some 4; None; Some 3; Some 5 |] in
  let all = Array.make 4 true in
  yes "those given and laid out are" true (show given true all (3, 6));
  yes "not before they are laid out" false (show given false all (3, 6));
  yes "not where there is none" false (show given true all (3, 7));
  yes "not one that is not drawn" false
    (show given true [| true; true; false; true |] (3, 6));
  yes "one not in view is not waited for" true
    (show given true [| true; true; false; true |] (4, 6));
  yes "nothing in view needs none" true (show [||] false [||] (0, 0))

let two_parts () =
  let ranges = Alcotest.(check (list (pair int int))) in
  ranges "apart" [ (0, 3); (9, 12) ] (together (9, 12) (0, 3));
  ranges "that touch" [ (0, 6) ] (together (0, 3) (3, 6));
  ranges "one in the other" [ (0, 9) ] (together (0, 9) (3, 6));
  ranges "one empty" [ (3, 6) ] (together (0, 0) (3, 6));
  ranges "both" [] (together (0, 0) (5, 5))

let () =
  Alcotest.run "scrolling"
    [
      ( "page",
        [
          Alcotest.test_case "moves at once where it is ready" `Quick
            ready_at_once;
          Alcotest.test_case "stays until it is" `Quick held_until_ready;
          Alcotest.test_case "follows a drag that goes on" `Quick dragged_on;
          Alcotest.test_case "comes back with the bar" `Quick dragged_back;
          Alcotest.test_case "stops at the end" `Quick past_the_end;
          Alcotest.test_case "moves with rows measured above" `Quick
            rows_measured_meanwhile;
        ] );
      ( "cards",
        [
          Alcotest.test_case "are there once in place and drawn" `Quick
            cards_in_place;
          Alcotest.test_case "are asked for in one part or two" `Quick two_parts;
        ] );
    ]
