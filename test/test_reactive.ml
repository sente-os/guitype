module R = Guitype.Reactive

let recorder () =
  let seen = ref [] in
  ((fun v -> seen := v :: !seen), fun () -> List.rev !seen)

let ints = Alcotest.(list int)
let in_root f = R.create_root (fun dispose -> f dispose)

let effect_runs_again_on_a_change () =
  in_root @@ fun _ ->
  let count, set_count = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get count));
  R.set set_count 1;
  R.set set_count 1;
  R.update set_count succ;
  Alcotest.check ints "runs now, then once a change" [ 0; 1; 2 ] (seen ())

let batch_runs_once () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let b, set_b = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get a + R.get b));
  R.batch (fun () ->
      R.set set_a 1;
      R.set set_b 2);
  Alcotest.check ints "one run for both writes" [ 0; 3 ] (seen ())

let derive_follows_what_it_reads () =
  in_root @@ fun _ ->
  let count, set_count = R.create_signal 1 in
  let calls = ref 0 in
  let double =
    R.Derived
      (fun () ->
        incr calls;
        R.get count * 2)
  in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get double));
  R.set set_count 2;
  Alcotest.check ints "an effect reading it follows the signal" [ 2; 4 ]
    (seen ());
  Alcotest.(check int) "computed at each read, nothing kept" 2 !calls

let const_never_changes () =
  in_root @@ fun _ ->
  let label = R.Const "Name" in
  Alcotest.(check string) "reads its value" "Name" (R.get label)

let no_glitch () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 1 in
  let double = R.create_memo (fun () -> R.get a * 2) in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get double - (2 * R.get a)));
  R.set set_a 2;
  R.set set_a 5;
  Alcotest.check ints "always consistent, once a write" [ 0; 0; 0 ] (seen ())

let memo_stops_an_unchanged_value () =
  in_root @@ fun _ ->
  let n, set_n = R.create_signal 1 in
  let odd = R.create_memo (fun () -> R.get n mod 2 = 1) in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (Bool.to_int (R.get odd)));
  R.set set_n 3;
  R.set set_n 4;
  Alcotest.check ints "runs when the memo changes" [ 1; 0 ] (seen ())

let rerun_disposes_what_it_made () =
  in_root @@ fun _ ->
  let shown, set_shown = R.create_signal true in
  let inner, set_inner = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () ->
      if R.get shown then (
        R.create_effect (fun () -> record (R.get inner));
        R.on_cleanup (fun () -> record (-1))));
  R.set set_inner 1;
  R.set set_shown false;
  R.set set_inner 2;
  Alcotest.check ints "the inner effect ends with its owner's run" [ 0; 1; -1 ]
    (seen ())

let dispose_ends_a_root () =
  let count, set_count = R.create_signal 0 in
  let record, seen = recorder () in
  let dispose =
    R.create_root (fun dispose ->
        R.create_effect (fun () -> record (R.get count));
        R.on_cleanup (fun () -> record (-1));
        dispose)
  in
  R.set set_count 1;
  dispose ();
  R.set set_count 2;
  Alcotest.check ints "nothing runs after dispose" [ 0; 1; -1 ] (seen ())

let untrack_reads_without_subscribing () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let b, set_b = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get a + R.untrack (fun () -> R.get b)));
  R.set set_b 5;
  R.set set_a 1;
  Alcotest.check ints "only a's change runs it" [ 0; 6 ] (seen ())

let failure_leaves_it_working () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () ->
      let v = R.get a in
      if v = 1 then invalid_arg "one";
      record v);
  (match R.set set_a 1 with
  | () -> Alcotest.fail "the effect raised nothing"
  | exception Invalid_argument _ -> ());
  R.set set_a 2;
  Alcotest.check ints "runs again after the failure" [ 0; 2 ] (seen ())

let no_glitch_as_a_memo_deepens () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let one = R.create_memo (fun () -> R.get a) in
  let two = R.create_memo (fun () -> R.get one) in
  let three = R.create_memo (fun () -> R.get two) in
  let m =
    R.create_memo (fun () -> if R.get a = 0 then 0 else R.get three - 1)
  in
  let record, seen = recorder () in
  R.create_effect (fun () -> record ((10 * R.get a) + R.get m));
  R.set set_a 1;
  R.set set_a 2;
  Alcotest.check ints "never stale" [ 0; 10; 21 ] (seen ())

let memo_is_fresh_inside_a_batch () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 1 in
  let double = R.create_memo (fun () -> R.get a * 2) in
  let quadruple = R.create_memo (fun () -> R.get double * 2) in
  Alcotest.(check int)
    "what was just set" 20
    (R.batch (fun () ->
         R.set set_a 5;
         R.get quadruple))

let failure_spares_the_others () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  let records () = R.create_effect (fun () -> record (R.get a)) in
  records ();
  R.create_effect (fun () -> if R.get a = 1 then invalid_arg "one");
  records ();
  Alcotest.check_raises "the write says so" (Invalid_argument "one") (fun () ->
      R.set set_a 1);
  Alcotest.check ints "those before and after ran" [ 0; 0; 1; 1 ] (seen ())

let a_failed_memo_is_computed_again () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let memo =
    R.create_memo (fun () -> if R.get a = 1 then invalid_arg "one" else R.get a)
  in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get memo));
  Alcotest.check_raises "it fails" (Invalid_argument "one") (fun () ->
      R.set set_a 1);
  R.set set_a 2;
  Alcotest.check ints "then holds" [ 0; 2 ] (seen ())

let batch_that_fails_shows_what_it_wrote () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get a));
  Alcotest.check_raises "it fails" (Invalid_argument "after") (fun () ->
      R.batch (fun () ->
          R.set set_a 1;
          invalid_arg "after"));
  Alcotest.check ints "the write is seen" [ 0; 1 ] (seen ())

let endless_effect_is_refused () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  R.create_effect (fun () -> if R.get a > 0 then R.update set_a succ);
  match R.set set_a 1 with
  | () -> Alcotest.fail "it ended"
  | exception Invalid_argument _ -> ()

let effect_settles_what_it_sets () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 5 in
  R.create_effect (fun () -> if R.get a > 0 then R.update set_a pred);
  Alcotest.(check int) "ran until it held" 0 (R.get a)

let batch_ends_where_it_waits () =
  Eio_main.run @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get a));
  Eio.Fiber.both
    (fun () ->
      R.batch (fun () ->
          R.set set_a 1;
          Eio.Fiber.yield ();
          R.set set_a 3))
    (fun () -> R.set set_a 2);
  Alcotest.check ints "another's writes are seen" [ 0; 1; 2; 3 ] (seen ())

let short = Mtime.Span.(5 * ms)

let waits =
  [
    ("a yield", fun ~sw:_ _clock -> Eio.Fiber.yield);
    ("a sleep", fun ~sw:_ clock () -> Eio.Time.Mono.sleep_span clock short);
    ( "a system thread",
      fun ~sw:_ _clock () ->
        Eio_unix.run_in_systhread (fun () -> Thread.delay 0.005) );
    ( "a promise",
      fun ~sw clock ->
        let promise, resolver = Eio.Promise.create () in
        Eio.Fiber.fork ~sw (fun () ->
            Eio.Time.Mono.sleep_span clock short;
            Eio.Promise.resolve resolver ());
        fun () -> Eio.Promise.await promise );
    ( "a pipe",
      fun ~sw clock ->
        let source, sink = Eio_unix.pipe sw in
        Eio.Fiber.fork ~sw (fun () ->
            Eio.Time.Mono.sleep_span clock short;
            Eio.Flow.copy_string "x" sink);
        fun () ->
          let read = Eio.Buf_read.of_flow source ~max_size:1 in
          ignore (Eio.Buf_read.any_char read : char) );
  ]

let a_batch_that_waits_holds_nothing (_name, wait) () =
  Eio_main.run @@ fun env ->
  Eio.Switch.run @@ fun sw ->
  let wait = wait ~sw (Eio.Stdenv.mono_clock env) in
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get a));
  let waiting = ref true in
  Eio.Fiber.both
    (fun () ->
      R.batch (fun () ->
          R.set set_a 1;
          wait ();
          waiting := false))
    (fun () ->
      Alcotest.(check bool) "it waits" true !waiting;
      R.set set_a 2;
      Alcotest.check ints "another's write runs what reads it" [ 0; 1; 2 ]
        (seen ()))

let a_batch_is_whole_until_it_waits () =
  Eio_main.run @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get a));
  Eio.Switch.run @@ fun sw ->
  R.batch (fun () ->
      R.set set_a 1;
      Eio.Fiber.fork ~sw ignore;
      Eio.Fiber.check ();
      R.set set_a 2);
  Alcotest.check ints "a fork is no wait" [ 0; 2 ] (seen ())

let a_wait_that_fails_fails_the_batch () =
  Eio_main.run @@ fun env ->
  let clock = Eio.Stdenv.mono_clock env in
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  R.create_effect (fun () -> record (R.get a));
  Eio.Fiber.first
    (fun () ->
      R.batch (fun () ->
          R.set set_a 1;
          Eio.Time.Mono.sleep_span clock Mtime.Span.(10 * s)))
    (fun () -> Eio.Time.Mono.sleep_span clock short);
  R.set set_a 2;
  Alcotest.check ints "nothing is held after it" [ 0; 1; 2 ] (seen ())

let computations_do_not_wait (_name, wait) () =
  Eio_main.run @@ fun env ->
  Eio.Switch.run @@ fun sw ->
  let wait = wait ~sw (Eio.Stdenv.mono_clock env) in
  List.iter
    (fun (what, compute) ->
      match compute () with
      | () -> Alcotest.failf "%s waited" what
      | exception Invalid_argument _ -> ())
    [
      ("an effect", fun () -> R.create_effect wait);
      ("a memo", fun () -> ignore (R.create_memo wait : unit R.accessor));
      ("what is untracked", fun () -> R.untrack wait);
    ]

let a_root_may_wait (_name, wait) () =
  Eio_main.run @@ fun env ->
  Eio.Switch.run @@ fun sw ->
  let wait = wait ~sw (Eio.Stdenv.mono_clock env) in
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  let other_cleaned = ref false in
  let dispose = ref ignore in
  Eio.Fiber.both
    (fun () ->
      R.create_root (fun dispose' ->
          dispose := dispose';
          wait ();
          R.create_effect (fun () -> record (R.get a))))
    (fun () -> R.on_cleanup (fun () -> other_cleaned := true));
  R.set set_a 1;
  !dispose ();
  R.set set_a 2;
  Alcotest.check ints "what it makes after the wait is its own" [ 0; 1 ]
    (seen ());
  Alcotest.(check bool)
    "what another makes meanwhile is not" false !other_cleaned

let a_root_in_a_computation_does_not_wait (_name, wait) () =
  Eio_main.run @@ fun env ->
  Eio.Switch.run @@ fun sw ->
  let wait = wait ~sw (Eio.Stdenv.mono_clock env) in
  match R.create_effect (fun () -> R.create_root (fun _ -> wait ())) with
  | () -> Alcotest.fail "it waited"
  | exception Invalid_argument _ -> ()

let what_is_detached_outlives_its_root () =
  let a, set_a = R.create_signal 0 in
  let record, seen = recorder () in
  let kept, dispose =
    R.create_root (fun dispose ->
        let doubled =
          R.detach (fun () -> R.create_memo (fun () -> 2 * R.get a))
        in
        R.create_effect (fun () -> record (R.get doubled));
        (doubled, dispose))
  in
  dispose ();
  R.set set_a 1;
  Alcotest.check ints "the root's own effect is gone" [ 0 ] (seen ());
  Alcotest.(check int) "the memo still follows" 2 (R.get kept)

let what_is_detached_is_not_read_for_its_maker () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let runs = ref 0 in
  R.create_effect (fun () ->
      incr runs;
      ignore (R.detach (fun () -> R.get a) : int));
  R.set set_a 1;
  Alcotest.(check int) "it does not run again" 1 !runs

let never_stale =
  let signals = 3 in
  let source_below n = QCheck.Gen.int_bound (n - 1) in
  let gen =
    let open QCheck.Gen in
    let* memos = int_range 1 8 in
    let* graph =
      flatten_list
        (List.init memos (fun i ->
             triple
               (int_bound (signals - 1))
               (source_below (signals + i))
               (source_below (signals + i))))
    in
    let* writes =
      list_size (int_range 1 15)
        (pair bool (pair (int_bound (signals - 1)) (int_bound 3)))
    in
    return (graph, writes)
  in
  QCheck.Test.make ~name:"what an effect sees is never stale" ~count:500
    (QCheck.make gen) (fun (graph, writes) ->
      R.create_root @@ fun dispose ->
      let values = Array.make signals 0 in
      let made = Array.init signals (fun _ -> R.create_signal 0) in
      let memos =
        List.fold_left
          (fun nodes (choice, left, right) ->
            let memo =
              R.create_memo (fun () ->
                  if R.get nodes.(choice) mod 2 = 0 then R.get nodes.(left)
                  else R.get nodes.(left) + R.get nodes.(right))
            in
            Array.append nodes [| memo |])
          (Array.map fst made) graph
      in
      let afresh () =
        Array.to_list
          (List.fold_left
             (fun found (choice, left, right) ->
               let v =
                 if found.(choice) mod 2 = 0 then found.(left)
                 else found.(left) + found.(right)
               in
               Array.append found [| v |])
             values graph)
      in
      let ok = ref true in
      let last = ref [] in
      R.create_effect (fun () ->
          last := Array.to_list (Array.map R.get memos);
          ok := !ok && List.equal Int.equal (afresh ()) !last);
      List.iter
        (fun (batched, (i, v)) ->
          let write () =
            values.(i) <- v;
            R.set (snd made.(i)) v
          in
          if batched then
            R.batch (fun () ->
                write ();
                ok :=
                  !ok
                  && List.equal Int.equal (afresh ())
                       (Array.to_list (Array.map R.get memos)))
          else write ();
          ok := !ok && List.equal Int.equal (afresh ()) !last)
        writes;
      dispose ();
      !ok)

let many_readers () =
  in_root @@ fun _ ->
  let a, set_a = R.create_signal 0 in
  let runs = ref 0 in
  for _ = 1 to 100_000 do
    R.create_effect (fun () ->
        ignore (R.get a : int);
        incr runs)
  done;
  R.set set_a 1;
  Alcotest.(check int) "each ran again" 200_000 !runs

let () =
  Alcotest.run "reactive"
    [
      ( "signals",
        [
          Alcotest.test_case "an effect runs again on a change" `Quick
            effect_runs_again_on_a_change;
          Alcotest.test_case "batch runs an effect once" `Quick batch_runs_once;
          Alcotest.test_case "no effect sees a stale memo" `Quick no_glitch;
          Alcotest.test_case "a derived accessor follows what it reads" `Quick
            derive_follows_what_it_reads;
          Alcotest.test_case "a const accessor reads its value" `Quick
            const_never_changes;
          Alcotest.test_case "a memo stops an unchanged value" `Quick
            memo_stops_an_unchanged_value;
          Alcotest.test_case "untrack does not subscribe" `Quick
            untrack_reads_without_subscribing;
          Alcotest.test_case "a failing effect leaves it working" `Quick
            failure_leaves_it_working;
          Alcotest.test_case "nor as a memo reads deeper" `Quick
            no_glitch_as_a_memo_deepens;
          Alcotest.test_case "a memo is fresh inside a batch" `Quick
            memo_is_fresh_inside_a_batch;
          Alcotest.test_case "a failing effect spares the others" `Quick
            failure_spares_the_others;
          Alcotest.test_case "a failed memo is computed again" `Quick
            a_failed_memo_is_computed_again;
          Alcotest.test_case "a batch that fails shows its writes" `Quick
            batch_that_fails_shows_what_it_wrote;
          Alcotest.test_case "an effect settles what it sets" `Quick
            effect_settles_what_it_sets;
          Alcotest.test_case "an endless effect is refused" `Quick
            endless_effect_is_refused;
          Alcotest.test_case "a signal has many readers" `Quick many_readers;
          QCheck_alcotest.to_alcotest never_stale;
        ] );
      ( "waiting",
        [
          Alcotest.test_case "a batch ends where it waits" `Quick
            batch_ends_where_it_waits;
          Alcotest.test_case "a batch is whole until it waits" `Quick
            a_batch_is_whole_until_it_waits;
          Alcotest.test_case "a wait that fails fails the batch" `Quick
            a_wait_that_fails_fails_the_batch;
        ]
        @ List.concat_map
            (fun wait ->
              [
                Alcotest.test_case
                  ("a batch holds nothing over " ^ fst wait)
                  `Quick
                  (a_batch_that_waits_holds_nothing wait);
                Alcotest.test_case
                  ("a computation refuses " ^ fst wait)
                  `Quick
                  (computations_do_not_wait wait);
                Alcotest.test_case
                  ("a root may wait: " ^ fst wait)
                  `Quick (a_root_may_wait wait);
                Alcotest.test_case
                  ("a root in a computation refuses " ^ fst wait)
                  `Quick
                  (a_root_in_a_computation_does_not_wait wait);
              ])
            waits );
      ( "owners",
        [
          Alcotest.test_case "a run disposes what the last made" `Quick
            rerun_disposes_what_it_made;
          Alcotest.test_case "dispose ends a root" `Quick dispose_ends_a_root;
          Alcotest.test_case "what is detached outlives its root" `Quick
            what_is_detached_outlives_its_root;
          Alcotest.test_case "what is detached is not read for its maker" `Quick
            what_is_detached_is_not_read_for_its_maker;
        ] );
    ]
