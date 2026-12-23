module Web = Guitype_web

let about =
  {
    Guitype.App.name = "Test of the web";
    version = "1.2";
    description = "";
    maker = "";
    since = 2026;
  }

let rec head request =
  match Eio.Buf_read.line request with "" -> [] | line -> line :: head request

let with_web f =
  Eio_main.run @@ fun env ->
  Eio.Switch.run @@ fun sw ->
  let net = Eio.Stdenv.net env and mono_clock = Eio.Stdenv.mono_clock env in
  f ~sw ~net ~mono_clock (Web.create ~sw ~net ~mono_clock ~about)

let serve ~sw ~net answer =
  let socket =
    Eio.Net.listen ~sw ~backlog:4 net (`Tcp (Eio.Net.Ipaddr.V4.loopback, 0))
  in
  Eio.Fiber.fork_daemon ~sw (fun () ->
      while true do
        Eio.Net.accept_fork ~sw socket ~on_error:ignore (fun client _address ->
            answer client (head (Eio.Buf_read.of_flow ~max_size:4096 client)))
      done;
      `Stop_daemon);
  match Eio.Net.listening_addr socket with
  | `Tcp (_, port) -> Printf.sprintf "http://127.0.0.1:%d/" port
  | `Unix _ -> Alcotest.fail "no port"

let with_folder f =
  let folder = Filename.temp_dir "guitype" "web" in
  Fun.protect
    ~finally:(fun () ->
      Array.iter
        (fun name -> Sys.remove (Filename.concat folder name))
        (Sys.readdir folder);
      Sys.rmdir folder)
    (fun () -> f folder (Filename.concat folder "file"))

let files folder = List.sort String.compare (Array.to_list (Sys.readdir folder))
let names = Alcotest.(list string)
let say text client _head = Eio.Flow.copy_string text client

let whole () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun folder path ->
  let heads = ref [] in
  let url =
    serve ~sw ~net (fun client head ->
        heads := head;
        say "HTTP/1.1 200 OK\r\nContent-Length: 7\r\n\r\npicture" client head)
  in
  Alcotest.(check bool)
    "fetched" true
    (match Web.download web ~url path with
    | Ok Web.Fetched -> true
    | Ok Web.Not_found | Error _ -> false);
  Alcotest.(check string)
    "whole" "picture"
    (In_channel.with_open_bin path In_channel.input_all);
  Alcotest.check names "nothing beside it" [ "file" ] (files folder);
  Alcotest.(check bool)
    "says who asks" true
    (List.exists
       (fun line ->
         String.equal "user-agent: test-of-the-web/1.2"
           (String.lowercase_ascii line))
       !heads)

let escaped () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun _folder path ->
  let heads = ref [] in
  let url =
    serve ~sw ~net (fun client head ->
        heads := head;
        say "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n" client head)
  in
  Alcotest.(check bool)
    "fetched" true
    (Result.is_ok (Web.download web ~url:(url ^ "a caf\xc3\xa9%20") path));
  Alcotest.(check (list string))
    "asked for"
    [ "GET /a%20caf%C3%A9%20 HTTP/1.1" ]
    (List.filteri (fun i _ -> i = 0) !heads)

let an_address () =
  let request = Alcotest.(pair string (list (pair string string))) in
  let check what expected url =
    Alcotest.check request what expected (Web.request url)
  in
  check "as it is"
    ("https://a.example/b%20c?d=e&f#g", [ ("Accept", "*/*") ])
    "https://a.example/b%20c?d=e&f#g";
  check "escaped"
    ("https://a.example/b%20%C3%A9", [ ("Accept", "*/*") ])
    "https://a.example/b \xc3\xa9";
  check "a user"
    ( "http://me:p%40ss@a.example:8080/",
      [ ("Accept", "*/*"); ("Authorization", "Basic bWU6cEBzcw==") ] )
    "http://me:p%40ss@a.example:8080/"

let not_whole answer () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun folder path ->
  Out_channel.with_open_bin path (fun file -> output_string file "before");
  let url = serve ~sw ~net (say answer) in
  let fetched =
    match Web.download web ~url path with
    | Ok Web.Fetched -> true
    | Ok Web.Not_found | Error _ -> false
  in
  Alcotest.(check bool) "not fetched" false fetched;
  Alcotest.(check string)
    "what was there" "before"
    (In_channel.with_open_bin path In_channel.input_all);
  Alcotest.check names "nothing beside it" [ "file" ] (files folder)

let not_found () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun _folder path ->
  let url =
    serve ~sw ~net (say "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n")
  in
  Alcotest.(check bool)
    "no such file" true
    (match Web.download web ~url path with
    | Ok Web.Not_found -> true
    | Ok Web.Fetched | Error _ -> false)

let failed ~url path web =
  match Web.download web ~url path with
  | Ok _ -> Alcotest.fail "it ended"
  | Error e -> Web.error_to_string e

let a_secret_is_not_told () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun _folder path ->
  let url =
    serve ~sw ~net
      (say "HTTP/1.1 500 Internal Server Error\r\nContent-Length: 0\r\n\r\n")
  in
  let scheme = "http://" in
  let host =
    String.sub url (String.length scheme)
      (String.length url - String.length scheme)
  in
  Alcotest.(check string)
    "the address without them"
    ("the download failed: the server answered 500, from " ^ url ^ "file")
    (failed ~url:(scheme ^ "me:s3cret@" ^ host ^ "file?token=abc") path web)

let redirected () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun folder path ->
  let asked = ref [] in
  let url =
    serve ~sw ~net (fun client head ->
        asked := List.filteri (fun i _ -> i = 0) head @ !asked;
        say
          (if List.length !asked < 2 then
             "HTTP/1.1 302 Found\r\n\
              Location: /there\r\n\
              Content-Length: 0\r\n\
              \r\n"
           else "HTTP/1.1 200 OK\r\nContent-Length: 1\r\n\r\na")
          client head)
  in
  Alcotest.(check bool)
    "fetched" true
    (Result.is_ok (Web.download web ~url path));
  Alcotest.(check names)
    "asked where it was sent"
    [ "GET /there HTTP/1.1"; "GET / HTTP/1.1" ]
    !asked;
  Alcotest.(check names) "the file alone" [ "file" ] (files folder)

let busy () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun _folder path ->
  let asked = ref 0 in
  let url =
    serve ~sw ~net (fun client head ->
        incr asked;
        say
          (if !asked < 3 then
             "HTTP/1.1 429 Too Many Requests\r\n\
              Retry-After: 0\r\n\
              Content-Length: 0\r\n\
              \r\n"
           else "HTTP/1.1 200 OK\r\nContent-Length: 1\r\n\r\na")
          client head)
  in
  Alcotest.(check bool)
    "fetched" true
    (Result.is_ok (Web.download web ~url path));
  Alcotest.(check int) "asked again" 3 !asked

let too_busy () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun _folder path ->
  let url =
    serve ~sw ~net
      (say
         "HTTP/1.1 503 Service Unavailable\r\n\
          Retry-After: 60\r\n\
          Content-Length: 0\r\n\
          \r\n")
  in
  Alcotest.(check string)
    "not waited for"
    ("the download failed: the server answered 503, from " ^ url)
    (failed ~url path web)

let busy_until_a_date () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun _folder path ->
  let asked = ref 0 in
  let url =
    serve ~sw ~net (fun client head ->
        incr asked;
        say
          "HTTP/1.1 503 Service Unavailable\r\n\
           Retry-After: Wed, 21 Oct 2015 07:28:00 GMT\r\n\
           Content-Length: 0\r\n\
           \r\n"
          client head)
  in
  Alcotest.(check string)
    "told at once"
    ("the download failed: the server answered 503, from " ^ url)
    (failed ~url path web);
  Alcotest.(check int) "asked once" 1 !asked

let unwritable () =
  with_web @@ fun ~sw ~net ~mono_clock:_ web ->
  with_folder @@ fun _folder path ->
  let url =
    serve ~sw ~net (say "HTTP/1.1 200 OK\r\nContent-Length: 1\r\n\r\na")
  in
  let said = failed ~url (Filename.concat path "none") web in
  Alcotest.(check bool)
    ("says where it was from: " ^ said)
    true
    (String.ends_with ~suffix:(", from " ^ url) said)

let slow client _head ~mono_clock =
  Eio.Flow.copy_string "HTTP/1.1 200 OK\r\nContent-Length: 7\r\n\r\npict" client;
  Eio.Time.Mono.sleep_span mono_clock Mtime.Span.(1200 * ms);
  Eio.Flow.copy_string "ure" client

let progress () =
  with_web @@ fun ~sw ~net ~mono_clock web ->
  with_folder @@ fun _folder path ->
  let url = serve ~sw ~net (slow ~mono_clock) in
  let said = ref [] in
  let result =
    Web.download web
      ~on_progress:(fun bytes -> said := bytes :: !said)
      ~url path
  in
  Alcotest.(check bool) "fetched" true (Result.is_ok result);
  Alcotest.(check (list int)) "the bytes so far" [ 4; 4 ] !said

let in_time () =
  with_web @@ fun ~sw ~net ~mono_clock web ->
  with_folder @@ fun folder path ->
  let url = serve ~sw ~net (slow ~mono_clock) in
  Alcotest.(check bool)
    "late" true
    (Result.is_error
       (Web.download web ~timeout:Mtime.Span.(300 * ms) ~url path));
  Alcotest.check names "nothing left" [] (files folder)

let cancelled () =
  with_web @@ fun ~sw ~net ~mono_clock web ->
  with_folder @@ fun folder path ->
  let url = serve ~sw ~net (slow ~mono_clock) in
  let before = Eio.Time.Mono.now mono_clock in
  Eio.Fiber.first
    (fun () -> ignore (failed ~url path web : string))
    (fun () -> Eio.Time.Mono.sleep_span mono_clock Mtime.Span.(200 * ms));
  Alcotest.(check bool)
    "at once" true
    (Mtime.Span.is_shorter
       (Mtime.span before (Eio.Time.Mono.now mono_clock))
       ~than:Mtime.Span.(1 * s));
  Alcotest.check names "nothing left" [] (files folder)

let () =
  Alcotest.run "guitype-web"
    [
      ( "download",
        [
          Alcotest.test_case "whole" `Quick whole;
          Alcotest.test_case "an address escaped" `Quick escaped;
          Alcotest.test_case "an address" `Quick an_address;
          Alcotest.test_case "cut off" `Quick
            (not_whole "HTTP/1.1 200 OK\r\nContent-Length: 7\r\n\r\npict");
          Alcotest.test_case "refused" `Quick
            (not_whole
               "HTTP/1.1 500 Internal Server Error\r\n\
                Content-Length: 4\r\n\
                \r\n\
                oops");
          Alcotest.test_case "not found" `Quick not_found;
          Alcotest.test_case "a secret is not told" `Quick a_secret_is_not_told;
          Alcotest.test_case "redirected" `Quick redirected;
          Alcotest.test_case "busy" `Quick busy;
          Alcotest.test_case "too busy" `Quick too_busy;
          Alcotest.test_case "busy until a date" `Quick busy_until_a_date;
          Alcotest.test_case "unwritable" `Quick unwritable;
          Alcotest.test_case "says how far it is" `Quick progress;
          Alcotest.test_case "gives up in time" `Quick in_time;
          Alcotest.test_case "cancelled" `Quick cancelled;
        ] );
    ]
