type kind = Info | Idea | Warning | Stop

let ask handler op =
  let ui = Ui.current () in
  let id = Ui.fresh ui in
  let answered, answer = Eio.Promise.create () in
  Hashtbl.replace ui.handlers id
    (handler (fun a -> ignore (Eio.Promise.try_resolve answer a : bool)));
  Fun.protect ~finally:(fun () ->
      Hashtbl.remove ui.handlers id;
      Ui.push ui (Dialog_dismiss id))
  @@ fun () ->
  Ui.push ui (op id);
  Eio.Promise.await answered

let alert ?(kind = Info) ~text ~buttons () =
  match buttons with
  | [] | _ :: _ :: _ :: _ :: _ ->
      invalid_arg "Guitype.Dialog.alert: one to three buttons"
  | (_, first) :: _ ->
      let kind : Native.alert =
        match kind with
        | Info -> Info
        | Idea -> Idea
        | Warning -> Warning
        | Stop -> Stop
      in
      let index =
        ask
          (fun f -> On_answer f)
          (fun id ->
            Alert_show
              (id, Ui.asking_window (), kind, text, List.map fst buttons))
      in
      Option.fold ~none:first ~some:snd (List.nth_opt buttons index)

let tell ?(kind = Info) text = alert ~kind ~text ~buttons:[ ("OK", ()) ] ()

let open_files ~title ?(button = "Open") () =
  ask
    (fun f -> On_chosen f)
    (fun id -> Panel_show (id, Ui.asking_window (), false, title, button))

let choose_folder ~title () =
  match
    ask
      (fun f -> On_chosen f)
      (fun id -> Panel_show (id, Ui.asking_window (), true, title, "Choose"))
  with
  | folder :: _ -> Some folder
  | [] -> None

let save_file ~title ?(folder = "") ~name () =
  match
    ask
      (fun f -> On_chosen f)
      (fun id -> Save_panel_show (id, Ui.asking_window (), title, folder, name))
  with
  | path :: _ -> Some path
  | [] -> None

let menu ?(marked = fun _ -> false) groups =
  let rec entries = function
    | [] -> []
    | [ group ] -> List.map Option.some group
    | group :: groups -> List.map Option.some group @ (None :: entries groups)
  in
  let entries = entries (List.filter (Fun.negate List.is_empty) groups) in
  if List.is_empty entries then None
  else
    let index =
      ask
        (fun f -> On_answer f)
        (fun id ->
          Menu_ask
            ( id,
              List.map
                (function
                  | Some (text, value) -> (text, marked value)
                  | None -> ("", false))
                entries ))
    in
    if index < 0 then None
    else Option.map snd (Option.join (List.nth_opt entries index))
