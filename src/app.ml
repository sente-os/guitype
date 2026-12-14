type about = Native.about = {
  name : string;
  version : string;
  description : string;
  maker : string;
  since : int;
}

type error = [ `Toolkit of [ `Unavailable | `Unsupported ] ]

let error_to_string = function
  | `Toolkit `Unavailable ->
      "the native toolkit could not start: no display server for this program"
  | `Toolkit `Unsupported -> "guitype programs run only on " ^ Wording.systems

let wake_buffer_size = 64

let fork f =
  let ui = Ui.current () in
  let disposed, dispose = Eio.Promise.create () in
  Reactive.on_cleanup (fun () ->
      ignore (Eio.Promise.try_resolve dispose () : bool));
  Reactive.detach @@ fun () ->
  Eio.Fiber.fork_daemon ~sw:ui.sw (fun () ->
      Eio.Fiber.first f (fun () -> Eio.Promise.await disposed);
      `Stop_daemon)

let rec read_events ~wake ui buffer =
  Eio_unix.await_readable wake;
  ignore (Unix.read wake buffer 0 wake_buffer_size : int);
  List.iter (Ui.dispatch ui) (Toolkit.poll ());
  read_events ~wake ui buffer

let rec apply_changes (ui : Ui.t) =
  if Ui.is_idle ui then Eio.Condition.await_no_mutex ui.changed;
  Ui.flush ui;
  apply_changes ui

let hear id handler = Ui.handle (Ui.current ()) id handler
let on_open f = hear Native.opened (On_chosen f)
let on_reopen f = hear Native.reopened (On_click f)
let on_settings f = hear Native.settings_asked (On_click f)
let on_quit f = hear Native.quit_asked (On_click f)

let on_tray f =
  hear Native.tray_clicked
    (On_placed
       (fun (left, top, right, bottom) ->
         f ({ left; top; right; bottom } : Drawing.rect)))

let quit () = (Ui.current ()).quit ()

let serve ~wake app =
  Eio.Switch.run @@ fun sw ->
  Ui.within ~sw ~apply:Toolkit.apply ~settings:System.settings @@ fun ui ->
  let quitting, quit = Eio.Promise.create () in
  ui.quit <- (fun () -> ignore (Eio.Promise.try_resolve quit () : bool));
  let dispose =
    Reactive.create_root (fun dispose ->
        app ();
        dispose)
  in
  Eio.Fiber.fork_daemon ~sw (fun () ->
      read_events ~wake ui (Bytes.create wake_buffer_size));
  Eio.Fiber.fork_daemon ~sw (fun () -> apply_changes ui);
  Eio.Promise.await quitting;
  dispose ();
  Ui.flush ui

let run ~id ~about app =
  let wake, signal = Unix.pipe ~cloexec:true () in
  Fun.protect
    ~finally:(fun () ->
      Unix.close wake;
      Unix.close signal)
    (fun () ->
      match Toolkit.start signal id about with
      | Unavailable -> Error (`Toolkit `Unavailable)
      | Unsupported -> Error (`Toolkit `Unsupported)
      | Already_running -> Ok ()
      | Started ->
          Fun.protect ~finally:Toolkit.stop (fun () ->
              serve ~wake app;
              Ok ()))

let main ~id ~about app =
  match run ~id ~about app with
  | Ok () -> ()
  | Error e ->
      Logs.err ~src:Source.src (fun m -> m "%s" (error_to_string e));
      (prerr_endline
      [@litany.allow
        "restricted-dependency: main is a whole program's, as its .mli says"])
        (error_to_string e);
      (exit
      [@litany.allow
        "suspicious-exit-in-library: main is a whole program's, as its .mli \
         says"]) 1
