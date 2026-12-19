type error = [ `Launch of string ]

let error_to_string (`Launch message) =
  "the program could not start: " ^ message

let installed = System.installed
let activate = System.activate

let open_url url =
  Result.map_error (fun message -> `Launch message) (System.open_url url)

let start ?(arguments = []) path =
  Result.map_error
    (fun message -> `Launch message)
    (System.start path arguments)

type sender = { address : string; id : string option }

let id sender = sender.id

type delivery = [ `Undelivered of string ]

let delivery_to_string (`Undelivered message) =
  "the message did not reach the program: " ^ message

let deliver send =
  Result.map_error
    (fun message -> `Undelivered message)
    (Eio_unix.run_in_systhread send)

let send id ~name fields = deliver (fun () -> System.send id name fields)

let reply sender ~name fields =
  deliver (fun () -> System.reply sender.address name fields)

let on_message ?(from = "") f =
  Ui.listen (Ui.current ()) ~from
    (fun ({ sender; program; name; fields } : Native.received) ->
      f
        {
          address = sender;
          id = (if String.equal program "" then None else Some program);
        }
        ~name fields)
