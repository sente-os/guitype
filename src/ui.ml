type handler =
  | On_click of (unit -> unit)
  | On_change of (string -> unit)
  | On_close of (unit -> unit)
  | On_toggle of (bool -> unit)
  | On_select of (int -> unit)
  | On_answer of (int -> unit)
  | On_chosen of (string list -> unit)
  | On_placed of (float * float * float * float -> unit)
  | On_canvas of (Native.canvas_event -> unit)
  | On_query of (string -> unit) * (Native.canvas_event -> unit)
  | On_pointer of (Native.pointer -> int -> int -> unit)
  | On_edited of (int -> string -> int -> int -> unit)
  | On_live of (Live.event -> unit)
  | On_in_view of ((int * int) list -> unit)

type t = {
  pending : Native.op Queue.t;
  changed : Eio.Condition.t;
  handlers : (Native.id, handler) Hashtbl.t;
  listeners : (string, Native.received -> unit) Hashtbl.t;
  mutable next_id : Native.id;
  showing : (unit -> unit) Queue.t;
  applied : (unit -> unit) list Queue.t;
  apply : Native.op list -> unit;
  settings : System.settings;
  mutable quit : unit -> unit;
  mutable event_window : Native.id;
  mutable making : Native.id list ref option;
  mutable shown_windows : (bool Reactive.accessor * Native.id list ref) list;
  sw : Eio.Switch.t;
}

let key : t option Domain.DLS.key = Domain.DLS.new_key (fun () -> None)

let current () =
  match Domain.DLS.get key with
  | Some t -> t
  | None -> invalid_arg "Guitype: views are made inside Guitype.App.run"

let within ~sw ~apply ~settings f =
  let t =
    {
      pending = Queue.create ();
      changed = Eio.Condition.create ();
      handlers = Hashtbl.create 64;
      listeners = Hashtbl.create 4;
      next_id = 0;
      showing = Queue.create ();
      applied = Queue.create ();
      apply;
      settings;
      quit = ignore;
      event_window = Native.no_window;
      making = None;
      shown_windows = [];
      sw;
    }
  in
  Domain.DLS.set key (Some t);
  Fun.protect ~finally:(fun () -> Domain.DLS.set key None) (fun () -> f t)

let asking : Native.id Eio.Fiber.key = Eio.Fiber.create_key ()

let asking_window () =
  Option.value ~default:Native.no_window (Eio.Fiber.get asking)

let fresh t =
  t.next_id <- t.next_id + 1;
  t.next_id

let push t op =
  Queue.push op t.pending;
  Eio.Condition.broadcast t.changed

let once_shown t f =
  Queue.push f t.showing;
  Eio.Condition.broadcast t.changed

let is_idle t = Queue.is_empty t.pending && Queue.is_empty t.showing

let tracing =
  Option.is_some
    (Sys.getenv_opt "GUI_TRACE"
     [@litany.allow
       "restricted-dependency: a script that drives any program of ours sets \
        it, so no program passes it on"])

let flush t =
  if not (is_idle t) then (
    let ops = List.of_seq (Queue.to_seq t.pending) in
    Queue.clear t.pending;
    if tracing then
      List.iter
        (fun op ->
          Option.iter
            (prerr_endline
            [@litany.allow
              "restricted-dependency: the trace is what GUI_TRACE asks for"])
            (Native.describe op))
        ops;
    Queue.push (List.of_seq (Queue.to_seq t.showing)) t.applied;
    Queue.clear t.showing;
    t.apply ops)

let hold table key value =
  Hashtbl.replace table key value;
  Reactive.on_cleanup (fun () ->
      match Hashtbl.find_opt table key with
      | Some latest when latest == value -> Hashtbl.remove table key
      | Some _ | None -> ())

let handle t id handler = hold t.handlers id handler
let listen t ~from f = hold t.listeners from f

let id_of : Native.event -> Native.id = function
  | Applied -> -1
  | Click id
  | Change (id, _)
  | Close id
  | Toggle (id, _)
  | Select (id, _)
  | Answer (id, _)
  | Chosen (id, _)
  | Placed (id, _, _, _, _)
  | Canvas (id, _)
  | Pointer (id, _, _, _)
  | Edited (id, _, _, _, _)
  | Received (id, _)
  | In_window id
  | Live (id, _)
  | In_view (id, _) ->
      id

let dispatch t (event : Native.event) =
  let window = t.event_window in
  let run f =
    Eio.Fiber.fork_daemon ~sw:t.sw (fun () ->
        Eio.Fiber.with_binding asking window (fun () -> Reactive.batch f);
        `Stop_daemon)
  in
  match (event, Hashtbl.find_opt t.handlers (id_of event)) with
  | Applied, _ ->
      Option.iter (List.iter (fun f -> f ())) (Queue.take_opt t.applied)
  | In_window id, _ -> t.event_window <- id
  | Click _, Some (On_click f) | Close _, Some (On_close f) -> run f
  | Change (_, text), Some (On_change f | On_query (f, _)) ->
      run (fun () -> f text)
  | Toggle (_, checked), Some (On_toggle f) -> run (fun () -> f checked)
  | Select (_, index), Some (On_select f)
  | Answer (_, index), Some (On_answer f) ->
      run (fun () -> f index)
  | Chosen (_, files), Some (On_chosen f) -> run (fun () -> f files)
  | Placed (_, left, top, right, bottom), Some (On_placed f) ->
      run (fun () -> f (left, top, right, bottom))
  | Canvas (_, event), Some (On_canvas f | On_query (_, f)) ->
      run (fun () -> f event)
  | Pointer (_, what, x, y), Some (On_pointer f) -> run (fun () -> f what x y)
  | Edited (_, revision, text, from, upto), Some (On_edited f) ->
      run (fun () -> f revision text from upto)
  | Live (_, event), Some (On_live f) -> run (fun () -> f event)
  | In_view (_, parts), Some (On_in_view f) -> run (fun () -> f parts)
  | Received (_, received), _ ->
      let own = Hashtbl.find_opt t.listeners received.program in
      let heard =
        if Option.is_some own then own else Hashtbl.find_opt t.listeners ""
      in
      Option.iter (fun f -> run (fun () -> f received)) heard
  | ( ( Click _ | Change _ | Close _ | Toggle _ | Select _ | Answer _ | Chosen _
      | Placed _ | Canvas _ | Pointer _ | Edited _ | Live _ | In_view _ ),
      ( Some
          ( On_click _ | On_change _ | On_close _ | On_toggle _ | On_select _
          | On_answer _ | On_chosen _ | On_placed _ | On_canvas _ | On_query _
          | On_pointer _ | On_edited _ | On_live _ | On_in_view _ )
      | None ) ) ->
      ()
