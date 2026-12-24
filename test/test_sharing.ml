(* What the system's icons are held by: one of each, however many show it. *)

external hold : int -> bool -> bool = "sharing_hold"
external let_go : unit -> unit = "sharing_let_go"
external seen : int -> int = "sharing_seen"
external made : unit -> int = "sharing_made"
external alive : unit -> int = "sharing_alive"

let check = Alcotest.(check int)

let fresh f () =
  let_go ();
  let before = made () in
  f (fun () -> made () - before);
  let_go ()

let made_once =
  fresh (fun made ->
      for i = 1 to 10_000 do
        ignore (hold (i mod 3) true : bool)
      done;
      check "one of each is made" 3 (made ());
      check "and there" 3 (alive ()))

let gone_with_the_last =
  fresh (fun made ->
      ignore (hold 1 true : bool);
      ignore (hold 1 true : bool);
      let_go ();
      check "none is left" 0 (alive ());
      ignore (hold 1 true : bool);
      check "it is made again, as it is now" 2 (made ()))

let none_is_asked_again =
  fresh (fun made ->
      Alcotest.(check bool) "there is none" false (hold 7 false);
      Alcotest.(check bool) "until there is" true (hold 7 true);
      check "made then" 1 (made ()))

let only_those_shown_are_seen =
  fresh (fun _ ->
      ignore (hold 4 true : bool);
      ignore (hold 4 true : bool);
      check "one, however many hold it" 1 (seen 4);
      check "none that nothing holds" 0 (seen 5);
      let_go ();
      check "nor one let go" 0 (seen 4))

let () =
  Alcotest.run "sharing"
    [
      ( "sharing",
        [
          Alcotest.test_case "made once, however many hold it" `Quick made_once;
          Alcotest.test_case "gone with the last that holds it" `Quick
            gone_with_the_last;
          Alcotest.test_case "one that is not there is asked for again" `Quick
            none_is_asked_again;
          Alcotest.test_case "one that changes is found once" `Quick
            only_those_shown_are_seen;
        ] );
    ]
