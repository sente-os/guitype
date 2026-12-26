module R = Reactive

module View = struct
  type frame = {
    width : unit -> (float * float) option;
    height : unit -> (float * float) option;
    align : unit -> Native.align option;
    valign : unit -> Native.align option;
  }

  type t = { id : Native.id; focused : Native.id; frame : frame }

  let unframed =
    let unset () = None in
    { width = unset; height = unset; align = unset; valign = unset }

  let of_id id = { id; focused = id; frame = unframed }
  let focus (view : t) = Ui.push (Ui.current ()) (Focus view.focused)
  let asking (view : t) f = Eio.Fiber.with_binding Ui.asking view.id f
end

type text = string R.accessor list
type children = View.t R.accessor list

type spacing =
  | Default
  | Small
  | Half_item
  | No_spacing
  | Window_spacing
  | Ems of float

let native_spacing : spacing -> Native.spacing = function
  | Default -> Default
  | Small -> Small
  | Half_item -> Half_item
  | No_spacing -> No_spacing
  | Window_spacing -> Window_spacing
  | Ems ems -> Ems (Float.max 0. ems)

let component f = R.untrack f
let once = R.fixed
let fixed value : _ R.fixed = Const value

let control ui create : View.t =
  let id = Ui.fresh ui in
  Ui.push ui (create id);
  R.on_cleanup (fun () -> Ui.push ui (Remove id));
  View.of_id id

let bind_text ui (view : View.t) (text : text) =
  let text =
    R.create_memo ~equals:String.equal (fun () ->
        String.concat "" (List.map R.get text))
  in
  R.create_effect (fun () -> Ui.push ui (Set_text (view.id, R.get text)))

let bind_enabled ui (view : View.t) = function
  | None -> ()
  | Some enabled ->
      R.create_effect (fun () ->
          Ui.push ui (Set_enabled (view.id, R.get enabled)))

let group ui ~vertical spacing =
  control ui (fun id -> Group_create (id, vertical, native_spacing spacing))

let show ui (holder : View.t) index (view : View.t) =
  Ui.push ui (Insert (holder.id, index, view.id));
  R.on_cleanup (fun () -> Ui.push ui (Take_out (holder.id, view.id)))

let insert ui (holder : View.t) index (child : View.t R.accessor) =
  match child with
  | Const (view : View.t) -> Ui.push ui (Insert (holder.id, index, view.id))
  | Derived _ ->
      let slot = group ui ~vertical:true No_spacing in
      Ui.push ui (Insert (holder.id, index, slot.id));
      R.create_effect (fun () -> show ui slot 0 (R.get child))

let insert_all ui holder children = List.iteri (insert ui holder) children

let one ui (children : children) =
  match children with
  | [ Const view ] -> view
  | _ ->
      let column = group ui ~vertical:true Default in
      insert_all ui column children;
      column

let list_of ui (view : View.t) ~items ~equal ~native ~push ~select =
  let shown =
    R.create_memo ~equals:(List.equal equal) (fun () ->
        List.map native (R.get items))
  in
  R.create_effect (fun () -> Ui.push ui (push (R.get shown)));
  let on_screen = ref [] in
  let answered, answer = R.create_signal ~equals:(fun () () -> false) () in
  R.create_effect (fun () ->
      R.get answered;
      let items = R.get items in
      Ui.once_shown ui (fun () -> on_screen := items);
      let index = Option.bind select (fun is -> List.find_index is items) in
      if Option.is_some select then
        Ui.push ui (Set_selected (view.id, Option.value index ~default:(-1))));
  let at index = if index < 0 then None else List.nth_opt !on_screen index in
  ( at,
    fun choose ->
      Ui.On_select
        (fun index ->
          choose (at index);
          R.set answer ()) )

let label ui ~font ?(alignment = Native.Left) ?(fill = true) ?size ~truncate
    text =
  let view =
    control ui (fun id ->
        Label_create (id, font, alignment, truncate, fill, size))
  in
  bind_text ui view text;
  view

module Menu = struct
  type t = { id : Native.id }
  type entry = { entry : Native.id }

  let make ~title ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui (Menu_create (id, once title));
    R.on_cleanup (fun () -> Ui.push ui (Remove id));
    List.iter
      (fun child -> Ui.push ui (Add_menu_item (id, (once child).entry)))
      children;
    { id }

  let entry ui create =
    let id = Ui.fresh ui in
    Ui.push ui (create id);
    R.on_cleanup (fun () -> Ui.push ui (Remove id));
    id

  module Item = struct
    let make ?shortcut ?enabled ?checked ~on_click ~children () =
      component @@ fun () ->
      let ui = Ui.current () in
      let shortcut = Option.map once shortcut in
      (match shortcut with
      | Some Key.Escape ->
          invalid_arg "Guitype.Menu.Item: Escape is a window's shortcut"
      | Some (Command _ | Shift_command _) | None -> ());
      let id = entry ui (fun id -> Menu_item_create (id, shortcut)) in
      Ui.handle ui id (On_click on_click);
      bind_text ui (View.of_id id) children;
      bind_enabled ui (View.of_id id) enabled;
      Option.iter
        (fun checked ->
          R.create_effect (fun () ->
              Ui.push ui (Set_checked (id, R.get checked))))
        checked;
      { entry = id }
  end

  module Separator = struct
    let make () =
      component @@ fun () ->
      { entry = entry (Ui.current ()) (fun id -> Menu_separator_create id) }
  end

  module Choice = struct
    let make ?enabled ~title ~choices ~chosen ~on_choose () =
      component @@ fun () ->
      let ui = Ui.current () in
      let id = entry ui (fun id -> Menu_choice_create (id, once title)) in
      let _, on_select =
        list_of ui (View.of_id id) ~items:choices ~equal:String.equal
          ~native:fst
          ~push:(fun texts -> Set_choices (id, texts))
          ~select:(Some (fun (_text, choice) -> R.get chosen choice))
      in
      Ui.handle ui id
        (on_select (Option.iter (fun (_text, choice) -> on_choose choice)));
      bind_enabled ui (View.of_id id) enabled;
      { entry = id }
  end
end

module Window = struct
  let bound ui ~max_width ~max_height (content : View.t) =
    match (max_width, max_height) with
    | None, None -> content
    | width, height ->
        let most = Option.fold ~none:(-1.) ~some:(Float.max 0.) in
        let bound = group ui ~vertical:true No_spacing in
        Ui.push ui
          (Set_frame
             (bound.id, -1., most width, -1., most height, Unaligned, Unaligned));
        Ui.push ui (Insert (bound.id, 0, content.id));
        bound

  let furnish ui id ~menus ~shortcuts ?on_drop ?max_width ?max_height ~title
      children =
    List.iter
      (fun (shortcut, on_press) ->
        let key_id = Ui.fresh ui in
        Ui.handle ui key_id (On_click on_press);
        Ui.push ui (Add_shortcut (id, shortcut, key_id)))
      (once shortcuts);
    List.iter
      (fun (menu : Menu.t) -> Ui.push ui (Add_menu (id, menu.id)))
      (once menus);
    Option.iter
      (fun on_drop ->
        let drops = Ui.fresh ui in
        Ui.handle ui drops (On_chosen on_drop);
        Ui.push ui (Accept_drops (id, drops)))
      on_drop;
    let content = bound ui ~max_width ~max_height (one ui children) in
    Ui.push ui (Insert (id, 0, content.id));
    R.create_effect (fun () -> Ui.push ui (Window_set_title (id, R.get title)))

  let make ?(size = fixed (0., 0.)) ?at ?(margin = fixed Window_spacing)
      ?toolbar ?(shortcuts = fixed []) ?menus ?program_menu
      ?(resizable = fixed true) ?(document = fixed false) ?max_width ?max_height
      ?full_screen ?on_settings ?on_drop ?on_active ~title ~on_close ~children
      () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Option.iter (fun made -> made := id :: !made) ui.making;
    let is_main =
      Option.is_some program_menu
      || Option.is_some menus || Option.is_some on_settings
    in
    let menus = Option.value menus ~default:(fixed []) in
    Ui.push ui
      (Window_create
         ( id,
           native_spacing (once margin),
           once resizable,
           once document,
           is_main ));
    Ui.handle ui id (On_close on_close);
    Option.iter
      (fun on_active ->
        let active = Ui.fresh ui in
        Ui.handle ui active (On_click on_active);
        Ui.push ui (Tell_active (id, active)))
      on_active;
    furnish ui id ~menus ~shortcuts ?on_drop
      ?max_width:(Option.map once max_width)
      ?max_height:(Option.map once max_height)
      ~title children;
    Option.iter
      (fun on_settings ->
        let item = Ui.fresh ui in
        Ui.handle ui item (On_click on_settings);
        Ui.push ui (Add_settings (id, item)))
      on_settings;
    List.iter
      (fun (item : Menu.entry) ->
        Ui.push ui (Add_program_item (id, item.entry)))
      (Option.fold ~none:[] ~some:once program_menu);
    Option.iter
      (fun bar ->
        let (bar : View.t) = once bar in
        Ui.push ui (Set_toolbar (id, bar.id)))
      toolbar;
    let width, height = once size in
    Option.iter
      (fun at ->
        let ({ x; y } : Drawing.point) = once at in
        Ui.push ui (Window_at (id, x, y)))
      at;
    Ui.push ui (Window_show (id, width, height));
    Option.iter
      (fun full ->
        R.create_effect (fun () ->
            Ui.push ui (Window_full_screen (id, R.get full))))
      full_screen;
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))

  let while_ shown make =
    let ui = Ui.current () in
    let made = ref [] in
    ui.shown_windows <- (shown, made) :: ui.shown_windows;
    R.on_cleanup (fun () ->
        ui.shown_windows <-
          List.filter (fun (_, other) -> other != made) ui.shown_windows);
    let on = R.create_memo (fun () -> R.get shown) in
    R.create_effect (fun () ->
        made := [];
        if R.get on then (
          let outer = ui.making in
          ui.making <- Some made;
          Fun.protect
            ~finally:(fun () -> ui.making <- outer)
            (fun () -> R.untrack make)))

  let to_front shown =
    let ui = Ui.current () in
    List.iter
      (fun (other, made) ->
        if other == shown then
          List.iter (fun id -> Ui.push ui (Window_front id)) (List.rev !made))
      ui.shown_windows

  let opener make =
    let shown, show = R.create_signal ~equals:Bool.equal false in
    while_ shown (fun () -> make ~close:(fun () -> R.set show false));
    fun () ->
      if R.untrack (fun () -> R.get shown) then to_front shown
      else R.set show true
end

let aligned : Drawing.align option -> Native.alignment = function
  | None | Some Left -> Left
  | Some Center -> Center
  | Some Right -> Right

module Label = struct
  let make ?(truncate = fixed false) ?(fill = fixed true) ?align ~children () =
    component @@ fun () ->
    label (Ui.current ()) ~font:Plain ~fill:(once fill)
      ~alignment:(aligned (Option.map once align))
      ~truncate:(once truncate) children
end

module Heading = struct
  let make ?align ?size ~children () =
    component @@ fun () ->
    label (Ui.current ()) ~font:Heading ?size:(Option.map once size)
      ~alignment:(aligned (Option.map once align))
      ~truncate:false children
end

module Title = struct
  let make ?align ?size ~children () =
    component @@ fun () ->
    label (Ui.current ()) ~font:Title ?size:(Option.map once size)
      ~alignment:(aligned (Option.map once align))
      ~truncate:true children
end

module Paragraph = struct
  type size = Body | Heading | Title
  type tone = Text | Muted | Link

  type span = {
    from : int;
    upto : int;
    size : size;
    bold : bool;
    italic : bool;
    fixed : bool;
    tone : tone;
  }

  let native (span : span) : Native.span =
    {
      from = span.from;
      upto = span.upto;
      size =
        (match span.size with
        | Body -> Body_size
        | Heading -> Heading_size
        | Title -> Title_size);
      bold = span.bold;
      italic = span.italic;
      fixed = span.fixed;
      tone =
        (match span.tone with
        | Text -> Text_tone
        | Muted -> Muted_tone
        | Link -> Link_tone);
    }

  let make ?spans ?selectable ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let selection : Native.selection =
      match Option.map once selectable with
      | None -> Usual_selection
      | Some true -> Always_selected
      | Some false -> Never_selected
    in
    let view = control ui (fun id -> Paragraph_create (id, selection)) in
    bind_text ui view children;
    Option.iter
      (fun spans ->
        R.create_effect (fun () ->
            let spans = R.get spans in
            let size =
              List.fold_left
                (fun most (span : span) -> Int.max most span.upto)
                0 spans
            in
            Ui.push ui (Set_spans (view.id, size, List.map native spans))))
      spans;
    view
end

module Icon = struct
  type source = Drawing.icon =
    | File of string
    | Type of string
    | Picture of string

  let same a b =
    match (a, b) with
    | File a, File b | Type a, Type b | Picture a, Picture b -> String.equal a b
    | (File _ | Type _ | Picture _), _ -> false

  let native : source -> Native.icon_kind * string = function
    | File path -> (Icon_file, path)
    | Type mime -> (Icon_type, mime)
    | Picture file -> (Icon_picture, file)

  let same_kind (a : Native.icon_kind) (b : Native.icon_kind) =
    match (a, b) with
    | Icon_file, Icon_file
    | Icon_type, Icon_type
    | Icon_picture, Icon_picture
    | Icon_none, Icon_none ->
        true
    | (Icon_file | Icon_type | Icon_picture | Icon_none), _ -> false

  let place ui size source =
    let view = control ui (fun id -> Icon_create (id, size)) in
    let source = R.create_memo ~equals:same (fun () -> R.get source) in
    R.create_effect (fun () ->
        let kind, source = native (R.get source) in
        Ui.push ui (Set_icon (view.id, kind, source)));
    view

  let make ~size ~source () =
    component @@ fun () -> place (Ui.current ()) (once size) source
end

module Ids = Map.Make (Int)

let keep_pictures ui (view : View.t) kept used =
  Ids.iter
    (fun id (_ : Picture.t) ->
      if not (Ids.mem id used) then Ui.push ui (Drop_picture (view.id, id)))
    !kept;
  Ids.iter
    (fun id (p : Picture.t) ->
      if not (Ids.mem id !kept) then
        Ui.push ui (Add_picture (view.id, id, p.width, p.height, p.pixels)))
    used;
  kept := used

module Pixel_canvas = struct
  type box = { x : int; y : int; width : int; height : int }

  type mark =
    | Piece of { picture : Picture.t; from : box; x : int; y : int }
    | Fill of Color.t * box
    | Write of {
        text : string;
        color : Color.t;
        x : int;
        y : int;
        width : int;
        right : bool;
      }

  type held = Alone | Shift | Command

  type pointer =
    | Pressed of held
    | Moved
    | Released
    | Scrolled
    | Double_clicked

  let native = function
    | Piece { picture; from; x; y } ->
        Native.Piece (picture.id, from.x, from.y, from.width, from.height, x, y)
    | Fill (color, { x; y; width; height }) ->
        Native.Fill (Color.packed color, x, y, width, height)
    | Write { text; color; x; y; width; right } ->
        Native.Write (Color.packed color, x, y, width, right, text)

  let make ~width ~height ?(scale = R.Const 1) ?drag ?menu ?minimize ?resize
      ?(on_resize = fun ~width:_ ~height:_ -> ()) ?on_drop ~drawing ~on_pointer
      () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Pixel_canvas_create id) in
    let dropped = ref (0, 0) in
    Ui.handle ui view.id
      (On_pointer
         (fun what x y ->
           match what with
           | Dropped -> dropped := (x, y)
           | Pressed -> on_pointer (Pressed Alone) ~x ~y
           | Pressed_with_shift -> on_pointer (Pressed Shift) ~x ~y
           | Pressed_with_command -> on_pointer (Pressed Command) ~x ~y
           | Moved -> on_pointer Moved ~x ~y
           | Released -> on_pointer Released ~x ~y
           | Scrolled -> on_pointer Scrolled ~x ~y
           | Double_clicked -> on_pointer Double_clicked ~x ~y
           | Resized -> on_resize ~width:x ~height:y));
    Option.iter
      (fun on_drop ->
        let drops = Ui.fresh ui in
        Ui.handle ui drops
          (On_chosen
             (fun files ->
               let x, y = !dropped in
               on_drop files ~x ~y));
        Ui.push ui (Accept_drops (view.id, drops)))
      on_drop;
    let place (what : Native.place) =
      Option.iter (fun box ->
          R.create_effect (fun () ->
              let { x; y; width; height } = R.get box in
              Ui.push ui (Set_place (view.id, what, x, y, width, height))))
    in
    place Drag drag;
    place Menu menu;
    place Minimize minimize;
    place Resize resize;
    R.create_effect (fun () ->
        Ui.push ui
          (Set_pixel_canvas (view.id, R.get width, R.get height, R.get scale)));
    let kept = ref Ids.empty in
    R.create_effect (fun () ->
        let marks = R.get drawing in
        let used =
          List.fold_left
            (fun used -> function
              | Piece { picture; _ } -> Ids.add picture.id picture used
              | Fill _ | Write _ -> used)
            Ids.empty marks
        in
        keep_pictures ui view kept used;
        Ui.push ui (Set_pixels (view.id, List.map native marks)));
    view
end

module Live_view = struct
  let make ~frame ?(cursor = R.Const Live.Arrow) ~on_event () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Live_create id) in
    Ui.handle ui view.id (On_live on_event);
    R.create_effect (fun () ->
        Ui.push ui
          (match R.get frame with
          | Some { Live.memory; stride; width; height } ->
              Set_live (view.id, memory, stride, width, height)
          | None -> Clear_live view.id));
    R.create_effect (fun () -> Ui.push ui (Set_cursor (view.id, R.get cursor)));
    view
end

module Skin_window = struct
  let make ?(menus = fixed []) ?(shortcuts = fixed []) ?on_drop ?on_key ~title
      ~on_close ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui and keys = Ui.fresh ui in
    Ui.push ui (Skin_window_create (id, keys));
    Ui.handle ui id (On_close on_close);
    Option.iter
      (fun on_key ->
        Ui.handle ui keys
          (On_canvas
             (function
             | Key key -> on_key key
             | Sized _ | Pressed _ | Moved _ | Focused _ | Scrolled _ | Read _
             | Seen _ | Pressed_secondary _ | Left_it | Let_go | Carried _
             | Taken _ | Put_down _ | Carried_off ->
                 ())))
      on_key;
    Window.furnish ui id ~menus ~shortcuts ?on_drop ~title children;
    Ui.push ui (Window_show (id, 0., 0.));
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))
end

module Details = struct
  type item = { name : Native.id; value : Native.id }

  module Item = struct
    let make ~name ~children () =
      component @@ fun () ->
      let ui = Ui.current () in
      let name = label ui ~font:Plain ~truncate:false [ name ] in
      let value =
        control ui (fun id -> Paragraph_create (id, Usual_selection))
      in
      bind_text ui value children;
      { name = name.id; value = value.id }
  end

  module Control = struct
    let make ~name ~children () =
      component @@ fun () ->
      let ui = Ui.current () in
      let name = label ui ~font:Plain ~truncate:false [ name ] in
      let (value : View.t) = one ui children in
      { name = name.id; value = value.id }
  end

  let make ?(width = fixed 17.) ?(names = fixed 5.5) ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id -> Details_create (id, once width, once names))
    in
    List.iter
      (fun child ->
        let (item : item) = once child in
        Ui.push ui (Details_add (view.id, item.name, item.value)))
      children;
    view
end

module Form = struct
  type field = { label : Native.id; view : Native.id; top : bool }

  module Field = struct
    let make ~label:text ?(top = fixed false) ~children () =
      component @@ fun () ->
      let ui = Ui.current () in
      let label =
        label ui ~font:Plain ~alignment:Right ~fill:false ~truncate:false
          [ text ]
      in
      let (view : View.t) = one ui children in
      { label = label.id; view = view.id; top = once top }
  end

  let make ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Form_create id) in
    List.iter
      (fun child ->
        let (field : field) = once child in
        Ui.push ui (Form_add (view.id, field.label, field.view, field.top)))
      children;
    view
end

module Button = struct
  let make ?enabled ?(default = fixed false) ~on_click ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Button_create (id, "")) in
    Ui.handle ui view.id (On_click on_click);
    bind_text ui view children;
    bind_enabled ui view enabled;
    if once default then Ui.push ui (Make_default view.id);
    view
end

module Checkbox = struct
  let make ?enabled ~checked ~on_toggle ?(children = []) () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Checkbox_create (id, "")) in
    let answered, answer = R.create_signal ~equals:(fun () () -> false) () in
    Ui.handle ui view.id
      (On_toggle
         (fun checked ->
           on_toggle checked;
           R.set answer ()));
    R.create_effect (fun () ->
        R.get answered;
        Ui.push ui (Set_checked (view.id, R.get checked)));
    bind_text ui view children;
    bind_enabled ui view enabled;
    view
end

module Text_field = struct
  let create ?search ?(label = fixed "") ?(hidden = fixed false) ?enabled ~text
      ~on_change ?on_key () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id ->
          Text_field_create
            ( id,
              once label,
              once hidden,
              Option.is_some on_key,
              Option.map (fun hint -> (once hint, Sign.path Magnifier)) search
            ))
    in
    Ui.handle ui view.id
      (On_query
         ( on_change,
           function
           | Key key -> Option.iter (fun f -> f key) on_key
           | Sized _ | Pressed _ | Pressed_secondary _ | Moved _ | Focused _
           | Scrolled _ | Read _ | Seen _ | Left_it | Let_go | Carried _
           | Taken _ | Put_down _ | Carried_off ->
               () ));
    bind_text ui view [ text ];
    bind_enabled ui view enabled;
    view

  let make ?label ?hidden ?enabled ~text ~on_change ?on_key () =
    create ?label ?hidden ?enabled ~text ~on_change ?on_key ()
end

module Text_area = struct
  type size = Paragraph.size = Body | Heading | Title
  type tone = Paragraph.tone = Text | Muted | Link

  type span = Paragraph.span = {
    from : int;
    upto : int;
    size : size;
    bold : bool;
    italic : bool;
    fixed : bool;
    tone : tone;
  }

  type value = { text : string; from : int; upto : int }

  let same a b =
    a.from = b.from && a.upto = b.upto && String.equal a.text b.text

  let native = Paragraph.native

  let make ~value ?(spans = R.Const []) ?(field = fixed false) ~on_change
      ?on_submit ?(border = fixed true) ?(placeholder = fixed "")
      ?(lines = fixed 4) ?(column = fixed 38.) () =
    component @@ fun () ->
    let ui = Ui.current () in
    let submit =
      match on_submit with
      | Some on_submit ->
          let id = Ui.fresh ui in
          Ui.handle ui id (On_click on_submit);
          id
      | None -> -1
    in
    let view =
      control ui (fun id ->
          Text_area_create
            ( id,
              once field,
              submit,
              once border,
              once placeholder,
              Int.max 1 (once lines),
              once column ))
    in
    let known = ref { text = ""; from = 0; upto = 0 } and revision = ref 0 in
    Ui.handle ui view.id
      (On_edited
         (fun at text from upto ->
           revision := at;
           known := { text; from; upto };
           on_change !known));
    let spans =
      R.create_memo ~equals:(fun _ _ -> false) (fun () -> R.get spans)
    in
    let styled = ref [] in
    R.create_effect (fun () ->
        let value = R.get value and spans = R.get spans in
        if not (same value !known) then (
          known := value;
          Ui.push ui
            (Set_text_area
               (view.id, !revision, value.text, value.from, value.upto)));
        if spans != !styled then (
          styled := spans;
          Ui.push ui
            (Set_spans (view.id, String.length value.text, List.map native spans))));
    view

  let command command (view : View.t) =
    Ui.push (Ui.current ()) (Text_command (view.id, command))

  let cut = command Cut
  let copy = command Copy
  let paste = command Paste
  let select_all = command Select_all
end

module Choice = struct
  let make ?(fitted = fixed false) ~choices ~chosen ~on_choose () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Choice_create (id, once fitted)) in
    let _, on_select =
      list_of ui view ~items:choices ~equal:String.equal ~native:fst
        ~push:(fun texts -> Set_choices (view.id, texts))
        ~select:(Some (fun (_text, choice) -> R.get chosen choice))
    in
    Ui.handle ui view.id
      (on_select (Option.iter (fun (_text, choice) -> on_choose choice)));
    view
end

module Progress = struct
  let make ~value () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Progress_create id) in
    R.create_effect (fun () -> Ui.push ui (Set_value (view.id, R.get value)));
    view
end

module Slider = struct
  type thumb = Block | Triangle

  let red = Color.of_hex 0xff3434

  let make ?(thumb = fixed Block) ?(thumb_color = fixed red) ?color
      ?(thickness = fixed 0.65) ?enabled ~value ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let triangle = match once thumb with Triangle -> true | Block -> false in
    let color =
      Option.fold color ~none:(-1) ~some:(fun color ->
          Color.packed (once color))
    in
    let view =
      control ui (fun id ->
          Slider_create
            ( id,
              triangle,
              color,
              once thickness,
              Color.packed (once thumb_color) ))
    in
    Ui.handle ui view.id
      (On_select
         (fun step -> on_change (Float.of_int step /. Native.slider_steps)));
    R.create_effect (fun () -> Ui.push ui (Set_value (view.id, R.get value)));
    bind_enabled ui view enabled;
    view
end

module Media_buttons = struct
  type state = Playing | Paused | Stopped
  type button = Previous | Play_pause | Stop | Next

  let green = Color.of_hex 0x74e000

  let make ~state ~buttons ?(color = fixed green)
      ?(enabled = R.Const (fun (_ : button) -> true)) ~on_press () =
    component @@ fun () ->
    let ui = Ui.current () in
    let row = group ui ~vertical:false No_spacing in
    Ui.push ui
      (Set_frame (row.id, -1., -1., -1., -1., Native.Middle, Unaligned));
    let color = Color.packed (once color) in
    let buttons = once buttons in
    let last = List.length buttons - 1 in
    List.iteri
      (fun index button ->
        let (symbol : Native.media_symbol), (signs : Sign.t list) =
          match button with
          | Previous -> (Skip_back, [ Previous ])
          | Play_pause -> (Play_pause, [ Play; Pause ])
          | Stop -> (Stop_symbol, [ Stop ])
          | Next -> (Skip_forward, [ Next ])
        in
        let view =
          control ui (fun id ->
              Media_button_create
                ( id,
                  symbol,
                  List.map Sign.path signs,
                  index = 0,
                  index = last,
                  color ))
        in
        Ui.handle ui view.id (On_click (fun () -> on_press button));
        bind_enabled ui view (Some (R.Derived (fun () -> R.get enabled button)));
        Ui.push ui (Insert (row.id, index, view.id));
        match button with
        | Play_pause ->
            R.create_effect (fun () ->
                Ui.push ui
                  (Set_media_state
                     ( view.id,
                       match R.get state with
                       | Playing -> Media_playing
                       | Paused -> Media_paused
                       | Stopped -> Media_stopped )))
        | Previous | Stop | Next -> ())
      buttons;
    row
end

module Palette = struct
  let make ?(margin = fixed Window_spacing) ?(top = fixed 0.2)
      ?(radius = fixed 0.) ?covering ~shown ~on_dismiss ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui
      (Palette_create
         ( id,
           native_spacing (once margin),
           once top,
           once radius,
           Option.map once covering ));
    Ui.handle ui id (On_close on_dismiss);
    let content = one ui children in
    Ui.push ui (Insert (id, 0, content.id));
    R.create_effect (fun () -> Ui.push ui (Palette_show (id, R.get shown)));
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))
end

module Popover = struct
  let make ?(margin = fixed Window_spacing) ~at ~on_dismiss ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui (Popover_create (id, native_spacing (once margin)));
    Ui.handle ui id (On_close on_dismiss);
    let content = one ui children in
    Ui.push ui (Insert (id, 0, content.id));
    R.create_effect (fun () ->
        match (R.get at : Drawing.rect option) with
        | Some { left; top; right; bottom } ->
            Ui.push ui (Popover_show (id, left, top, right, bottom))
        | None -> Ui.push ui (Popover_dismiss id));
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))
end

module Dropdown = struct
  let make ~under ?(radius = fixed 0.)
      ?(outline = fixed (Some (Drawing.Mixed (Panel, Panel_text, 0.38))))
      ?(outline_width = fixed 1.) ?(background = fixed Drawing.Panel)
      ?(keyboard = fixed false) ~shown ~on_dismiss ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui
      (Dropdown_create
         ( id,
           (once under : View.t).id,
           once radius,
           once outline,
           once outline_width,
           once keyboard,
           once background ));
    Ui.handle ui id (On_close on_dismiss);
    Ui.push ui (Insert (id, 0, (one ui children : View.t).id));
    R.create_effect (fun () -> Ui.push ui (Dropdown_show (id, R.get shown)));
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))
end

module Canvas = struct
  type growth = Fixed | Wide | Both

  type pointer =
    | Pressed
    | Double_pressed
    | Secondary_pressed
    | Dragged
    | Released
    | Scrolled of float

  type carried = Over of Drawing.point | Away | Taken of Drawing.point

  let same_size (a : Drawing.size) (b : Drawing.size) =
    Float.equal a.width b.width
    && Float.equal a.height b.height
    && Float.equal a.em b.em

  let whole ~width ~height : Drawing.rect =
    { left = 0.; top = 0.; right = width; bottom = height }

  type place = { top : float; height : float; share : float }

  let near a b = Float.compare (Float.abs (a -. b)) 1. <= 0

  let unmeasured width : Drawing.size =
    let em = Drawing.font_size () in
    let width = width *. em in
    {
      width;
      height = 0.;
      em;
      read = (fun ?height:_ _ -> None);
      seen = (fun () -> whole ~width ~height:0.);
    }

  let same_picture (file, kept) (file', kept') =
    String.equal file file' && Float.equal kept kept'

  let picture_key file kept = Int.to_string (Int.of_float kept) ^ ":" ^ file

  let paint ui (view : View.t) ?fit ~draw ?visible ?(on_press = fun _ -> ())
      ?on_release ?on_double_press ?on_hover ?on_pointer ?on_key ?on_focus
      ?on_scroll ?on_size ?tip ?on_put_down ?(on_carried = fun _ -> ()) () =
    let size, set_size =
      R.create_signal ~equals:(Option.equal same_size) None
    in
    let pictures = Hashtbl.create 8 in
    let last_read = Hashtbl.create 8 in
    let wanted = ref [] in
    let read, set_read = R.create_signal ~equals:Int.equal 0 in
    let same_part (a, b) (c, d) = Float.equal a c && Float.equal b d in
    let part, set_part =
      R.create_signal ~equals:(Option.equal same_part) None
    in
    let asking asked f (size : Drawing.size) =
      let before = !asked in
      asked := [];
      let read ?(height = 0.) file =
        let kept = Float.round height in
        ignore (R.get read : int);
        let has kept = Hashtbl.mem pictures (picture_key file kept) in
        let ask kept =
          asked := (file, kept) :: !asked;
          Hashtbl.find_opt pictures (picture_key file kept)
        in
        if has kept then (
          Hashtbl.replace last_read file kept;
          ask kept)
        else
          let unread =
            List.filter_map
              (fun (file', kept) ->
                if String.equal file file' && not (has kept) then Some kept
                else None)
              !wanted
          in
          ignore
            (ask
               (match unread with
               | first :: _ when not (List.exists (Float.equal kept) unread) ->
                   first
               | _ -> kept)
              : Drawing.picture option);
          match Hashtbl.find_opt last_read file with
          | Some last when has last -> ask last
          | Some _ | None -> None
      in
      let seen () =
        match R.get part with
        | Some (top, bottom) -> { (size.seen ()) with top; bottom }
        | None -> size.seen ()
      in
      let result = f { size with read; seen } in
      (before, result)
    in
    let by_fit = ref [] and by_drawing = ref [] in
    let want before asked =
      if not (List.equal same_picture before !asked) then
        let all =
          List.sort_uniq
            (fun (a, kept) (b, kept') ->
              match String.compare a b with
              | 0 -> Float.compare kept kept'
              | order -> order)
            (!by_fit @ !by_drawing)
        in
        if not (List.equal same_picture all !wanted) then (
          wanted := all;
          Hashtbl.filter_map_inplace
            (fun _ (picture : Drawing.picture) ->
              if List.exists (same_picture (picture.file, picture.kept)) all
              then Some picture
              else None)
            pictures;
          Ui.push ui (Set_pictures (view.id, all)))
    in
    let fit =
      Option.map
        (fun (width, height) ->
          R.create_memo
            ~equals:(fun (a, b) (c, d) -> Float.equal a c && Float.equal b d)
            (fun () ->
              let width = R.get width in
              match R.get size with
              | None -> (width, (R.get height) (unmeasured width))
              | Some size ->
                  let before, height = asking by_fit (R.get height) size in
                  want before by_fit;
                  (width, height)))
        fit
    in
    Option.iter
      (fun fit ->
        R.create_effect (fun () ->
            let width, height = R.get fit in
            Ui.push ui (Set_canvas_size (view.id, width, height))))
      fit;
    let kept, set_kept = R.create_signal ~equals:(fun _ _ -> false) None in
    R.create_effect (fun () ->
        Option.iter
          (fun (top, bottom) ->
            Ui.push ui (Canvas_scroll (view.id, top, bottom)))
          (R.get kept));
    let shown = ref None and kept_place = ref None in
    let place (size : Drawing.size) =
      match (!shown, fit) with
      | Some (top, bottom), Some fit
        when Float.compare top 0. > 0 && Float.compare size.height 0. > 0 ->
          let share =
            match !kept_place with
            | Some { top = top'; height; share }
              when near top top' && near size.height height ->
                share
            | Some _ | None -> top /. size.height
          in
          let height = snd (R.untrack (fun () -> R.get fit)) *. size.em in
          let top' = share *. height in
          kept_place := Some { top = top'; height; share };
          R.set set_part (Some (top', top' +. bottom -. top));
          Some (top', height)
      | _ -> None
    in
    let areas = ref [] and tips = ref [] in
    let area point =
      List.find_map
        (fun (rect, value) ->
          if Drawing.contains rect point then Some value else None)
        !areas
    in
    let held : Drawing.point option ref = ref None in
    let point what (at : Drawing.point) =
      Option.iter (fun f -> f what at) on_pointer
    in
    Ui.handle ui view.id
      (On_canvas
         (function
         | Sized (width, height, em) ->
             let sized : Drawing.size =
               {
                 width;
                 height;
                 em;
                 read = (fun ?height:_ _ -> None);
                 seen = (fun () -> whole ~width ~height);
               }
             in
             let before = R.untrack (fun () -> R.get size) in
             let changed = not (Option.equal same_size before (Some sized)) in
             let across =
               match before with
               | Some { width = width'; em = em'; _ } ->
                   not (Float.equal width width' && Float.equal em em')
               | None -> false
             in
             R.batch (fun () ->
                 R.set set_size (Some sized);
                 if across then R.set set_kept (place sized));
             if changed then Option.iter (fun f -> f sized) on_size
         | Pressed (x, y, presses) -> (
             match (area { x; y }, on_double_press) with
             | Some value, Some f when presses = 2 -> f value
             | Some value, _ -> on_press value
             | None, _ ->
                 held := Some { x; y };
                 point
                   (if presses = 2 then Double_pressed else Pressed)
                   { x; y })
         | Pressed_secondary (x, y) -> point Secondary_pressed { x; y }
         | Read (file, kept, width, height) ->
             if List.exists (same_picture (file, kept)) !wanted then (
               Hashtbl.replace pictures (picture_key file kept)
                 { Drawing.file; kept; width; height };
               Hashtbl.replace last_read file kept;
               R.update set_read succ)
         | Seen (top, bottom) ->
             shown := Some (top, bottom);
             R.set set_part (Some (top, bottom))
         | Moved (x, y) when Option.is_some !held ->
             held := Some { x; y };
             point Dragged { x; y }
         | Moved (x, y) -> Option.iter (fun f -> f (area { x; y })) on_hover
         | Let_go ->
             Option.iter (point Released) !held;
             held := None;
             Option.iter (fun f -> f ()) on_release
         | Left_it -> Option.iter (fun f -> f None) on_hover
         | Put_down (x, y) ->
             Option.iter (fun f -> f ({ x; y } : Drawing.point)) on_put_down
         | Carried (x, y) -> on_carried (Over { x; y })
         | Taken (x, y) -> on_carried (Taken { x; y })
         | Carried_off -> on_carried Away
         | Key k -> Option.iter (fun f -> f k) on_key
         | Focused focused -> Option.iter (fun f -> f focused) on_focus
         | Scrolled (x, y, by) ->
             point (Scrolled by) { x; y };
             Option.iter (fun f -> f by) on_scroll));
    let kept = ref Ids.empty in
    R.create_effect (fun () ->
        Option.iter
          (fun size ->
            let before, drawing = asking by_drawing (R.get draw) size in
            want before by_drawing;
            let drawn =
              List.fold_left
                (fun drawn (part : _ Drawing.t) ->
                  match part with
                  | Area (rect, value) -> (rect, value) :: drawn
                  | Shape _ -> drawn)
                [] drawing
            in
            Ui.once_shown ui (fun () -> areas := drawn);
            Option.iter
              (fun tip ->
                let said =
                  List.map (fun (rect, value) -> (rect, tip value)) drawn
                in
                let same (rect, text) (rect', text') =
                  Drawing.same_rect rect rect' && String.equal text text'
                in
                if not (List.equal same said !tips) then (
                  tips := said;
                  Ui.push ui (Set_tips (view.id, said))))
              tip;
            keep_pictures ui view kept
              (List.fold_left
                 (fun used (part : _ Drawing.t) ->
                   match part with
                   | Shape (Pixels (picture, _)) ->
                       Ids.add picture.id picture used
                   | Shape
                       ( Fill _ | Stroke _ | Text _ | Field _ | Button _
                       | Image _ | Icon _ | Gradient _ | Tab_row _ )
                   | Area _ ->
                       used)
                 Ids.empty drawing);
            Ui.push ui
              (Set_drawing
                 ( view.id,
                   List.filter_map
                     (fun (part : _ Drawing.t) ->
                       match part with
                       | Shape shape -> Some shape
                       | Area _ -> None)
                     drawing )))
          (R.get size));
    Option.iter
      (fun visible ->
        let last = ref (None, None) in
        R.create_effect (fun () ->
            let size = R.get size in
            let rect = Option.bind size (R.get visible) in
            let size', rect' = !last in
            last := (size, rect);
            let resized =
              Option.is_some size' && not (Option.equal same_size size size')
            in
            if not (resized || Option.equal Drawing.same_rect rect rect') then
              Option.iter
                (fun ({ top; bottom; _ } : Drawing.rect) ->
                  Ui.push ui (Canvas_scroll (view.id, top, bottom)))
                rect))
      visible

  let make ~width ~height ?(grows = fixed Wide) ~draw ?enabled ?visible
      ?on_press ?on_release ?on_double_press ?on_hover ?on_pointer ?on_key
      ?on_focus ?on_scroll ?on_size ?tip ?carries ?on_put_down ?on_carried () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id ->
          Canvas_create
            ( id,
              {
                keys = Option.is_some on_key;
                hovers = Option.is_some on_hover;
                scrolls = Option.is_some on_scroll;
                wider =
                  (match once grows with Fixed -> false | Wide | Both -> true);
                taller =
                  (match once grows with Fixed | Wide -> false | Both -> true);
                points = Option.is_some on_pointer;
                takes = Option.is_some on_carried;
              } ))
    in
    bind_enabled ui view enabled;
    paint ui view ~fit:(width, height) ~draw ?visible ?on_press ?on_release
      ?on_double_press ?on_hover ?on_pointer ?on_key ?on_focus ?on_scroll
      ?on_size ?tip ?on_put_down ?on_carried ();
    Option.iter
      (fun carries ->
        let carried =
          R.create_memo ~equals:(Option.equal Drawing.same_rect) (fun () ->
              R.get carries)
        in
        R.create_effect (fun () ->
            Option.iter
              (fun ({ left; top; right; bottom } : Drawing.rect) ->
                Ui.push ui (Carry (view.id, left, top, right, bottom)))
              (R.get carried)))
      carries;
    view

  let picture ~width ~height drawing =
    if not (Float.compare width 0. > 0 && Float.compare height 0. > 0) then
      invalid_arg "Guitype.Canvas.picture: no size";
    let shapes =
      List.filter_map
        (fun (part : _ Drawing.t) ->
          match part with Shape shape -> Some shape | Area _ -> None)
        drawing
    in
    let width, height, pixels =
      Eio_unix.run_in_systhread (fun () -> Toolkit.picture width height shapes)
    in
    Picture.make ~width ~height pixels
end

let wrapped ?bold ~size ~within text =
  let fits line =
    Float.compare (Drawing.text_width ?bold ~size line) within <= 0
  in
  let rec pieces word =
    let length = String.length word in
    let rec fitting upto =
      if upto >= length then length
      else
        let next =
          upto + Uchar.utf_decode_length (String.get_utf_8_uchar word upto)
        in
        if upto > 0 && not (fits (String.sub word 0 next)) then upto
        else fitting next
    in
    let upto = if fits word then length else fitting 0 in
    if upto >= length then [ word ]
    else String.sub word 0 upto :: pieces (String.sub word upto (length - upto))
  in
  let rec fill lines line = function
    | [] -> List.rev (line :: lines)
    | word :: rest ->
        let longer = line ^ " " ^ word in
        if fits longer then fill lines longer rest
        else fill (line :: lines) word rest
  in
  let paragraph text =
    match
      String.split_on_char ' ' (String.trim text)
      |> List.filter (fun word -> not (String.equal word ""))
      |> List.concat_map pieces
    with
    | [] -> [ "" ]
    | word :: rest -> fill [] word rest
  in
  match String.trim text with
  | "" -> []
  | text -> List.concat_map paragraph (String.split_on_char '\n' text)

module Empty = struct
  let make ?(document = fixed false) ~title ~hint () =
    let back : Drawing.color = if once document then Document else Panel in
    let text : Drawing.color =
      if once document then Document_text else Panel_text
    in
    let muted = Drawing.muted ~on:back text in
    let draw ({ width; height; em; _ } : Drawing.size) =
      let within = Float.max em (width -. (2. *. em)) in
      let big = em *. 1.3 and gap = em *. 0.6 in
      let titles = wrapped ~bold:true ~size:big ~within (R.get title) in
      let hints = wrapped ~size:em ~within (R.get hint) in
      let of_title = Drawing.font_height ~bold:true ~size:big ()
      and of_hint = Drawing.font_height ~size:em () in
      let step (font : Drawing.font_height) =
        Float.ceil (font.ascent +. font.descent)
      in
      let tall font lines = Float.of_int (List.length lines) *. step font in
      let above = tall of_title titles +. gap in
      let top = (height -. above -. tall of_hint hints) /. 2. in
      let written ?bold ~size (font : Drawing.font_height) top =
        let first = top +. font.ascent -. (font.capitals /. 2.) in
        List.mapi (fun i line ->
            Drawing.text ~align:Center ?bold ~within muted ~size
              { x = width /. 2.; y = first +. (Float.of_int i *. step font) }
              line)
      in
      Drawing.fill back
        (Drawing.rounded
           { left = 0.; top = 0.; right = width; bottom = height })
      :: (written ~bold:true ~size:big of_title top titles
         @ written ~size:em of_hint (top +. above) hints)
    in
    Canvas.make ~width:(Const 20.)
      ~height:(Const (fun _ -> 6.))
      ~grows:(fixed Canvas.Both)
      ~draw:(Derived (fun () -> draw))
      ()
end

module Search_field = struct
  let make ?(hint = fixed "") ?(size = fixed 1.) ?(border = fixed true)
      ?(background = fixed Drawing.Document)
      ?(color = fixed Drawing.Document_text)
      ?(hint_color = fixed (Drawing.Mixed (Document_text, Document, 0.55)))
      ?before ?after ~text ~on_change ?on_key ?(on_press = ignore) () =
    component @@ fun () ->
    let ui = Ui.current () in
    let held = Option.map (fun view -> (once view : View.t).id) in
    let view =
      control ui (fun id ->
          Search_field_create
            ( id,
              once hint,
              once size,
              once border,
              Option.is_some on_key,
              held before,
              held after ))
    in
    Ui.push ui
      (Set_field_colors (view.id, once background, once color, once hint_color));
    Ui.handle ui view.id
      (On_query
         ( on_change,
           function
           | Key key -> Option.iter (fun f -> f key) on_key
           | Pressed _ -> on_press ()
           | Sized _ | Pressed_secondary _ | Moved _ | Focused _ | Scrolled _
           | Read _ | Seen _ | Left_it | Let_go | Carried _ | Taken _
           | Put_down _ | Carried_off ->
               () ));
    R.create_effect (fun () -> Ui.push ui (Set_text (view.id, R.get text)));
    view
end

module Tools = struct
  type 'a tool = {
    value : 'a;
    tip : string;
    draw : 'area. Drawing.rect -> 'area Drawing.t list;
  }

  let after = 0.5

  let places ~width ~apart groups =
    let _, tools, ends =
      List.fold_left
        (fun (x, tools, ends) group ->
          let x, tools =
            List.fold_left
              (fun (x, tools) tool -> (x +. width tool, (x, tool) :: tools))
              (x, tools) group
          in
          (x +. apart, tools, x :: ends))
        (0., [], []) groups
    in
    (List.rev tools, match ends with [] -> [] | _last :: ends -> ends)

  let make ~tools ?(labelled = fixed false) ?(size = fixed 2.1) ?picture
      ?(apart = fixed 0.9) ~lit ~on_press () =
    component @@ fun () ->
    let labelled = once labelled in
    let side = Float.max 0. (once size) and apart = Float.max 0. (once apart) in
    let picture =
      match picture with
      | Some picture -> Float.min side (Float.max 0. (once picture))
      | None -> side *. 1.3 /. 2.1
    in
    let wide tool =
      if not labelled then side
      else
        let em = Drawing.font_size () in
        side +. (Drawing.text_width ~size:em tool.tip /. em) +. after
    in
    let tools, ends = places ~width:wide ~apart (once tools) in
    let width =
      List.fold_left
        (fun widest (x, tool) -> Float.max widest (x +. wide tool))
        0. tools
    in
    let hovered, set_hovered =
      R.create_signal ~equals:(Option.equal Int.equal) None
    in
    let draw ({ em; height; _ } : Drawing.size) =
      let lit = R.get lit and hovered = R.get hovered in
      let tool i (x, (tool : _ tool)) =
        let left = Float.round (x *. em) in
        let edge = Float.round (side *. em) in
        let right = Float.round ((x +. wide tool) *. em) in
        let frame : Drawing.rect = { left; top = 0.; right; bottom = height } in
        let drawn =
          Float.min height
            (edge -. (2. *. Float.round ((side -. picture) /. 2. *. em)))
        in
        let in_ = Float.round ((edge -. drawn) /. 2.) in
        let down = Float.round ((height -. drawn) /. 2.) in
        let inner : Drawing.rect =
          {
            left = left +. in_;
            top = down;
            right = left +. in_ +. drawn;
            bottom = down +. drawn;
          }
        in
        (if lit tool.value then [ Drawing.button ~pressed:true frame ]
         else if Option.equal Int.equal hovered (Some i) then
           [ Drawing.button frame ]
         else [])
        @ tool.draw inner
        @ (if labelled then
             [
               Drawing.text Panel_text ~size:em
                 { x = left +. edge -. (0.1 *. em); y = height /. 2. }
                 tool.tip;
             ]
           else [])
        @ [ Drawing.area frame i ]
      in
      let line x =
        let x = Float.round ((x +. (apart /. 2.)) *. em) in
        Drawing.fill
          (Mixed (Panel, Panel_text, 0.25))
          (Drawing.rounded
             {
               left = x;
               top = em *. 0.3;
               right = x +. 1.;
               bottom = height -. (em *. 0.3);
             })
      in
      List.map line ends @ List.concat (List.mapi tool tools)
    in
    Canvas.make ~width:(Const width)
      ~height:(Const (fun _ -> side))
      ~grows:(fixed Canvas.Fixed)
      ~draw:(Derived (fun () -> draw))
      ~on_press:(fun i ->
        Option.iter
          (fun (_x, tool) -> on_press tool.value)
          (List.nth_opt tools i))
      ~on_hover:(R.set set_hovered)
      ~tip:(fun i ->
        match List.nth_opt tools i with
        | Some (_x, tool) when not labelled -> tool.tip
        | Some _ | None -> "")
      ()
end

module Time_field = struct
  type time = { hour : int; minute : int }
  type target = Part of int | Arrow

  let height = System.field_height
  let border = System.field_border
  let pad em = Float.round (em *. 0.3)
  let arrow_width em = Float.ceil (em *. 1.1)

  let longest ~em clock times =
    List.fold_left
      (fun ((most, _) as best) minutes ->
        let width =
          Drawing.text_width ~size:em (fst (Time_edit.written clock minutes))
        in
        if Float.compare width most > 0 then (width, minutes) else best)
      (0., 0) times

  let width clock em =
    let _, minute = longest ~em clock (List.init 60 Fun.id) in
    let written, _ =
      longest ~em clock (List.init 24 (fun hour -> (hour * 60) + minute))
    in
    Float.ceil written +. (2. *. border ()) +. (2. *. pad em) +. arrow_width em

  let draw ~text ~parts ~(edit : Time_edit.t) ~focused ~enabled
      ({ width; height; em; _ } : Drawing.size) =
    let border = border () in
    let back : Drawing.color =
      if enabled then Document else Mixed (Document, Panel, 0.5)
    in
    let ink : Drawing.color =
      if enabled then Document_text else Mixed (Document_text, back, 0.55)
    in
    let x byte =
      border +. pad em +. Drawing.text_width ~size:em (String.sub text 0 byte)
    in
    let write color byte text =
      Drawing.text color ~size:em { x = x byte; y = height /. 2. } text
    in
    let chosen =
      match List.nth_opt parts edit.at with
      | Some (_, start, stop) when focused && enabled ->
          let frame : Drawing.rect =
            {
              left = Float.round (x start) -. 1.;
              top = border +. 1.;
              right = Float.round (x stop) +. 1.;
              bottom = height -. border -. 1.;
            }
          in
          [
            Drawing.fill Selected (Drawing.rounded frame);
            write Selected_text start (String.sub text start (stop - start));
          ]
      | Some _ | None -> []
    in
    let whole left : Drawing.rect =
      { left; top = 0.; right = width; bottom = height }
    in
    let arrow = whole (width -. border -. arrow_width em) in
    let center = Float.round ((arrow.left +. width -. border) /. 2.) in
    let middle = Float.round (height /. 2.) in
    let half = em *. 0.32 and tall = em *. 0.2 in
    [ Drawing.field ~focused ~enabled back (whole 0.); write ink 0 text ]
    @ chosen
    @ [
        Drawing.fill
          (Mixed (ink, back, 0.51))
          (Drawing.polygon
             [
               { x = center -. half; y = middle -. tall };
               { x = center +. half; y = middle -. tall };
               { x = center; y = middle +. tall };
             ]);
      ]
    @ List.mapi
        (fun i (_, start, _) ->
          Drawing.area (whole (if i = 0 then 0. else x start)) (Part i))
        parts
    @ [ Drawing.area arrow Arrow ]

  let menu_every = 30
  let menu_rows = 12

  let make ?(enabled = R.Const true) ?(clock = R.Const Locale.System) ~time
      ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let given () =
      let { hour; minute } = R.get time in
      (hour * 60) + minute
    in
    let edit, set_edit = R.create_signal (Time_edit.make (given ())) in
    let focused, set_focused = R.create_signal ~equals:Bool.equal false in
    R.create_effect (fun () ->
        let minutes = given () in
        R.update set_edit (fun edit ->
            if edit.minutes = minutes then edit else Time_edit.set edit minutes));
    let written =
      R.create_memo (fun () ->
          Time_edit.written (R.get clock) (R.get edit).minutes)
    in
    let parts () = List.map (fun (part, _, _) -> part) (snd (R.get written)) in
    let change f =
      let before = R.get edit in
      let after : Time_edit.t = f before in
      R.set set_edit after;
      if after.minutes <> before.minutes then
        on_change { hour = after.minutes / 60; minute = after.minutes mod 60 }
    in
    let picked = Ui.fresh ui in
    Ui.handle ui picked
      (On_select
         (fun index ->
           change (fun edit -> Time_edit.set edit (index * menu_every))));
    let draw size =
      let text, parts = R.get written in
      draw ~text ~parts ~edit:(R.get edit) ~focused:(R.get focused)
        ~enabled:(R.get enabled) size
    in
    let on_key (key : Key.t) =
      let parts = parts () in
      match key with
      | Up -> change (fun edit -> Time_edit.step ~parts edit 1)
      | Down -> change (fun edit -> Time_edit.step ~parts edit (-1))
      | Page_up -> change (fun edit -> Time_edit.page ~parts edit 1)
      | Page_down -> change (fun edit -> Time_edit.page ~parts edit (-1))
      | Left -> change (fun edit -> Time_edit.go ~parts edit (edit.at - 1))
      | Right -> change (fun edit -> Time_edit.go ~parts edit (edit.at + 1))
      | Home -> change (fun edit -> Time_edit.go ~parts edit 0)
      | End ->
          change (fun edit -> Time_edit.go ~parts edit (List.length parts - 1))
      | Backspace | Delete ->
          change (fun edit -> Time_edit.go ~parts edit edit.at)
      | Char c -> change (fun edit -> Time_edit.typed ~parts edit c)
      | Enter | Escape | Command _ -> ()
    in
    let field = height () in
    let view = ref None in
    let open_menu (view : View.t) =
      let times =
        List.init (Time_edit.day / menu_every) (fun i ->
            fst (Time_edit.written (R.get clock) (i * menu_every)))
      in
      let { Time_edit.minutes; _ } = R.get edit in
      let marked =
        if minutes mod menu_every = 0 then minutes / menu_every else -1
      in
      Ui.push ui (Menu_show (view.id, picked, menu_rows, times, marked))
    in
    let canvas =
      Canvas.make
        ~width:
          (Derived
             (fun () ->
               let em = Drawing.font_size () in
               width (R.get clock) em /. em))
        ~height:(Const (fun _ -> field))
        ~grows:(Const Fixed) ~draw:(Const draw) ~enabled ~on_key
        ~on_press:(function
          | Part at ->
              change (fun edit -> Time_edit.go ~parts:(parts ()) edit at)
          | Arrow -> Option.iter open_menu !view)
        ~on_focus:(fun focus ->
          if focus then
            change (fun edit -> Time_edit.go ~parts:(parts ()) edit 0);
          R.set set_focused focus)
        ~on_scroll:(fun by ->
          change (fun edit ->
              Time_edit.step ~parts:(parts ()) edit
                (if Float.compare by 0. < 0 then 1 else -1)))
        ()
    in
    view := Some canvas;
    canvas
end

module Pages = struct
  let make ~shown ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Pages_create id) in
    insert_all ui view children;
    R.create_effect (fun () -> Ui.push ui (Set_page (view.id, R.get shown)));
    view
end

module Tabs = struct
  type tab = { title : string; margin : Native.spacing; view : View.t }

  module Tab = struct
    let make ~title ?(margin = fixed Default) ~children () =
      component @@ fun () ->
      {
        title = once title;
        margin = native_spacing (once margin);
        view = one (Ui.current ()) children;
      }
  end

  let make ~selected ~on_select ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Tabs_create id) in
    let answered, answer = R.create_signal ~equals:(fun () () -> false) () in
    Ui.handle ui view.id
      (On_select
         (fun index ->
           on_select index;
           R.set answer ()));
    List.iter
      (fun tab ->
        let tab = once tab in
        Ui.push ui (Add_tab (view.id, tab.title, tab.view.id, tab.margin)))
      children;
    R.create_effect (fun () ->
        R.get answered;
        Ui.push ui (Set_page (view.id, R.get selected)));
    view
end

module Scroll = struct
  let make ?(document = fixed true) ?margin ?(border = fixed true)
      ?(fitted = fixed false) ?(follow = fixed false) ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let margin : spacing =
      match margin with
      | Some margin -> once margin
      | None -> if once document then No_spacing else Window_spacing
    in
    let view =
      control ui (fun id ->
          Scroll_create
            ( id,
              once document,
              native_spacing margin,
              once border,
              once fitted,
              once follow ))
    in
    let content = one ui children in
    Ui.push ui (Insert (view.id, 0, content.id));
    view
end

module Sidebar = struct
  type 'a line =
    | Heading of string
    | Entry of { icon : Icon.source; text : string; value : 'a }
    | Text of { text : string; value : 'a }

  let same (a : Native.side_line) (b : Native.side_line) =
    match (a, b) with
    | Side_heading a, Side_heading b -> String.equal a b
    | Side_entry (kind_a, icon_a, a), Side_entry (kind_b, icon_b, b) ->
        Icon.same_kind kind_a kind_b
        && String.equal icon_a icon_b && String.equal a b
    | (Side_heading _ | Side_entry _), _ -> false

  let native : _ line -> Native.side_line = function
    | Heading text -> Side_heading text
    | Entry { icon; text; value = _ } ->
        let kind, source = Icon.native icon in
        Side_entry (kind, source, text)
    | Text { text; value = _ } -> Side_entry (Icon_none, "", text)

  let list ~field ?(resizable = fixed false) ~lines ~selected ~on_select
      ?on_menu () =
    component @@ fun () ->
    let ui = Ui.current () in
    let menu = match on_menu with Some _ -> Ui.fresh ui | None -> -1 in
    let view =
      control ui (fun id -> List_create (id, field, menu, once resizable))
    in
    let is_selected = function
      | Heading _ -> false
      | Entry { value; _ } | Text { value; _ } -> R.get selected value
    in
    let at, select =
      list_of ui view ~items:lines ~equal:same ~native
        ~push:(fun lines -> Set_items (view.id, lines))
        ~select:(Some is_selected)
    in
    Ui.handle ui view.id
      (select (function
        | Some (Entry { value; _ } | Text { value; _ }) -> on_select value
        | Some (Heading _) | None -> ()));
    Option.iter
      (fun on_menu ->
        Ui.handle ui menu
          (On_select
             (fun index ->
               match at index with
               | Some (Entry { value; _ } | Text { value; _ }) -> on_menu value
               | Some (Heading _) | None -> ())))
      on_menu;
    view

  type short = { sign : Sign.t; tip : string; on_click : unit -> unit }

  (* As wide as the folded sidebar lets it be, and as tall. *)
  let short_button { sign; tip; on_click } =
    let pressed, set_pressed = R.create_signal ~equals:Bool.equal false in
    let over, set_over = R.create_signal ~equals:Bool.equal false in
    let draw ({ width; height; _ } as size : Drawing.size) =
      let whole : Drawing.rect =
        { left = 0.; top = 0.; right = width; bottom = height }
      in
      [
        Drawing.button ~pressed:(R.get pressed && R.get over) whole;
        Sign.centred sign Panel_text size;
        Drawing.area whole ();
      ]
    in
    Canvas.make ~width:(Const 1.6)
      ~height:
        (Const
           (fun ({ em; width; _ } : Drawing.size) ->
             Float.max 1.6 (width /. em)))
      ~draw:(Const draw)
      ~on_press:(fun () ->
        R.set set_over true;
        R.set set_pressed true)
      ~on_hover:(fun area -> R.set set_over (Option.is_some area))
      ~on_release:(fun () ->
        let act = R.untrack (fun () -> R.get pressed && R.get over) in
        R.set set_pressed false;
        if act then on_click ())
      ~tip:(fun () -> tip)
      ()

  let make ?(resizable = fixed false) ~lines ~selected ~on_select ?on_menu ?foot
      ?folded_foot () =
    if Option.is_some foot && not (once resizable) then
      invalid_arg "Guitype.Sidebar.make: a foot without resizable";
    if Option.is_some folded_foot && Option.is_none foot then
      invalid_arg "Guitype.Sidebar.make: a folded foot without a foot";
    component @@ fun () ->
    let view =
      list ~field:false ~resizable ~lines ~selected ~on_select ?on_menu ()
    in
    let hold index (held : View.t) =
      Ui.push (Ui.current ()) (Insert (view.id, index, held.id))
    in
    Option.iter (fun foot -> hold 0 (once foot)) foot;
    Option.iter (fun short -> hold 1 (short_button (once short))) folded_foot;
    view
end

module List_view = struct
  let make ~lines ~selected ~on_select ?on_menu () =
    Sidebar.list ~field:true ~lines ~selected ~on_select ?on_menu ()
end

module Separator = struct
  let make ?(label = fixed "") () =
    component @@ fun () ->
    control (Ui.current ()) (fun id -> Separator_create (id, once label))
end

module Glue = struct
  let make () =
    component @@ fun () -> control (Ui.current ()) (fun id -> Glue_create id)
end

module Frame = struct
  type length =
    | Exactly of float
    | At_least of float
    | At_most of float
    | Between of float * float
    | Fill

  type align = Drawing.align = Left | Center | Right
  type valign = Top | Middle | Bottom

  let unset = -1.

  let limits length =
    let ems = Float.max 0. in
    match length with
    | Exactly length -> (ems length, ems length)
    | At_least least -> (ems least, unset)
    | At_most most -> (unset, ems most)
    | Between (least, most) -> (ems least, Float.max (ems least) (ems most))
    | Fill -> (unset, Float.infinity)

  let across : align -> Native.align = function
    | Left -> Start
    | Center -> Middle
    | Right -> Finish

  let down : valign -> Native.align = function
    | Top -> Start
    | Middle -> Middle
    | Bottom -> Finish

  let over own native inner =
    match own with
    | Some own ->
        fun () ->
          ignore (inner () : _ option);
          Some (native (R.get own))
    | None -> inner

  let make ?width ?height ?align ?valign ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let frame (view : View.t) =
      let inner = view.frame in
      let frame : View.frame =
        {
          width = over width limits inner.width;
          height = over height limits inner.height;
          align = over align across inner.align;
          valign = over valign down inner.valign;
        }
      in
      R.create_effect (fun () ->
          let length kept = Option.value (kept ()) ~default:(unset, unset) in
          let place kept = Option.value (kept ()) ~default:Native.Unaligned in
          let least_width, most_width = length frame.width in
          let least_height, most_height = length frame.height in
          Ui.push ui
            (Set_frame
               ( view.id,
                 least_width,
                 most_width,
                 least_height,
                 most_height,
                 place frame.align,
                 place frame.valign )));
      { view with frame }
    in
    match children with
    | [ (R.Derived _ as child) ] ->
        let slot = group ui ~vertical:true No_spacing in
        R.create_effect (fun () -> show ui slot 0 (frame (R.get child)));
        frame slot
    | children -> frame (one ui children)
end

let lay_out ~create ?(spacing = fixed Default) ?(margin = fixed No_spacing)
    ?margin_left ?margin_top ?margin_right ?margin_bottom children =
  component @@ fun () ->
  let ui = Ui.current () in
  let view = control ui (create (native_spacing (once spacing))) in
  let side own = native_spacing (once (Option.value own ~default:margin)) in
  Ui.push ui
    (Set_margin
       ( view.id,
         side margin_left,
         side margin_top,
         side margin_right,
         side margin_bottom ));
  insert_all ui view children;
  view

module Split = struct
  let make ?(vertical = fixed false) ?(weights = fixed []) ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id -> Split_create (id, once vertical, once weights))
    in
    insert_all ui view children;
    view
end

module Row = struct
  let make ?spacing ?margin ?margin_left ?margin_top ?margin_right
      ?margin_bottom ~children () =
    lay_out
      ~create:(fun spacing id -> Group_create (id, false, spacing))
      ?spacing ?margin ?margin_left ?margin_top ?margin_right ?margin_bottom
      children
end

module Column = struct
  let make ?spacing ?margin ?margin_left ?margin_top ?margin_right
      ?margin_bottom ~children () =
    lay_out
      ~create:(fun spacing id -> Group_create (id, true, spacing))
      ?spacing ?margin ?margin_left ?margin_top ?margin_right ?margin_bottom
      children
end

module Wrap = struct
  let make ?spacing ?margin ?margin_left ?margin_top ?margin_right
      ?margin_bottom ~children () =
    lay_out
      ~create:(fun spacing id -> Wrap_create (id, spacing))
      ?spacing ?margin ?margin_left ?margin_top ?margin_right ?margin_bottom
      children
end

module Backdrop = struct
  let make ~draw ?on_press ?on_pointer ?on_key ?on_size ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let keys = Option.is_some on_key in
    let points = Option.is_some on_press || Option.is_some on_pointer in
    let view =
      control ui (fun id ->
          Backdrop_create
            ( id,
              {
                keys;
                hovers = false;
                scrolls = false;
                wider = true;
                taller = true;
                points;
                takes = false;
              } ))
    in
    Canvas.paint ui view ~draw ?on_press ?on_pointer ?on_key ?on_size ();
    Ui.push ui (Insert (view.id, 0, (one ui children : View.t).id));
    view
end

module Tinted = struct
  let make ~panel ~panel_text ~document ~document_text ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id ->
          Tinted_create
            (id, once panel, once panel_text, once document, once document_text))
    in
    insert_all ui view children;
    view
end

module Search = struct
  let make ?(hint = fixed "Search") ~text ~on_change ?on_key () =
    Frame.make ~width:(Const (Frame.Exactly 16.)) ~valign:(Const Frame.Middle)
      ~children:
        [ Const (Text_field.create ~search:hint ~text ~on_change ?on_key ()) ]
      ()
end

module Search_panel = struct
  type picture =
    | Icon of Icon.source
    | Drawn of { draw : 'area. Drawing.rect -> 'area Drawing.t list }

  type 'a item = {
    picture : picture;
    name : string;
    detail : string;
    note : string;
    group : string;
    value : 'a;
  }

  let item ?(detail = "") ?(note = "") ?(group = "") ~picture ~name value =
    { picture; name; detail; note; group; value }

  type 'a content = Items of 'a item list | Body of (unit -> View.t)
  type 'a row = Heading of string | Item of int * 'a item | Note of string
  type selected_end = Nothing | Arrow | Picture of picture
  type 'a under = Closed | Listed | Holding of (unit -> View.t)

  let rows ~note items =
    let row group (i, item) =
      ( item.group,
        if String.equal item.group "" || String.equal item.group group then
          [ Item (i, item) ]
        else [ Heading item.group; Item (i, item) ] )
    in
    let (_ : string), rows =
      List.fold_left_map row "" (List.mapi (fun i item -> (i, item)) items)
    in
    List.concat rows @ if String.equal note "" then [] else [ Note note ]

  type place = Notch | Inside

  type style = {
    query_size : float;
    name_size : float;
    detail_size : float;
    heading_size : float;
    query_picture : float;
    item_picture : float;
    end_picture : float;
    field_height : float;
    item_height : float;
    plain_height : float;
    heading_height : float;
    footer_height : float;
    padding : float;
    gap : float;
    apart : float;
    frame : float;
    corner : float;
    leading : float;
    ring_width : float;
    ring_corner : float;
    ring : Drawing.color;
    selected_fill : Drawing.color option;
    selected_text : Drawing.color;
    selected_muted : Drawing.color;
    selected_bold : bool;
    item_text : Drawing.color;
    muted : Drawing.color;
    heading : Drawing.color;
    heading_bold : bool;
    footer : Drawing.color;
    sheet : Drawing.color;
    around : Drawing.color;
    typed : Drawing.color;
    hint : Drawing.color;
    outline : Drawing.color option;
    outline_width : float;
    panel_outline : Drawing.color option;
    panel_outline_width : float;
    divider : Drawing.color option;
    divider_width : float;
    under_picture : Drawing.color;
    under_picture_size : float;
    under_picture_corner : float;
    cross : Drawing.color;
    cross_over : Drawing.color;
    cross_size : float;
    under_cross : Drawing.color;
    under_cross_size : float;
    under_cross_corner : float;
    picture_at : place;
  }

  let normal =
    {
      query_size = 1.5;
      name_size = 1.1;
      detail_size = 0.9;
      heading_size = 0.85;
      query_picture = 8. /. 3.;
      item_picture = 7. /. 3.;
      end_picture = 1.;
      field_height = 11. /. 3.;
      item_height = 10. /. 3.;
      plain_height = 3.;
      heading_height = 2.;
      footer_height = 8. /. 3.;
      padding = 1.;
      gap = 1. /. 3.;
      apart = 4. /. 3.;
      frame = 1. /. 3.;
      corner = 0.5;
      leading = 0.125;
      ring_width = 0.125;
      ring_corner = 1. /. 3.;
      ring = Link;
      selected_fill = None;
      selected_text = Document_text;
      muted = Drawing.muted ~on:Document Document_text;
      heading = Mixed (Document_text, Panel, 0.5);
      footer = Drawing.muted ~on:Panel Panel_text;
      sheet = Document;
      around = Panel;
      typed = Document_text;
      hint = Mixed (Document_text, Document, 0.55);
      item_text = Document_text;
      selected_muted = Drawing.muted ~on:Document Document_text;
      selected_bold = true;
      heading_bold = true;
      outline = Some (Mixed (Panel, Panel_text, 0.38));
      outline_width = 1. /. 12.;
      panel_outline = Some (Mixed (Panel, Panel_text, 0.38));
      panel_outline_width = 1. /. 12.;
      divider = Some Panel;
      divider_width = 1. /. 12.;
      under_picture = Mixed (Panel, Panel_text, 0.12);
      under_picture_size = 11. /. 3.;
      under_picture_corner = 1. /. 3.;
      cross = Drawing.muted ~on:Document Document_text;
      cross_over = Document_text;
      cross_size = 0.8;
      under_cross = Mixed (Document, Document_text, 0.3);
      under_cross_size = 4. /. 3.;
      under_cross_corner = 0.25;
      picture_at = Notch;
    }

  let compact =
    {
      normal with
      query_size = 1.;
      name_size = 1.;
      detail_size = 0.85;
      query_picture = 5. /. 3.;
      item_picture = 5. /. 3.;
      field_height = 7. /. 3.;
      item_height = 3.;
      plain_height = 7. /. 3.;
      padding = 2. /. 3.;
      leading = 1. /. 12.;
      under_picture_size = 7. /. 3.;
    }

  type layout = {
    em : float;
    style : style;
    query_size : float;
    name_size : float;
    detail_size : float;
    query_picture : float;
    item_picture : float;
    end_picture : float;
    field_height : float;
    item_height : float;
    plain_height : float;
    padding : float;
    gap : float;
    apart : float;
    frame : float;
    corner : float;
    outline : float;
    panel_outline : float;
    divider : float;
    column : float;
    lines_apart : float;
    smaller : float;
  }

  let layout (style : style) em =
    let pixels ems = Float.round (Float.max 0. ems *. em) in
    let name_size = style.name_size *. em
    and detail_size = style.detail_size *. em
    and query_size = style.query_size *. em
    and query_picture = pixels style.query_picture
    and item_picture = pixels style.item_picture
    and gap = pixels style.gap
    and frame = pixels style.frame in
    let drawn color width =
      if Option.is_some color then Float.max 1. (pixels width) else 0.
    in
    let outline = drawn style.outline style.outline_width in
    let line size =
      let ({ ascent; descent; _ } : Drawing.font_height) =
        Drawing.font_height ~size ()
      in
      Float.ceil (ascent +. descent)
    in
    let name = Drawing.font_height ~size:name_size ()
    and detail = Drawing.font_height ~size:detail_size () in
    let lines_apart =
      Float.round
        ((name.capitals /. 2.) +. name.descent +. (style.leading *. em)
       +. detail.ascent -. (detail.capitals /. 2.))
    in
    let plain = Float.max item_picture (line name_size) in
    {
      em;
      style;
      query_size;
      name_size;
      detail_size;
      query_picture;
      item_picture;
      end_picture = pixels style.end_picture;
      field_height =
        Float.max
          (pixels style.field_height)
          (line query_size +. (2. *. Float.ceil outline));
      item_height =
        Float.max (pixels style.item_height)
          (Float.max plain
             (lines_apart
             +. Float.ceil ((line name_size +. line detail_size) /. 2.)));
      plain_height = Float.max (pixels style.plain_height) plain;
      padding = pixels style.padding;
      gap;
      apart = pixels style.apart;
      frame;
      corner = pixels style.corner;
      outline;
      panel_outline = drawn style.panel_outline style.panel_outline_width;
      divider = drawn style.divider style.divider_width;
      column =
        Float.max item_picture
          (match style.picture_at with
          | Inside -> query_picture
          | Notch -> query_picture -. frame -. gap);
      lines_apart;
      smaller = (name.capitals -. detail.capitals) /. 2.;
    }

  let margin layout = layout.gap +. layout.padding
  let field_left layout = margin layout +. layout.column
  let text_at layout = field_left layout +. layout.padding
  let outer_corner layout = layout.corner +. layout.frame

  let item_picture_at layout =
    layout.padding +. Float.round ((layout.column -. layout.item_picture) /. 2.)

  let picture_size ?(style = normal) em = (layout style em).item_picture
  let picture_left ?(style = normal) em = item_picture_at (layout style em)

  let text_left ?(style = normal) em =
    let layout = layout style em in
    text_at layout -. layout.gap

  let text_right ?(style = normal) em = (layout style em).padding

  let radius ?(style = normal) () =
    outer_corner (layout style (Drawing.font_size ()))

  let row_height layout = function
    | Heading _ -> Float.round (layout.style.heading_height *. layout.em)
    | Item (_, { detail = ""; _ }) -> layout.plain_height
    | Item _ | Note _ -> layout.item_height

  let draw_picture picture frame =
    match picture with
    | Icon source -> [ Drawing.icon source frame ]
    | Drawn { draw } -> draw frame

  let centred size ~x ~y : Drawing.rect =
    let left = Float.round (x -. (size /. 2.))
    and top = Float.round (y -. (size /. 2.)) in
    { left; top; right = left +. size; bottom = top +. size }

  let end_width layout = function
    | Nothing -> 0.
    | Arrow -> Float.round (layout.end_picture *. 4. /. 3.)
    | Picture _ -> layout.end_picture

  let draw_end ~layout ~right ~middle color shown =
    let size = layout.end_picture in
    let left = right -. end_width layout shown in
    match shown with
    | Nothing -> []
    | Picture picture ->
        draw_picture picture (centred size ~x:(right -. (size /. 2.)) ~y:middle)
    | Arrow ->
        [
          Sign.draw Enter color
            {
              left;
              top = middle -. (size *. 2. /. 3.);
              right;
              bottom = middle +. (size *. 2. /. 3.);
            };
        ]

  let key_of i = Key.name (Command (Char (Char.chr (Char.code '1' + i))))

  let ends_width ~layout ~numbered ~selected_end =
    Float.max
      (end_width layout selected_end)
      (if numbered then
         Float.ceil (Drawing.text_width ~size:layout.detail_size (key_of 8))
       else 0.)

  let draw_item ~layout ~numbered ~selected_end ~cut ~selected
      ({ left; top; right; bottom } as frame : Drawing.rect) i item =
    let { em; style; name_size; detail_size; item_picture; apart; smaller; _ } =
      layout
    in
    let center = (top +. bottom) /. 2. in
    let color, muted =
      if selected then (style.selected_text, style.selected_muted)
      else (style.item_text, style.muted)
    in
    let picture_left = left +. item_picture_at layout in
    let text_left = left +. text_at layout -. layout.gap in
    let edge = right -. layout.padding in
    let shown_end = if selected then selected_end else Nothing in
    let writes_key =
      match shown_end with
      | Nothing -> numbered && i < 9
      | Arrow | Picture _ -> false
    in
    let ends = ends_width ~layout ~numbered ~selected_end in
    let written ~right y text =
      Drawing.text ~align:Right muted ~size:detail_size { x = right; y } text
    in
    let has_detail = not (String.equal item.detail "") in
    let name_at =
      if has_detail then center -. ((layout.lines_apart -. smaller) /. 2.)
      else center
    in
    let detail_right =
      if Float.compare ends 0. > 0 then edge -. ends -. apart else edge
    in
    let has_note = not (String.equal item.note "") in
    let name_right =
      if has_note then
        detail_right -. Drawing.text_width ~size:detail_size item.note -. apart
      else detail_right
    in
    let within edge = Float.max 0. (edge -. text_left) in
    let ring_width = style.ring_width *. em in
    let ring inset =
      Drawing.rounded
        ~radius:(Float.round (style.ring_corner *. em))
        {
          left = left +. inset;
          top = top +. inset;
          right = right -. inset;
          bottom = bottom -. inset;
        }
    in
    List.concat
      [
        (match style.selected_fill with
        | Some fill when selected -> [ Drawing.fill fill (ring 0.) ]
        | Some _ | None -> []);
        (if selected && Float.compare ring_width 0. > 0 then
           [
             Drawing.stroke style.ring ~width:ring_width
               (ring (ring_width /. 2.));
           ]
         else []);
        draw_picture item.picture
          (centred item_picture
             ~x:(picture_left +. (item_picture /. 2.))
             ~y:center);
        [
          Drawing.text
            ~bold:(selected && style.selected_bold)
            ~within:(within name_right) color ~size:name_size
            { x = text_left; y = name_at }
            item.name;
        ];
        (if has_detail then
           [
             Drawing.text ~within:(within detail_right) ~cut muted
               ~size:detail_size
               { x = text_left; y = name_at +. layout.lines_apart }
               item.detail;
           ]
         else []);
        (if has_note then
           [ written ~right:detail_right (name_at +. smaller) item.note ]
         else []);
        (if writes_key then [ written ~right:edge center (key_of i) ] else []);
        draw_end ~layout ~right:edge ~middle:center muted shown_end;
        [ Drawing.area frame item.value ];
      ]

  let draw_rows ~layout ~rows ~selected ~numbered ~selected_end ~cut
      ({ width; em; _ } : Drawing.size) =
    let layout = layout em in
    let { style; padding; _ } = layout in
    let text_left = text_at layout -. layout.gap in
    let draw_row top row =
      let bottom = top +. row_height layout row in
      ( bottom,
        match row with
        | Heading text ->
            [
              Drawing.text ~bold:style.heading_bold style.heading
                ~size:(em *. style.heading_size)
                { x = padding; y = (top +. bottom) /. 2. }
                text;
            ]
        | Note text ->
            [
              Drawing.text
                ~within:(Float.max 0. (width -. text_left -. padding))
                style.muted ~size:layout.name_size
                { x = text_left; y = (top +. bottom) /. 2. }
                text;
            ]
        | Item (i, item) ->
            draw_item ~layout ~numbered ~selected_end ~cut
              ~selected:(Option.equal Int.equal selected (Some i))
              { left = 0.; top; right = width; bottom }
              i item )
    in
    let (_ : float), drawn = List.fold_left_map draw_row 0. rows in
    List.concat drawn

  let rows_height layout rows =
    List.fold_left (fun height row -> height +. row_height layout row) 0. rows

  let reach ~layout ~rows ~selected ({ width; em; _ } : Drawing.size) =
    let layout = layout em in
    let rec find ~heading top = function
      | [] -> None
      | row :: rest -> (
          let bottom = top +. row_height layout row in
          match row with
          | Item (i, _) when Option.equal Int.equal selected (Some i) ->
              let top = Option.value heading ~default:top in
              Some ({ left = 0.; top; right = width; bottom } : Drawing.rect)
          | Heading _ -> find ~heading:(Some top) bottom rest
          | Item _ | Note _ -> find ~heading:None bottom rest)
    in
    find ~heading:None 0. rows

  let draw_sheet ~layout ~has_notch ~is_open ~step
      ({ left; top; right; bottom } : Drawing.rect) =
    let at x y : Drawing.point = { x; y } in
    let radius = layout.corner in
    let hair = layout.outline /. 2. in
    let line_at = step -. (layout.divider /. 2.) in
    let field_left =
      left +. (if has_notch then field_left layout else 0.) +. hair
    and step = step -. hair in
    let left = left +. hair and top = top +. hair in
    let right = right -. hair and bottom = bottom -. hair in
    let shape =
      Drawing.polygon ~radius
        (at field_left top :: at right top
        ::
        (match (is_open, has_notch) with
        | false, _ -> [ at right step; at field_left step ]
        | true, false -> [ at right bottom; at left bottom ]
        | true, true ->
            [
              at right bottom; at left bottom; at left step; at field_left step;
            ]))
    in
    let line_left = if has_notch then field_left -. radius else left in
    List.concat
      [
        [ Drawing.fill layout.style.sheet shape ];
        (match layout.style.divider with
        | Some color when is_open ->
            [
              Drawing.stroke color ~width:layout.divider
                [ Move_to (at line_left line_at); Line_to (at right line_at) ];
            ]
        | Some _ | None -> []);
        (match layout.style.outline with
        | Some color -> [ Drawing.stroke color ~width:layout.outline shape ]
        | None -> []);
      ]

  let draw_frame ~layout ({ width; height; em; _ } : Drawing.size) =
    let layout = layout em in
    let within inset =
      Drawing.rounded
        ~radius:(outer_corner layout -. inset)
        {
          left = inset;
          top = inset;
          right = width -. inset;
          bottom = height -. inset;
        }
    in
    Drawing.fill layout.style.around (within 0.)
    ::
    (match layout.style.panel_outline with
    | Some color ->
        [
          Drawing.stroke color ~width:layout.panel_outline
            (within (layout.panel_outline /. 2.));
        ]
    | None -> [])

  let footer_height layout =
    Float.round (layout.style.footer_height *. layout.em)

  let draw_footer ~layout said ({ em; width; height; _ } : Drawing.size) =
    let layout = layout em in
    let y = height /. 2. and size = layout.detail_size in
    let color = layout.style.footer in
    let words (says, key) =
      Option.fold key ~none:says ~some:(fun key -> says ^ "  " ^ Key.name key)
    in
    match said with
    | [] -> []
    | first :: rest ->
        [
          Drawing.text ~align:Right color ~size
            { x = width -. margin layout; y }
            (words first);
          Drawing.text color ~size
            { x = margin layout; y }
            (String.concat "    " (List.map words rest));
        ]

  let same_under a b =
    match (a, b) with
    | Closed, Closed | Listed, Listed -> true
    | Holding a, Holding b -> (
        ((a == b)
         [@litany.allow
           "suspicious-physical-equality: a function has no other equality"]))
    | (Closed | Listed | Holding _), _ -> false

  type 'a results = {
    rows : 'a row list R.accessor;
    has_items : bool R.accessor;
    selected : int option R.accessor;
    choose : 'a -> unit;
    on_key : Key.t -> unit;
  }

  let results ~query ~items ~note ~same ~numbered ~on_open ~on_alternate
      ~on_unfold ~on_enter ~on_select =
    let found = R.create_memo items in
    let items () = Option.value (R.get found) ~default:[] in
    let rows =
      R.create_memo (fun () ->
          match R.get found with
          | Some items -> rows ~note:(R.get note) items
          | None -> [])
    in
    let chosen, choose = R.create_signal None in
    let has_items =
      R.create_memo ~equals:Bool.equal (fun () ->
          not (List.is_empty (items ())))
    in
    R.create_effect (fun () ->
        ignore (R.get query : string);
        ignore (R.get has_items : bool);
        R.set choose None);
    let selected =
      R.create_memo ~equals:(Option.equal Int.equal) (fun () ->
          let items = items () in
          let place is = List.find_index (fun item -> is item.value) items in
          let first = if List.is_empty items then None else Some 0 in
          match R.get chosen with
          | None -> first
          | Some value -> (
              match place (( == ) value) with
              | Some i -> Some i
              | None -> (
                  match place (same value) with
                  | Some i -> Some i
                  | None -> first)))
    in
    let value_at i =
      Option.map (fun item -> item.value) (List.nth_opt (items ()) i)
    in
    Option.iter
      (fun on_select ->
        let value =
          R.create_memo ~equals:(Option.equal same) (fun () ->
              Option.bind (R.get selected) value_at)
        in
        let told = ref (R.untrack (fun () -> R.get value)) in
        R.create_effect (fun () ->
            let value = R.get value in
            if not (Option.equal same !told value) then (
              told := value;
              R.untrack (fun () -> on_select value))))
      on_select;
    let choose value = R.set choose (Some value) in
    let go by =
      Option.iter
        (fun i ->
          let last = List.length (items ()) - 1 in
          let i = Int.max 0 (Int.min last (i + by)) in
          Option.iter choose (value_at i))
        (R.get selected)
    in
    let on_selected f = Option.iter f (Option.bind (R.get selected) value_at) in
    let on_key : Key.t -> unit = function
      | Up -> go (-1)
      | Down -> if R.get has_items then go 1 else on_unfold ()
      | Enter -> if R.get has_items then on_selected on_open else on_enter ()
      | Command Enter -> Option.iter on_selected on_alternate
      | Command (Char ('1' .. '9' as c)) when numbered ->
          Option.iter on_open (value_at (Char.code c - Char.code '1'))
      | Left | Right | Page_up | Page_down | Home | End | Escape | Backspace
      | Delete | Char _ | Command _ ->
          ()
    in
    { rows; has_items; selected; choose; on_key }

  let list ~layout ~results:{ rows; selected; choose; on_key; _ } ~numbered
      ~selected_end ~takes_keys ~cut ~on_open ~on_hover =
    Canvas.make ~width:(Const 8.)
      ~height:
        (Derived
           (fun () ->
             let rows = R.get rows in
             fun ({ em; _ } : Drawing.size) ->
               rows_height (layout em) rows /. em))
      ~draw:
        (Derived
           (fun () ->
             let draw =
               draw_rows ~layout ~rows:(R.get rows) ~selected:(R.get selected)
                 ~numbered ~selected_end ~cut
             in
             fun ({ width; height; em; _ } as size : Drawing.size) ->
               Drawing.fill (layout em).style.sheet
                 (Drawing.rounded
                    { left = 0.; top = 0.; right = width; bottom = height })
               :: draw size))
      ~visible:
        (Derived
           (fun () ->
             reach ~layout ~rows:(R.get rows) ~selected:(R.get selected)))
      ~on_press:(fun value ->
        choose value;
        on_open value)
      ?on_key:(if takes_keys then Some on_key else None)
      ?on_hover ()

  let scrolled ~layout ~rows ?most canvas =
    let scroll =
      Scroll.make ~fitted:(fixed true) ~children:[ Const canvas ] ()
    in
    match most with
    | None -> scroll
    | Some most ->
        let em = Drawing.font_size () in
        Frame.make
          ~height:
            (Derived
               (fun () ->
                 let whole = rows_height (layout em) (R.get rows) /. em in
                 Frame.Exactly
                   (Float.max (1. /. em) (Float.min (R.get most) whole))))
          ~children:[ Const scroll ] ()

  let query_at { frame; field_height; _ } = frame +. (field_height /. 2.)

  let has_notch layout picture =
    Option.is_some picture
    && match layout.style.picture_at with Notch -> true | Inside -> false

  let start ~sizes ~edge ~height ~above ~picture ~on_picture ~picture_tip =
    let { em; frame; query_picture; style; _ } = sizes in
    let width = edge +. field_left sizes in
    let presses = Option.is_some on_picture in
    let is_over, set_over = R.create_signal false in
    let draw () =
      let x, y =
        match style.picture_at with
        | Inside -> (width -. (sizes.column /. 2.), query_at sizes -. above)
        | Notch ->
            ( (width -. frame +. edge) /. 2.,
              query_at sizes -. (frame /. 4.) -. above )
      in
      let room =
        let nearest =
          List.fold_left Float.min x [ y; width -. x; height -. y ]
        in
        Float.min (Float.round (style.under_picture_size *. em)) (2. *. nearest)
      in
      List.concat
        [
          (if presses && R.get is_over then
             [
               Drawing.fill style.under_picture
                 (Drawing.rounded
                    ~radius:(Float.round (style.under_picture_corner *. em))
                    (centred room ~x ~y));
             ]
           else []);
          draw_picture (R.get picture) (centred query_picture ~x ~y);
          (if presses then
             [
               Drawing.area
                 { left = 0.; top = 0.; right = width; bottom = height }
                 ();
             ]
           else []);
        ]
    in
    Canvas.make
      ~width:(Const (width /. em))
      ~height:(Const (fun (_ : Drawing.size) -> height /. em))
      ~grows:(Const Canvas.Fixed)
      ~draw:
        (Derived
           (fun () ->
             let drawn = draw () in
             fun (_ : Drawing.size) -> drawn))
      ?on_press:on_picture
      ~on_hover:(fun over -> R.set set_over (Option.is_some over))
      ?tip:(if presses then Some (fun () -> R.get picture_tip) else None)
      ()

  let cross ~sizes ~edge ~height ~y ~query ~on_clear =
    let { em; style; _ } = sizes in
    let size = Float.round (style.cross_size *. em) in
    let around = 2. *. Float.round (style.under_cross_size *. em /. 2.) in
    let is_over, set_over = R.create_signal ~equals:Bool.equal false in
    let width = size +. sizes.padding +. margin sizes +. edge in
    let x = width -. edge -. margin sizes -. (size /. 2.) in
    let draw () =
      let is_over = R.get is_over in
      if String.equal (R.get query) "" then []
      else
        (if is_over then
           [
             Drawing.fill style.under_cross
               (Drawing.rounded
                  ~radius:(Float.round (style.under_cross_corner *. em))
                  (centred around ~x ~y));
           ]
         else [])
        @ [
            Sign.draw Cross
              (if is_over then style.cross_over else style.cross)
              (centred size ~x ~y);
            Drawing.area
              { left = 0.; top = 0.; right = width; bottom = height }
              ();
          ]
    in
    Canvas.make
      ~width:(Const (width /. em))
      ~height:(Const (fun (_ : Drawing.size) -> height /. em))
      ~grows:(Const Canvas.Fixed)
      ~draw:
        (Derived
           (fun () ->
             let drawn = draw () in
             fun (_ : Drawing.size) -> drawn))
      ~on_press:on_clear
      ~on_hover:(fun over -> R.set set_over (Option.is_some over))
      ()

  let head ~sizes ~edge ~height ~above ~picture ~on_picture ~picture_tip ~query
      ~on_clear ~field =
    let { em; field_height; padding; _ } = sizes in
    let y = query_at sizes -. above in
    let points points : spacing R.fixed = Const (Ems (points /. em)) in
    let tall = field_height -. (2. *. Float.ceil sizes.outline) in
    let held =
      Frame.make
        ~height:(Const (Frame.Exactly (tall /. em)))
        ~children:[ Const field ] ()
    in
    let start =
      Option.map
        (fun picture ->
          start ~sizes ~edge ~height ~above ~picture ~on_picture ~picture_tip)
        picture
    in
    let cross =
      Option.map
        (fun on_clear -> cross ~sizes ~edge ~height ~y ~query ~on_clear)
        on_clear
    in
    let typed =
      Column.make ~spacing:(fixed No_spacing)
        ~margin_top:(points (Float.max 0. (Float.round (y -. (tall /. 2.)))))
        ~margin_left:
          (points
             (if Option.is_some start then padding else edge +. margin sizes))
        ~margin_right:
          (points (if Option.is_some cross then 0. else edge +. margin sizes))
        ~children:[ Const held; Const (Glue.make ()) ]
        ()
    in
    let views = Option.to_list start @ (typed :: Option.to_list cross) in
    Frame.make
      ~height:(Const (Frame.Exactly (height /. em)))
      ~valign:(Const Frame.Top)
      ~children:
        [
          Const
            (Row.make ~spacing:(fixed No_spacing)
               ~children:(List.map (fun view -> R.Const view) views)
               ());
        ]
      ()

  let make ?(width = fixed 40.) ?(framed = fixed false) ?(style = fixed normal)
      ?picture ?on_picture ?(picture_tip = R.Const "") ?(hint = fixed "")
      ?before ?after ~query ~on_query ~content ~same ?(note = R.Const "")
      ?(detail_cut = fixed Drawing.End) ?(selected_end = fixed Arrow)
      ?list_height ?(numbered = fixed false) ?(footer = R.Const []) ~on_open
      ?on_alternate ?(on_enter = ignore) ?on_select ?on_hover
      ?(on_unfold = ignore) ?(on_press = ignore) ?on_clear () =
    component @@ fun () ->
    let ui = Ui.current () in
    let em = Drawing.font_size () in
    let layout = layout (once style) in
    let ({ gap; frame; field_height; query_size; _ } as sizes) = layout em in
    let has_notch = has_notch sizes picture in
    let points points : spacing R.fixed = Const (Ems (points /. em)) in
    let numbered = once numbered and cut = once detail_cut in
    let same = once same in
    let query = R.create_memo ~equals:String.equal (fun () -> R.get query) in
    let content = R.create_memo (fun () -> R.get content) in
    let ({ rows; has_items; on_key; _ } as results) =
      results ~query
        ~items:(fun () ->
          match R.get content with Items items -> Some items | Body _ -> None)
        ~note ~same ~numbered ~on_open ~on_alternate ~on_unfold ~on_enter
        ~on_select
    in
    let under =
      R.create_memo ~equals:same_under (fun () ->
          match R.get content with
          | Body view -> Holding view
          | Items _ -> if List.is_empty (R.get rows) then Closed else Listed)
    in
    let is_open () =
      match R.get under with Closed -> false | Listed | Holding _ -> true
    in
    let field =
      Search_field.make ~hint
        ~size:(fixed (query_size /. em))
        ~border:(fixed false) ~background:(fixed sizes.style.sheet)
        ~color:(fixed sizes.style.typed) ~hint_color:(fixed sizes.style.hint)
        ?before ?after ~text:query ~on_change:on_query ~on_key
        ~on_press:(fun () ->
          on_press ();
          if not (R.get has_items) then on_unfold ())
        ()
    in
    let head =
      head ~sizes ~edge:0. ~height:field_height ~above:frame ~picture
        ~on_picture ~picture_tip ~query ~on_clear ~field
    in
    let listed () =
      let canvas =
        list ~layout ~results ~numbered ~selected_end:(once selected_end)
          ~takes_keys:(numbered || Option.is_some on_alternate)
          ~cut ~on_open ~on_hover
      in
      scrolled ~layout ~rows ?most:list_height canvas
    in
    let holder = group ui ~vertical:true No_spacing in
    let hold make =
      R.untrack (fun () ->
          let view =
            Column.make ~spacing:(fixed No_spacing) ~margin_left:(points gap)
              ~margin_right:(points gap)
              ~margin_top:(points (Float.max 0. (gap -. sizes.divider)))
              ~margin_bottom:(points gap)
              ~children:[ Const (make ()) ]
              ()
          in
          show ui holder 0 view)
    in
    R.create_effect (fun () ->
        match R.get under with
        | Closed -> ()
        | Listed -> hold listed
        | Holding view -> hold view);
    let draw_shape ~is_open ({ width; height; em; _ } : Drawing.size) =
      draw_sheet ~layout:(layout em) ~has_notch ~is_open ~step:field_height
        { left = 0.; top = 0.; right = width; bottom = height }
    in
    let shape =
      Backdrop.make
        ~draw:(Derived (fun () -> draw_shape ~is_open:(is_open ())))
        ~children:
          [
            Const
              (Column.make ~spacing:(fixed No_spacing)
                 ~children:[ Const head; Const holder ]
                 ());
          ]
        ()
    in
    let said () =
      match R.get under with
      | Holding _ -> R.get footer
      | Listed when R.get has_items -> R.get footer
      | Listed | Closed -> []
    in
    let foot =
      Canvas.make ~width:(Const 8.)
        ~height:
          (Derived
             (fun () ->
               let height =
                 if List.is_empty (said ()) then frame else footer_height sizes
               in
               fun (_ : Drawing.size) -> height /. em))
        ~draw:(Derived (fun () -> draw_footer ~layout (said ())))
        ()
    in
    let around = points frame in
    let panel =
      Column.make ~spacing:(fixed No_spacing) ~margin_left:around
        ~margin_right:around ~margin_top:around
        ~children:[ Const shape; Const foot ]
        ()
    in
    let panel =
      if once framed then
        Backdrop.make
          ~draw:(Const (draw_frame ~layout))
          ~on_pointer:(fun _ _ -> ())
          ~children:[ Const panel ] ()
      else panel
    in
    let held =
      Frame.make
        ~width:(Const (Frame.Exactly (once width)))
        ~children:[ Const panel ] ()
    in
    { held with focused = field.id }
end

module Search_bar = struct
  module Panel = Search_panel

  let draw_sheet ~layout ~has_notch ~bar ~above ~bottom ~is_open
      ({ width; em; _ } : Drawing.size) =
    let sizes : Panel.layout = layout em in
    Panel.draw_sheet ~layout:sizes ~has_notch ~is_open
      ~step:(bar -. sizes.frame -. above)
      {
        left = sizes.frame;
        top = sizes.frame -. above;
        right = width -. sizes.frame;
        bottom;
      }

  let make ?height ?(style = fixed Panel.compact) ?picture ?on_picture
      ?(picture_tip = R.Const "") ?(hint = fixed "") ?before ?after ~query
      ~on_query ~items ~same ?(note = R.Const "")
      ?(detail_cut = fixed Drawing.End) ?(selected_end = fixed Panel.Arrow)
      ?list_height ~on_open ?(on_enter = ignore) ?on_select ?on_hover
      ?(on_unfold = ignore) ?on_press ?on_clear ~on_dismiss () =
    component @@ fun () ->
    let em = Drawing.font_size () in
    let style = once style in
    let ({ gap; frame; field_height; query_size; _ } : Panel.layout) =
      Panel.layout style em
    in
    let tall =
      match height with
      | None -> field_height +. (2. *. frame)
      | Some height -> Float.round (once height *. em)
    in
    let layout em =
      { (Panel.layout style em) with field_height = tall -. (2. *. frame) }
    in
    let sizes = layout em in
    let has_notch = Panel.has_notch sizes picture in
    let points points : spacing R.fixed = Const (Ems (points /. em)) in
    let query = R.create_memo ~equals:String.equal (fun () -> R.get query) in
    let results =
      Panel.results ~query
        ~items:(fun () -> Some (R.get items))
        ~note ~same:(once same) ~numbered:false ~on_open ~on_alternate:None
        ~on_unfold ~on_enter ~on_select
    in
    let is_open () = not (List.is_empty (R.get results.Panel.rows)) in
    let field =
      Search_field.make ~hint
        ~size:(fixed (query_size /. em))
        ~border:(fixed false) ~background:(fixed style.sheet)
        ~color:(fixed style.typed) ~hint_color:(fixed style.hint) ?before ?after
        ~text:query ~on_change:on_query ~on_key:results.on_key ?on_press ()
    in
    let head =
      Panel.head ~sizes ~edge:frame ~height:tall ~above:0. ~picture ~on_picture
        ~picture_tip ~query ~on_clear ~field
    in
    let draw_bar ~is_open size =
      draw_sheet ~layout ~has_notch ~bar:tall ~above:0.
        ~bottom:(tall +. sizes.corner +. sizes.outline)
        ~is_open size
    in
    let draw_under ({ width; height; _ } as size : Drawing.size) =
      Drawing.fill style.around
        (Drawing.rounded
           { left = 0.; top = 0.; right = width; bottom = height })
      :: draw_sheet ~layout ~has_notch ~bar:tall ~above:tall
           ~bottom:(height -. frame) ~is_open:true size
    in
    let bar =
      Backdrop.make
        ~draw:(Derived (fun () -> draw_bar ~is_open:(is_open ())))
        ~children:[ Const head ] ()
    in
    let around = points (frame +. gap) in
    Dropdown.make ~under:(Const bar)
      ~radius:(Const (Panel.outer_corner sizes))
      ~outline:(Const style.panel_outline)
      ~outline_width:(Const sizes.panel_outline)
      ~background:(Const style.around) ~shown:(Derived is_open) ~on_dismiss
      ~children:
        [
          Const
            (Backdrop.make ~draw:(Const draw_under)
               ~children:
                 [
                   Const
                     (Column.make ~spacing:(fixed No_spacing)
                        ~margin_left:around ~margin_right:around
                        ~margin_top:
                          (points
                             (Float.max 0. (gap -. frame -. sizes.divider)))
                        ~margin_bottom:around
                        ~children:
                          [
                            Const
                              (Panel.scrolled ~layout ~rows:results.rows
                                 ?most:list_height
                                 (Panel.list ~layout ~results ~numbered:false
                                    ~selected_end:(once selected_end)
                                    ~takes_keys:false ~cut:(once detail_cut)
                                    ~on_open ~on_hover));
                          ]
                        ());
                 ]
               ());
        ]
      ();
    { bar with focused = field.id }
end

module Show = struct
  let make ~when_ ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let holder = group ui ~vertical:true Default in
    let shown = R.create_memo (fun () -> R.get when_) in
    R.create_effect (fun () ->
        if R.get shown then
          R.untrack (fun () ->
              List.iteri
                (fun index make -> show ui holder index ((once make) ()))
                children));
    holder
end

module Match = struct
  let make ~value ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let holder = group ui ~vertical:true Default in
    let value = R.create_memo (fun () -> R.get value) in
    R.create_effect (fun () ->
        let value = R.get value in
        R.untrack (fun () ->
            List.iteri
              (fun index make -> show ui holder index ((once make) value))
              children));
    holder
end

module For = struct
  type layout =
    | Vertical
    | Horizontal
    | Grid of float
    | Bounded_grid of { width : float; most_columns : int }

  type 'a row = { set : 'a R.setter; view : View.t; dispose : unit -> unit }

  type 'a slot = {
    row : 'a row;
    mutable holds : string;
    mutable at : int option;
  }

  let[@tail_mod_cons] rec place ui (holder : View.t) rows index order = function
    | [] -> []
    | key :: keys ->
        let order =
          match order with
          | first :: rest when String.equal first key -> rest
          | _ ->
              (match Hashtbl.find_opt rows key with
              | Some row -> Ui.push ui (Insert (holder.id, index, row.view.id))
              | None -> ());
              List.filter (fun k -> not (String.equal k key)) order
        in
        key :: place ui holder rows (index + 1) order keys

  let keyed key items =
    let seen = Hashtbl.create (Array.length items) in
    Array.map
      (fun item ->
        let k = key item in
        if Hashtbl.mem seen k then
          invalid_arg ("Guitype.For: two items have the key " ^ k);
        Hashtbl.add seen k ();
        (k, item))
      items

  let as_seen_rows ui (holder : View.t) ~key ~few ~make_row each =
    let view, set_view =
      R.create_signal ~equals:(fun _ _ -> false) [ (0, few) ]
    in
    Ui.handle ui holder.id (On_in_view (fun parts -> R.set set_view parts));
    let each = R.create_memo (fun () -> R.get each) in
    let items =
      R.create_memo (fun () -> keyed key (Array.of_list (R.get each)))
    in
    let pool = ref [] and shown = ref None in
    R.on_cleanup (fun () ->
        List.iter (fun slot -> slot.row.dispose ()) !pool;
        pool := []);
    let make_slot child index (k, item) =
      let row =
        R.create_root (fun dispose ->
            let get, set = R.create_signal item in
            let (view : View.t) = make_row get in
            R.on_cleanup (fun () -> Ui.push ui (Take_out (holder.id, view.id)));
            { set; view; dispose })
      in
      Ui.push ui (Insert (holder.id, child, row.view.id));
      { row; holds = k; at = Some index }
    in
    R.create_effect (fun () ->
        let given = R.get each in
        let items = R.get items in
        let parts = R.get view in
        R.untrack (fun () ->
            let is_fresh =
              match !shown with Some before -> before != given | None -> true
            in
            shown := Some given;
            let total = Array.length items in
            let wanted = Hashtbl.create 64 in
            let indices =
              List.concat_map
                (fun (first, upto) ->
                  List.init
                    (Int.max 0 (Int.min total upto - first))
                    (fun i -> first + i))
                parts
            in
            List.iter
              (fun index -> Hashtbl.replace wanted (fst items.(index)) index)
              indices;
            List.iter
              (fun slot ->
                slot.at <- Hashtbl.find_opt wanted slot.holds;
                Option.iter
                  (fun index ->
                    Hashtbl.remove wanted slot.holds;
                    if is_fresh then R.set slot.row.set (snd items.(index)))
                  slot.at)
              !pool;
            let missing =
              List.filter
                (fun index -> Hashtbl.mem wanted (fst items.(index)))
                indices
            in
            let rec fill slots missing =
              match (slots, missing) with
              | _, [] -> []
              | [], missing -> missing
              | slot :: slots, index :: missing ->
                  let k, item = items.(index) in
                  slot.holds <- k;
                  slot.at <- Some index;
                  R.set slot.row.set item;
                  fill slots missing
            in
            let left =
              fill
                (List.filter (fun slot -> Option.is_none slot.at) !pool)
                missing
            in
            let children = List.length !pool in
            let made =
              List.mapi
                (fun i index -> make_slot (children + i) index items.(index))
                left
            in
            pool := !pool @ made;
            if is_fresh then (
              let kept, gone =
                List.partition (fun slot -> Option.is_some slot.at) !pool
              in
              pool := kept;
              List.iter (fun slot -> slot.row.dispose ()) gone);
            Ui.push ui
              (Grid_part
                 ( holder.id,
                   total,
                   List.map (fun slot -> slot.at) !pool,
                   is_fresh ))))

  let make ?(layout = fixed Vertical) ?(spacing = fixed Default)
      ?(as_seen = fixed false) ~key ~each ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let key = once key in
    let grid width =
      control ui (fun id ->
          Grid_create (id, width, native_spacing (once spacing)))
    in
    let holder =
      match once layout with
      | Vertical -> group ui ~vertical:true (once spacing)
      | Horizontal -> group ui ~vertical:false (once spacing)
      | Grid width -> grid width
      | Bounded_grid { width; most_columns } ->
          let grid = grid width in
          Ui.push ui (Grid_columns (grid.id, most_columns));
          grid
    in
    let makers = List.map once children in
    let make_row item =
      match makers with
      | [ make ] -> make item
      | makers ->
          let column = group ui ~vertical:true Default in
          List.iteri
            (fun index make ->
              let (view : View.t) = make item in
              Ui.push ui (Insert (column.id, index, view.id)))
            makers;
          column
    in
    let rows = Hashtbl.create 16 in
    let order = ref [] in
    R.on_cleanup (fun () ->
        Hashtbl.iter (fun _key row -> row.dispose ()) rows;
        Hashtbl.reset rows);
    let seen =
      match once layout with
      | Grid _ | Bounded_grid _ -> once as_seen
      | Vertical | Horizontal -> false
    in
    let few =
      match once layout with
      | Bounded_grid { most_columns; _ } -> most_columns
      | Grid _ | Vertical | Horizontal -> 1
    in
    if seen then as_seen_rows ui holder ~key ~few ~make_row each
    else
      R.create_effect (fun () ->
          let items = R.get each in
          R.untrack (fun () ->
              let wanted = Hashtbl.create 16 in
              let keys =
                List.map
                  (fun item ->
                    let k = key item in
                    if Hashtbl.mem wanted k then
                      invalid_arg ("Guitype.For: two items have the key " ^ k);
                    Hashtbl.add wanted k ();
                    (k, item))
                  items
              in
              let kept =
                List.filter
                  (fun k ->
                    Hashtbl.mem wanted k
                    ||
                    (Option.iter
                       (fun row -> row.dispose ())
                       (Hashtbl.find_opt rows k);
                     Hashtbl.remove rows k;
                     false))
                  !order
              in
              List.iter
                (fun (k, item) ->
                  match Hashtbl.find_opt rows k with
                  | Some row -> R.set row.set item
                  | None ->
                      Hashtbl.replace rows k
                        (R.create_root (fun dispose ->
                             let get, set = R.create_signal item in
                             let (view : View.t) = make_row get in
                             R.on_cleanup (fun () ->
                                 Ui.push ui (Take_out (holder.id, view.id)));
                             { set; view; dispose })))
                keys;
              order := place ui holder rows 0 kept (List.map fst keys)));
    holder
end

module Table = struct
  type column = { title : string; width : float }
  type 'a row = { cells : string list; value : 'a }

  let make ~columns ~rows ~selected ~on_select () =
    component @@ fun () ->
    let ui = Ui.current () in
    let columns = List.map (fun c -> (c.title, c.width)) (once columns) in
    let view = control ui (fun id -> Table_create (id, columns)) in
    let _, select =
      list_of ui view ~items:rows ~equal:(List.equal String.equal)
        ~native:(fun row -> row.cells)
        ~push:(fun rows -> Set_rows (view.id, rows))
        ~select:(Some (fun row -> R.get selected row.value))
    in
    Ui.handle ui view.id
      (select (fun row -> on_select (Option.map (fun row -> row.value) row)));
    view
end

module Tile = struct
  let make ?icon ?(icon_size = fixed 48.) ~on_click ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Item_create (id, true)) in
    Ui.handle ui view.id (On_click on_click);
    let text = group ui ~vertical:true No_spacing in
    insert_all ui text children;
    let content =
      match icon with
      | None -> text
      | Some source ->
          let row = group ui ~vertical:false Default in
          let icon = Icon.place ui (once icon_size) source in
          Ui.push ui (Insert (row.id, 0, icon.id));
          Ui.push ui (Insert (row.id, 1, text.id));
          row
    in
    Ui.push ui (Insert (view.id, 0, content.id));
    view

  module Name = struct
    let make ~children () =
      component @@ fun () ->
      label (Ui.current ()) ~font:Bold ~truncate:true children
  end

  module Text = struct
    let make ~children () =
      component @@ fun () ->
      label (Ui.current ()) ~font:Plain ~truncate:true children
  end
end

module Navigator = struct
  let make ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Toolbar_create id) in
    insert_all ui view children;
    view

  let arrow (sign : Native.arrow) ?enabled ~on_click () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Tool_button_create (id, sign)) in
    Ui.handle ui view.id (On_click on_click);
    bind_enabled ui view enabled;
    view

  module Back = struct
    let make = arrow Back
  end

  module Forward = struct
    let make = arrow Forward
  end

  module Up = struct
    let make = arrow Up
  end

  module Menu = struct
    let make () =
      component @@ fun () ->
      control (Ui.current ()) (fun id -> Menu_button_create id)
  end

  module Place = struct
    let make ~children () =
      component @@ fun () ->
      label (Ui.current ()) ~font:Bold ~truncate:true children
  end
end

module Icon_button = struct
  type progress = Ready | Turning of float | Filled of float

  let is_ready = function Ready -> true | Turning _ | Filled _ -> false

  let arc ({ x; y } : Drawing.point) ~radius ~start ~part : Drawing.path =
    let steps = Int.max 1 (Float.to_int (Float.ceil (part *. 48.))) in
    let at i : Drawing.point =
      let turn = start +. (part *. Float.of_int i /. Float.of_int steps) in
      let angle = turn *. 2. *. Float.pi in
      {
        x = x +. (radius *. Float.sin angle);
        y = y -. (radius *. Float.cos angle);
      }
    in
    List.init (steps + 1) (fun i : Drawing.step ->
        if i = 0 then Move_to (at i) else Line_to (at i))

  let default_side = 1.6

  let ring center ~side ~start ~part =
    let em = side /. default_side in
    let radius = em *. 0.46 and pen = em /. 6. in
    [
      Drawing.stroke
        (Faded (Document_text, 0.15))
        ~width:pen
        (Drawing.circle center ~radius);
      Drawing.stroke Link ~width:pen (arc center ~radius ~start ~part);
    ]

  let draw ~sign ~progress ~hovered
      ({ width; height; _ } as size : Drawing.size) =
    let center : Drawing.point = { x = width /. 2.; y = height /. 2. } in
    let side = Float.min width height in
    let disc () =
      Drawing.fill
        (Faded (Document_text, 0.1))
        (Drawing.circle center ~radius:(side /. 2.))
    in
    (match progress with
      | Turning turn -> ring center ~side ~start:turn ~part:0.25
      | Filled value ->
          ring center ~side ~start:0. ~part:(Float.max 0. (Float.min 1. value))
      | Ready ->
          if hovered then disc () :: sign ~hovered size else sign ~hovered size)
    @ [
        Drawing.area { left = 0.; top = 0.; right = width; bottom = height } ();
      ]

  let make ~sign ~tip ?(size = fixed default_side)
      ?(progress : progress R.accessor = Const Ready) ~on_click () =
    component @@ fun () ->
    let side = once size in
    let hovered, set_hovered = R.create_signal ~equals:Bool.equal false in
    let pressed = ref false in
    Canvas.make ~width:(Const side)
      ~height:(Const (fun _size -> side))
      ~grows:(Const Canvas.Fixed)
      ~draw:
        (Derived
           (fun () ->
             draw ~sign:(R.get sign) ~progress:(R.get progress)
               ~hovered:(R.get hovered)))
      ~on_press:(fun () ->
        R.set set_hovered true;
        pressed := true)
      ~on_hover:(fun over -> R.set set_hovered (Option.is_some over))
      ~on_release:(fun () ->
        let act = !pressed && R.get hovered && is_ready (R.get progress) in
        pressed := false;
        if act then on_click ())
      ~tip:(fun () -> R.get tip)
      ()
end

module More_button = struct
  let sign ~hovered:_ size = [ Sign.centred Dots Document_text size ]

  let make ?(tip : string R.accessor = Const "More")
      ?(marked : ('a -> bool) R.accessor = Const (fun _ -> false)) ~items
      ~on_choose () =
    let asked () =
      let marked, items = R.untrack (fun () -> (R.get marked, R.get items)) in
      Dialog.menu ~marked items
    in
    Icon_button.make ~sign:(Const sign) ~tip
      ~on_click:(fun () -> Option.iter on_choose (asked ()))
      ()
end

module Picture_viewer = struct
  type picture = {
    files : string list;
    shape : float option;
    width : float option;
    description : string;
  }

  type part = Shown | Turn of int | Unfold | Close

  let same_part a b =
    match (a, b) with
    | Shown, Shown | Unfold, Unfold | Close, Close -> true
    | Turn a, Turn b -> Int.equal a b
    | (Shown | Turn _ | Unfold | Close), _ -> false

  let usual_shape = 16. /. 10.
  let is_near a b = Float.compare (Float.abs ((a /. b) -. 1.)) 0.02 < 0
  let stage = Drawing.Rgb (Color.of_hex 0x1c1c1c)
  let ink = Drawing.Contrast stage
  let quiet = Drawing.muted ~on:stage ink
  let link = Drawing.Mixed (Link, ink, 0.5)

  type said = {
    lines : string list;
    shown : int;
    folds : bool;
    room : Drawing.rect;
    across : float;
    step : float;
    font : Drawing.font_height;
  }

  let say ({ width; height; em; _ } : Drawing.size) ~unfolded description =
    let room : Drawing.rect =
      {
        left = 5. *. em;
        top = 3.6 *. em;
        right = Float.max (6. *. em) (width -. (5. *. em));
        bottom = Float.max (4.6 *. em) (height -. (2. *. em));
      }
    in
    let across = Float.min (56. *. em) (room.right -. room.left) in
    let font = Drawing.font_height ~size:em () in
    let step = Float.ceil ((font.ascent +. font.descent) *. 1.15) in
    let within part =
      Int.max 1 (Float.to_int ((room.bottom -. room.top) *. part /. step))
    in
    let lines = wrapped ~size:em ~within:across description in
    let count = List.length lines and few = Int.min 3 (within 0.15) in
    let folds = count > few in
    let shown =
      if not folds then count
      else if unfolded then Int.min count (within 0.4)
      else few
    in
    { lines; shown; folds; room; across; step; font }

  let furthest { lines; shown; _ } = Int.max 0 (List.length lines - shown)

  let written said ~em ~top ~first ~hovered =
    let { lines; shown; folds; across; step; font; room } = said in
    let center = (room.left +. room.right) /. 2. in
    let wide =
      if folds then across
      else
        List.fold_left
          (fun wide line -> Float.max wide (Drawing.text_width ~size:em line))
          0. lines
    in
    let left = Float.round (center -. (wide /. 2.)) in
    let tall = Float.of_int shown *. step in
    let middle i =
      top +. (Float.of_int i *. step) +. font.ascent -. (font.capitals /. 2.)
    in
    let unfolded = Option.is_some first in
    let first = Int.min (furthest said) (Option.value first ~default:0) in
    let line i text =
      let cut = folds && (not unfolded) && i = shown - 1 in
      Drawing.text ~within:across ink ~size:em
        { x = left; y = middle i }
        (if cut then text ^ "…" else text)
    in
    let bar () =
      let count = Float.of_int (List.length lines) in
      let x = left +. across +. (0.8 *. em) in
      let along from upto : Drawing.path =
        [ Move_to { x; y = top +. from }; Line_to { x; y = top +. upto } ]
      in
      let at line = Float.of_int line /. count *. tall in
      let stroke part =
        Drawing.stroke ~ends:Round (Faded (ink, part)) ~width:(em /. 3.)
      in
      [
        stroke 0.15 (along 0. tall);
        stroke 0.5 (along (at first) (at (first + shown)));
      ]
    in
    let button () =
      let text = if unfolded then "Show less" else "Show more" in
      let y = top +. tall +. (1.2 *. em) in
      let half = Drawing.text_width ~size:em text /. 2. in
      let under = y +. (0.6 *. em) in
      let line : Drawing.path =
        [
          Move_to { x = center -. half; y = under };
          Line_to { x = center +. half; y = under };
        ]
      in
      (if hovered then [ Drawing.stroke link ~width:(em /. 12.) line ] else [])
      @ [
          Drawing.text ~align:Center link ~size:em { x = center; y } text;
          Drawing.area
            {
              left = center -. half -. em;
              top = y -. em;
              right = center +. half +. em;
              bottom = y +. em;
            }
            Unfold;
        ]
    in
    Drawing.area
      { left; top = top -. em; right = left +. wide; bottom = top +. tall }
      Shown
    :: List.mapi line
         (List.filteri (fun i _ -> i >= first && i < first + shown) lines)
    @ (if unfolded && furthest said > 0 then bar () else [])
    @ if folds then button () else []

  let around ({ x; y } : Drawing.point) half : Drawing.rect =
    { left = x -. half; top = y -. half; right = x +. half; bottom = y +. half }

  let button ~em ~hovered center part sign =
    (if hovered then
       [
         Drawing.fill
           (Faded (ink, 0.15))
           (Drawing.circle center ~radius:(1.65 *. em));
       ]
     else [])
    @ [ sign; Drawing.area (around center (1.65 *. em)) part ]

  let arrow ~em ~hovered ~enabled (center : Drawing.point) by =
    button ~em ~hovered:(hovered && enabled) center
      (if enabled then Turn by else Shown)
      (Sign.draw
         (if by < 0 then Chevron_left else Chevron_right)
         (Faded (ink, if enabled then 0.9 else 0.25))
         (around center em))

  let make ~pictures ~at ~on_turn ~on_dismiss () =
    component @@ fun () ->
    let beside by =
      let i = R.get at + by in
      if i < 0 then None else List.nth_opt (R.get pictures) i
    in
    let turn by = if Option.is_some (beside by) then on_turn (R.get at + by) in
    let unfolded, set_unfolded = R.create_signal None in
    let first () =
      Option.bind (R.get unfolded) (fun (i, first) ->
          if Int.equal i (R.get at) then Some first else None)
    in
    let unfold () =
      R.set set_unfolded
        (match first () with Some _ -> None | None -> Some (R.get at, 0))
    in
    let laid = ref None in
    let scroll by =
      match (first (), !laid, beside 0) with
      | Some first, Some size, Some { description; _ } ->
          let said = say size ~unfolded:true description in
          let last = furthest said in
          let first = Int.max 0 (Int.min last (Int.min last first + by said)) in
          R.set set_unfolded (Some (R.get at, first))
      | (Some _ | None), (Some _ | None), (Some _ | None) -> ()
    in
    let lines count _ = count and page part { shown; _ } = part * shown in
    let hovered, set_hovered =
      R.create_signal ~equals:(Option.equal same_part) None
    in
    let draw () =
      let first = first () in
      let current = beside 0 and near = List.filter_map beside [ 1; -1 ] in
      let before = Option.is_some (beside (-1))
      and after = Option.is_some (beside 1) in
      let is part =
        Option.fold (R.get hovered) ~none:false ~some:(same_part part)
      in
      let count =
        Printf.sprintf "%d of %d" (R.get at + 1) (List.length (R.get pictures))
      in
      fun ({ width; height; em; read; _ } as size : Drawing.size) ->
        let first_read { files; _ } =
          List.find_map (fun file -> read file) files
        in
        let show ({ shape; width = real; description; _ } as current) =
          let read = first_read current in
          let shape =
            match (read, shape) with
            | Some (picture : Drawing.picture), Some shape
              when is_near shape (picture.width /. picture.height) ->
                shape
            | Some picture, _ -> picture.width /. picture.height
            | None, Some shape -> shape
            | None, None -> usual_shape
          in
          let real = Option.value real ~default:Float.infinity in
          let said = say size ~unfolded:(Option.is_some first) description in
          let room = said.room in
          let below =
            if said.shown = 0 then 0.
            else
              em
              +. (Float.of_int said.shown *. said.step)
              +. if said.folds then 2. *. em else 0.
          in
          let most = room.bottom -. room.top -. below in
          let wide =
            Float.max 1.
              (Float.min real
                 (Float.min (room.right -. room.left) (most *. shape)))
          in
          let tall = Float.round (wide /. shape) and wide = Float.round wide in
          let left = Float.round ((width -. wide) /. 2.)
          and top = room.top +. Float.round ((most -. tall) /. 2.) in
          let frame : Drawing.rect =
            { left; top; right = left +. wide; bottom = top +. tall }
          in
          Option.fold read ~none:[] ~some:(fun picture ->
              [ Drawing.picture picture frame; Drawing.area frame Shown ])
          @
          if said.shown = 0 then []
          else
            written said ~em ~top:(frame.bottom +. em) ~first
              ~hovered:(is Unfold)
        in
        let shown = Option.fold current ~none:[] ~some:show in
        List.iter
          (fun picture -> ignore (first_read picture : Drawing.picture option))
          near;
        let bar = 2.2 *. em in
        let close : Drawing.point = { x = width -. (2.5 *. em); y = bar } in
        let side x : Drawing.point = { x; y = height /. 2. } in
        Drawing.fill stage
          (Drawing.rounded
             { left = 0.; top = 0.; right = width; bottom = height })
        :: shown
        @ button ~em ~hovered:(is Close) close Close
            (Sign.draw Cross ink (around close (0.65 *. em)))
        @
        if before || after then
          Drawing.text quiet ~size:em { x = 1.7 *. em; y = bar } count
          :: arrow ~em ~hovered:(is (Turn (-1))) ~enabled:before
               (side (2.5 *. em))
               (-1)
          @ arrow ~em ~hovered:(is (Turn 1)) ~enabled:after
              (side (width -. (2.5 *. em)))
              1
        else []
    in
    let view =
      Canvas.make ~width:(Const 24.)
        ~height:(Const (fun _size -> 16.))
        ~grows:(Const Canvas.Both) ~draw:(Derived draw)
        ~on_size:(fun size -> laid := Some size)
        ~on_hover:(R.set set_hovered)
        ~on_press:(function
          | Shown -> ()
          | Turn by -> turn by
          | Unfold -> unfold ()
          | Close -> on_dismiss ())
        ~on_pointer:(fun what _ ->
          match what with
          | Pressed | Double_pressed -> on_dismiss ()
          | Scrolled by ->
              scroll (lines (Float.to_int (Float.round (by *. 3.))))
          | Secondary_pressed | Dragged | Released -> ())
        ~on_key:(function
          | Left -> turn (-1)
          | Right | Char ' ' -> turn 1
          | Up -> scroll (lines (-1))
          | Down -> scroll (lines 1)
          | Page_up -> scroll (page (-1))
          | Page_down -> scroll (page 1)
          | Home | End | Enter | Escape | Backspace | Delete | Char _
          | Command _ ->
              ())
        ()
    in
    Palette.make ~margin:(fixed No_spacing) ~covering:(fixed stage)
      ~shown:(Const true) ~on_dismiss ~children:[ Const view ] ();
    View.focus view
end

module Gallery = struct
  let shape = 16. /. 10.
  let tallest_shape = 4. /. 3.
  let least_height = 9.
  let gap = 0.5

  type opened = { file : string; nth : int; shapes : (string * float) list }

  let nth files shapes i =
    Option.map
      (fun file ->
        let before = List.filteri (fun j _ -> j < i) files in
        let nth = List.length (List.filter (String.equal file) before) in
        { file; nth; shapes })
      (List.nth_opt files i)

  let place files { file; nth; _ } =
    let places =
      List.filter_map Fun.id
        (List.mapi
           (fun i other -> if String.equal file other then Some i else None)
           files)
    in
    let last = List.length places - 1 in
    if last < 0 then None else List.nth_opt places (Int.min nth last)

  let frames count ({ width; em; _ } : Drawing.size) =
    Drawing.grid ~width
      ~least:(em *. least_height *. shape)
      ~gap:(Float.round (em *. gap))
      ~shape count

  let bottom frames =
    List.fold_left
      (fun most ({ bottom; _ } : Drawing.rect) -> Float.max most bottom)
      0. frames

  let pixels_a_point = 2.

  let shown all ({ read; _ } as size : Drawing.size) =
    List.to_seq (frames (List.length all) size)
    |> Seq.zip (List.to_seq all)
    |> Seq.filter_map (fun (file, frame) ->
        Option.map (fun file -> (file, frame)) file)
    |> Seq.mapi (fun i (file, (frame : Drawing.rect)) ->
        let height =
          (frame.right -. frame.left) /. tallest_shape *. pixels_a_point
        in
        Option.map
          (fun picture -> (i, file, picture, frame))
          (read ~height file))
    |> Seq.filter_map Fun.id |> List.of_seq

  let make ~files:all () =
    component @@ fun () ->
    let files : string list R.accessor =
      Derived (fun () -> List.filter_map Fun.id (R.get all))
    in
    let opened, set_opened = R.create_signal None in
    let place () = Option.bind (R.get opened) (place (R.get files)) in
    let close () = R.set set_opened None in
    R.create_effect (fun () ->
        if Option.is_some (R.get opened) && Option.is_none (place ()) then
          close ());
    let pictures shapes () =
      List.map
        (fun file : Picture_viewer.picture ->
          {
            files = [ file ];
            shape = List.assoc_opt file shapes;
            width = None;
            description = "";
          })
        (R.get files)
    in
    Window.while_
      (Derived (fun () -> Option.is_some (R.get opened)))
      (fun () ->
        Option.iter
          (fun { shapes; _ } ->
            Picture_viewer.make
              ~pictures:(Derived (pictures shapes))
              ~at:(Derived (fun () -> Option.value (place ()) ~default:0))
              ~on_turn:(fun i -> R.set set_opened (nth (R.get files) shapes i))
              ~on_dismiss:close ())
          (R.get opened));
    let pressed = ref None and over = ref None in
    let draw size =
      let shown = shown (R.get all) size in
      let shapes =
        List.map
          (fun (_, file, (picture : Drawing.picture), _) ->
            (file, picture.width /. picture.height))
          shown
      in
      List.concat_map
        (fun (i, _, picture, frame) ->
          [ Drawing.picture picture frame; Drawing.area frame (i, shapes) ])
        shown
    in
    Canvas.make ~width:(Const 10.)
      ~height:
        (Const
           (fun size ->
             bottom (frames (List.length (R.get all)) size) /. size.em))
      ~draw:(Const draw)
      ~on_press:(fun on ->
        pressed := Some on;
        over := Some on)
      ~on_hover:(fun on -> over := on)
      ~on_release:(fun () ->
        (match (!pressed, !over) with
        | Some (on, shapes), Some (under, _) when Int.equal on under ->
            R.set set_opened (nth (R.get files) shapes on)
        | (Some _ | None), (Some _ | None) -> ());
        pressed := None)
      ()
end
