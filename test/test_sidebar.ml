external opens : float -> float -> float = "sidebar_opens"

external dragged : float -> float -> float -> float -> float -> float * bool
  = "sidebar_dragged"

external held : float -> float -> float -> float = "sidebar_held"

let em = 10.
let strip = 30.
let width = Alcotest.(pair (float 0.01) bool)

let drag ?(natural = 1000.) ?(room = 1000.) to_ =
  dragged to_ strip natural room em

let check name expected actual () =
  Alcotest.check width name expected (actual ())

let cases =
  [
    ("follows the pointer", (150., false), fun () -> drag 150.);
    ("stops at its narrowest", (90., false), fun () -> drag 80.);
    ( "folds past halfway from its narrowest to its icons",
      (strip, true),
      fun () -> drag 59. );
    ("unfolds at halfway", (90., false), fun () -> drag 60.);
    ("stops at its widest", (280., false), fun () -> drag 900.);
    ( "as wide as it opens, for short names",
      (160., false),
      fun () -> drag ~natural:120. 250. );
    ( "wider, as long names need",
      (220., false),
      fun () -> drag ~natural:220. 250. );
    ("leaves the page its room", (200., false), fun () -> drag ~room:200. 250.);
    ( "keeps its narrowest where there is no room",
      (90., false),
      fun () -> drag ~room:10. 250. );
  ]

let opening () =
  let check name = Alcotest.(check (float 0.01)) name in
  check "kept wider than it can be, as wide as it can" 160. (held 250. 120. em);
  check "kept, as it was" 150. (held 150. 120. em);
  check "as wide as its names" 120. (opens 120. em);
  check "no narrower than it can be dragged" 90. (opens 20. em);
  check "no wider for a long name" 160. (opens 900. em)

let () =
  Alcotest.run "sidebar"
    [
      ( "dragged",
        List.map
          (fun (name, expected, actual) ->
            Alcotest.test_case name `Quick (check name expected actual))
          cases );
      ("opens", [ Alcotest.test_case "opens" `Quick opening ]);
    ]
