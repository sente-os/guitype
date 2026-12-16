let inside_app () = ignore (Ui.current () : Ui.t)

let hear_paths f =
  let ui = Ui.current () in
  let id = Ui.fresh ui in
  Ui.handle ui id (On_chosen f);
  id
