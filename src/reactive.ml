module Int_map = Map.Make (Int)

type state = Clean | Check | Dirty | Disposed

type node = {
  id : int;
  mutable run : unit -> unit;
  mutable sources : source list;
  mutable output : source option;
  mutable owned : node list;
  mutable cleanups : (unit -> unit) list;
  mutable state : state;
  mutable pass : int;
  mutable runs : int;
}

and source = { mutable observers : node Int_map.t; maker : node option }

type context = {
  mutable listener : node option;
  mutable owner : node option;
  mutable depth : int;
  mutable queue : node Int_map.t;
  mutable next_id : int;
  mutable pass : int;
}

let context =
  Domain.DLS.new_key (fun () ->
      {
        listener = None;
        owner = None;
        depth = 0;
        queue = Int_map.empty;
        next_id = 0;
        pass = 0;
      })

type 'a fixed = Const of 'a [@@unboxed]
type 'a accessor = Const of 'a | Derived of (unit -> 'a)

type 'a setter = {
  mutable value : 'a;
  equals : 'a -> 'a -> bool;
  source : source;
}

let new_node c run =
  c.next_id <- c.next_id + 1;
  {
    id = c.next_id;
    run;
    sources = [];
    output = None;
    owned = [];
    cleanups = [];
    state = Clean;
    pass = 0;
    runs = 0;
  }

let track c source =
  match c.listener with
  | Some ({ state = Clean | Check | Dirty; _ } as node)
    when not (Int_map.mem node.id source.observers) ->
      node.sources <- source :: node.sources;
      source.observers <- Int_map.add node.id node source.observers
  | Some _ | None -> ()

let rec mark c state node =
  match node.state with
  | Disposed -> ()
  | Clean | Check | Dirty ->
      (match (node.state, state) with
      | Dirty, _ -> ()
      | (Clean | Check | Disposed), _ -> node.state <- state);
      if not (Int_map.mem node.id c.queue) then (
        c.queue <- Int_map.add node.id node c.queue;
        Option.iter (mark_readers c Check) node.output)

and mark_readers c state source =
  Int_map.iter (fun _id node -> mark c state node) source.observers

let waits : type a. a Effect.t -> bool = function
  | Eio.Private.Effects.Get_context | Eio.Private.Effects.Fork _
  | Eio_unix.Private.Get_monotonic_clock | Eio_unix.Private.Pipe _
  | Eio_unix.Private.Import_file _ | Eio_unix.Net.Import_socket_stream _
  | Eio_unix.Net.Import_socket_listening _
  | Eio_unix.Net.Import_socket_datagram _ | Eio_unix.Net.Socketpair_stream _
  | Eio_unix.Net.Socketpair_datagram _ ->
      false
  | _ -> true

let within ?(may_wait = false) c ~listener ~owner f =
  let listener' = c.listener and owner' = c.owner in
  let enter () =
    c.listener <- listener;
    c.owner <- owner
  and leave () =
    c.listener <- listener';
    c.owner <- owner'
  in
  enter ();
  Fun.protect ~finally:leave (fun () ->
      match f () with
      | result -> result
      | effect wait, k when waits wait -> (
          if not may_wait then
            Effect.Deep.discontinue k
              (Invalid_argument
                 "Guitype: an effect, or what makes a view, does not wait: \
                  what waits goes in App.fork")
          else
            match
              leave ();
              Effect.perform wait
            with
            | result ->
                enter ();
                Effect.Deep.continue k result
            | exception e ->
                let backtrace = Printexc.get_raw_backtrace () in
                enter ();
                Effect.Deep.discontinue_with_backtrace k e backtrace))

let rec reset c node =
  let owned = node.owned and cleanups = node.cleanups in
  node.owned <- [];
  node.cleanups <- [];
  List.iter (dispose c) owned;
  within c ~listener:None ~owner:None (fun () ->
      List.iter (fun f -> f ()) cleanups);
  List.iter
    (fun source -> source.observers <- Int_map.remove node.id source.observers)
    node.sources;
  node.sources <- []

and dispose c node =
  node.state <- Disposed;
  reset c node

let adopt c node =
  match c.owner with
  | Some owner -> owner.owned <- node :: owner.owned
  | None -> ()

let endless = 1000

let count c (node : node) =
  if node.pass <> c.pass then (
    node.pass <- c.pass;
    node.runs <- 0);
  node.runs <- node.runs + 1;
  if node.runs > endless then
    invalid_arg "Guitype: an effect sets what makes it run again, without end"

let failing node f =
  match f () with
  | result -> result
  | exception e ->
      let backtrace = Printexc.get_raw_backtrace () in
      (match node.state with
      | Clean | Check -> node.state <- Dirty
      | Dirty | Disposed -> ());
      Printexc.raise_with_backtrace e backtrace

let rec settle c f =
  c.depth <- c.depth + 1;
  match f () with
  | result ->
      leave c None;
      result
  | exception e ->
      let backtrace = Printexc.get_raw_backtrace () in
      leave c (Some (e, backtrace));
      Printexc.raise_with_backtrace e backtrace

and leave c failure =
  c.depth <- c.depth - 1;
  if c.depth = 0 then flush c failure

and flush c failure =
  c.depth <- 1;
  c.pass <- c.pass + 1;
  let failure = drain c failure in
  c.depth <- 0;
  Option.iter
    (fun (e, backtrace) -> Printexc.raise_with_backtrace e backtrace)
    failure

and drain c failure =
  match Int_map.min_binding_opt c.queue with
  | None -> failure
  | Some (id, node) -> (
      c.queue <- Int_map.remove id c.queue;
      match
        count c node;
        refresh c node
      with
      | () -> drain c failure
      | exception e ->
          let backtrace = Printexc.get_raw_backtrace () in
          drain c
            (match failure with
            | Some _ -> failure
            | None -> Some (e, backtrace)))

and refresh c node =
  match node.state with
  | Clean | Disposed -> ()
  | Dirty -> compute c node node.run
  | Check -> (
      failing node (fun () ->
          List.iter
            (fun source ->
              match node.state with
              | Check -> Option.iter (refresh c) source.maker
              | Clean | Dirty | Disposed -> ())
            (List.rev node.sources));
      match node.state with
      | Check -> node.state <- Clean
      | Dirty -> compute c node node.run
      | Clean | Disposed -> ())

and compute : 'a. context -> node -> (unit -> 'a) -> 'a =
 fun c node f ->
  settle c @@ fun () ->
  failing node @@ fun () ->
  reset c node;
  node.state <- Clean;
  let result = within c ~listener:(Some node) ~owner:(Some node) f in
  (match node.state with
  | Disposed -> reset c node
  | Clean | Check | Dirty -> ());
  result

let create_signal ?(equals = ( == )) value =
  let source = { observers = Int_map.empty; maker = None } in
  let s = { value; equals; source } in
  ( Derived
      (fun () ->
        track (Domain.DLS.get context) source;
        s.value),
    s )

let fixed (Const value : _ fixed) = value
let get = function Const value -> value | Derived f -> f ()

let hold c s value =
  if not (s.equals s.value value) then (
    s.value <- value;
    mark_readers c Dirty s.source)

let set s value =
  let c = Domain.DLS.get context in
  hold c s value;
  if c.depth = 0 then flush c None

let update s f = set s (f s.value)

let create_memo ?(equals = ( == )) f =
  let c = Domain.DLS.get context in
  let node = new_node c ignore in
  adopt c node;
  let source = { observers = Int_map.empty; maker = Some node } in
  node.output <- Some source;
  let s = { value = compute c node f; equals; source } in
  node.run <- (fun () -> hold c s (f ()));
  Derived
    (fun () ->
      Fun.protect ~finally:(fun () -> track c source) (fun () -> refresh c node);
      s.value)

let create_effect f =
  let c = Domain.DLS.get context in
  let node = new_node c f in
  adopt c node;
  compute c node f

let batch f =
  let c = Domain.DLS.get context in
  let ended = ref false in
  c.depth <- c.depth + 1;
  let finish failure =
    if not !ended then (
      ended := true;
      leave c failure)
  in
  match f () with
  | result ->
      finish None;
      result
  | exception e ->
      let backtrace = Printexc.get_raw_backtrace () in
      finish (Some (e, backtrace));
      Printexc.raise_with_backtrace e backtrace
  | effect wait, k when waits wait -> (
      match
        finish None;
        Effect.perform wait
      with
      | result -> Effect.Deep.continue k result
      | exception e ->
          Effect.Deep.discontinue_with_backtrace k e
            (Printexc.get_raw_backtrace ()))

let untrack f =
  let c = Domain.DLS.get context in
  within c ~listener:None ~owner:c.owner f

let detach f =
  let c = Domain.DLS.get context in
  within c ~listener:None ~owner:None f

let on_cleanup f =
  match (Domain.DLS.get context).owner with
  | Some owner -> owner.cleanups <- f :: owner.cleanups
  | None -> ()

let create_root f =
  let c = Domain.DLS.get context in
  let root = new_node c ignore in
  within ~may_wait:true c ~listener:None ~owner:(Some root) (fun () ->
      f (fun () -> dispose c root))
