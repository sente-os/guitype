module D = Guitype.Drawing

external fingerprint : D.shape -> int64 = "fingerprint_of"

let fill path = D.Fill (Panel, path)

let coast ?(last = 0.) points =
  fill
    (List.init points (fun i : D.step ->
         let y = if i = points - 1 then last else 0. in
         Line_to { x = Float.of_int i; y }))

let is_same = Alcotest.(check bool)
let in_thread f = Thread.join (Thread.create f ())

let long () =
  let points = 1_000_000 in
  let one = ref 0L and alike = ref 0L and other = ref 0L in
  in_thread (fun () ->
      one := fingerprint (coast points);
      alike := fingerprint (coast points);
      other := fingerprint (coast ~last:1. points));
  is_same "two alike have one fingerprint" true (Int64.equal !one !alike);
  is_same "the last point counts" false (Int64.equal !one !other)

let short () =
  let differ what a b =
    is_same what false (Int64.equal (fingerprint a) (fingerprint b))
  in
  differ "a color counts" (fill [ Close ]) (D.Fill (Document, [ Close ]));
  differ "a step counts" (fill []) (fill [ Close ]);
  differ "the order of the points counts"
    (fill [ Move_to { x = 1.; y = 2. }; Line_to { x = 3.; y = 4. } ])
    (fill [ Move_to { x = 3.; y = 4. }; Line_to { x = 1.; y = 2. } ])

let () =
  Alcotest.run "fingerprint"
    [
      ( "fingerprint",
        [
          Alcotest.test_case "tells shapes apart" `Quick short;
          Alcotest.test_case "takes a shape of any length" `Quick long;
        ] );
    ]
