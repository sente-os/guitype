module Month = Guitype.Month

let date = Alcotest.(triple int int int)

let first_and_last days =
  match (days, List.rev days) with
  | first :: _, last :: _ -> (first, last)
  | [], _ | _, [] -> Alcotest.fail "a month shows no day"

let shows ~first_weekday ~of_ expected () =
  let days = Month.days ~first_weekday of_ in
  Alcotest.(check int) "six weeks" 42 (List.length days);
  Alcotest.(check (pair date date)) "first and last" expected (first_and_last days)

let turns from months expected () =
  Alcotest.check date "the day" expected (Month.shift from months)

let case name f = Alcotest.test_case name `Quick f

let () =
  Alcotest.run "month"
    [
      ( "days",
        [
          case "weeks from Sunday"
            (shows ~first_weekday:`Sun ~of_:(2026, 9, 17) ((2026, 8, 30), (2026, 10, 10)));
          case "weeks from Monday"
            (shows ~first_weekday:`Mon ~of_:(2026, 9, 17) ((2026, 8, 31), (2026, 10, 11)));
          case "a month starting on the week's first day"
            (shows ~first_weekday:`Sun ~of_:(2026, 2, 1) ((2026, 2, 1), (2026, 3, 14)));
          case "a year's end"
            (shows ~first_weekday:`Mon ~of_:(2026, 12, 31) ((2026, 11, 30), (2027, 1, 10)));
        ] );
      ( "shift",
        [
          case "the same day" (turns (2026, 9, 17) 1 (2026, 10, 17));
          case "into the next year" (turns (2026, 12, 9) 1 (2027, 1, 9));
          case "into the last year" (turns (2026, 1, 9) (-1) (2025, 12, 9));
          case "a shorter month's last" (turns (2026, 1, 31) 1 (2026, 2, 28));
          case "a leap year's" (turns (2028, 3, 31) (-1) (2028, 2, 29));
        ] );
    ]
