module R = Reactive

module View = struct
  type t = { id : Native.id; focused : Native.id }

  let of_id id = { id; focused = id }
  let focus (view : t) = Ui.push (Ui.current ()) (Focus view.focused)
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

let insert ui (holder : View.t) index (child : View.t R.accessor) =
  match child with
  | Const (view : View.t) -> Ui.push ui (Insert (holder.id, index, view.id))
  | Derived _ ->
      let slot = group ui ~vertical:true No_spacing in
      Ui.push ui (Insert (holder.id, index, slot.id));
      R.create_effect (fun () ->
          let (view : View.t) = R.get child in
          Ui.push ui (Insert (slot.id, 0, view.id)))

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
  R.create_effect (fun () ->
      let items = R.get items in
      Ui.once_shown ui (fun () -> on_screen := items);
      let index = Option.bind select (fun is -> List.find_index is items) in
      if Option.is_some select then
        Ui.push ui (Set_selected (view.id, Option.value index ~default:(-1))));
  fun index -> if index < 0 then None else List.nth_opt !on_screen index

let label ui ~font ?(alignment = Native.Left) ?(fill = true) ~truncate text =
  let view =
    control ui (fun id -> Label_create (id, font, alignment, truncate, fill))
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
      let at =
        list_of ui (View.of_id id) ~items:choices ~equal:String.equal
          ~native:fst
          ~push:(fun texts -> Set_choices (id, texts))
          ~select:(Some (fun (_text, choice) -> R.get chosen choice))
      in
      Ui.handle ui id
        (On_select
           (fun index ->
             Option.iter (fun (_text, choice) -> on_choose choice) (at index)));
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

  let make ?(size = fixed (0., 0.)) ?(margin = fixed Window_spacing) ?toolbar
      ?(shortcuts = fixed []) ?(menus = fixed []) ?(program_menu = fixed [])
      ?(resizable = fixed true) ?(document = fixed false) ?max_width ?max_height
      ?full_screen ?on_settings ?on_drop ~title ~on_close ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Option.iter (fun made -> made := id :: !made) ui.making;
    Ui.push ui
      (Window_create
         (id, native_spacing (once margin), once resizable, once document));
    Ui.handle ui id (On_close on_close);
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
      (once program_menu);
    Option.iter
      (fun bar ->
        let (bar : View.t) = once bar in
        Ui.push ui (Set_toolbar (id, bar.id)))
      toolbar;
    let width, height = once size in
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
  let make ?align ~children () =
    component @@ fun () ->
    label (Ui.current ()) ~font:Heading
      ~alignment:(aligned (Option.map once align))
      ~truncate:false children
end

module Title = struct
  let make ?align ~children () =
    component @@ fun () ->
    label (Ui.current ()) ~font:Title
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
             | Seen _ | Pressed_secondary _ | Left_it | Let_go ->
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

  let make ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Details_create id) in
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
    Ui.handle ui view.id (On_toggle on_toggle);
    R.create_effect (fun () ->
        Ui.push ui (Set_checked (view.id, R.get checked)));
    bind_text ui view children;
    bind_enabled ui view enabled;
    view
end

module Text_field = struct
  let make ?(label = fixed "") ?(hidden = fixed false) ?enabled ~text ~on_change
      () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id -> Text_field_create (id, once label, once hidden))
    in
    Ui.handle ui view.id (On_change on_change);
    bind_text ui view [ text ];
    bind_enabled ui view enabled;
    view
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
      ?(lines = fixed 4) () =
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
              Int.max 1 (once lines) ))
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
  let make ~choices ~chosen ~on_choose () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Choice_create id) in
    let at =
      list_of ui view ~items:choices ~equal:String.equal ~native:fst
        ~push:(fun texts -> Set_choices (view.id, texts))
        ~select:(Some (fun (_text, choice) -> R.get chosen choice))
    in
    Ui.handle ui view.id
      (On_select
         (fun index ->
           Option.iter (fun (_text, choice) -> on_choose choice) (at index)));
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

  let make ?(thumb = fixed Block) ?color ?(thickness = fixed 0.65) ?enabled
      ~value ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let triangle = match once thumb with Triangle -> true | Block -> false in
    let color =
      Option.fold color ~none:(-1) ~some:(fun color ->
          Color.packed (once color))
    in
    let view =
      control ui (fun id -> Slider_create (id, triangle, color, once thickness))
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

  let make ~state ~buttons ?(enabled = R.Const (fun (_ : button) -> true))
      ~on_press () =
    component @@ fun () ->
    let ui = Ui.current () in
    let row = group ui ~vertical:false No_spacing in
    let buttons = once buttons in
    let last = List.length buttons - 1 in
    List.iteri
      (fun index button ->
        let symbol : Native.media_symbol =
          match button with
          | Previous -> Skip_back
          | Play_pause -> Play_pause
          | Stop -> Stop_symbol
          | Next -> Skip_forward
        in
        let view =
          control ui (fun id ->
              Media_button_create (id, symbol, index = 0, index = last))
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
      ?(radius = fixed 0.) ~shown ~on_dismiss ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui
      (Palette_create (id, native_spacing (once margin), once top, once radius));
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

module Canvas = struct
  type growth = Fixed | Wide | Both

  type pointer =
    | Pressed
    | Double_pressed
    | Secondary_pressed
    | Dragged
    | Released
    | Scrolled of float

  let same_size (a : Drawing.size) (b : Drawing.size) =
    Float.equal a.width b.width
    && Float.equal a.height b.height
    && Float.equal a.em b.em

  let whole ~width ~height : Drawing.rect =
    { left = 0.; top = 0.; right = width; bottom = height }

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
      ?on_scroll ?on_size ?tip () =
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
        let ask kept =
          asked := (file, kept) :: !asked;
          Hashtbl.find_opt pictures (picture_key file kept)
        in
        let has kept = Hashtbl.mem pictures (picture_key file kept) in
        match (ask kept, Hashtbl.find_opt last_read file) with
        | None, Some last when has last -> ask last
        | picture, _ -> picture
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
    Option.iter
      (fun (width, height) ->
        let fit =
          R.create_memo
            ~equals:(fun (a, b) (c, d) -> Float.equal a c && Float.equal b d)
            (fun () ->
              let width = R.get width in
              match R.get size with
              | None -> (width, (R.get height) (unmeasured width))
              | Some size ->
                  let before, height = asking by_fit (R.get height) size in
                  want before by_fit;
                  (width, height))
        in
        R.create_effect (fun () ->
            let width, height = R.get fit in
            Ui.push ui (Set_canvas_size (view.id, width, height))))
      fit;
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
             let changed =
               not
                 (Option.equal same_size
                    (R.untrack (fun () -> R.get size))
                    (Some sized))
             in
             R.set set_size (Some sized);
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
         | Seen (top, bottom) -> R.set set_part (Some (top, bottom))
         | Moved (x, y) when Option.is_some !held ->
             held := Some { x; y };
             point Dragged { x; y }
         | Moved (x, y) -> Option.iter (fun f -> f (area { x; y })) on_hover
         | Let_go ->
             Option.iter (point Released) !held;
             held := None;
             Option.iter (fun f -> f ()) on_release
         | Left_it -> Option.iter (fun f -> f None) on_hover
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
        let shown =
          R.create_memo ~equals:(Option.equal Drawing.same_rect) (fun () ->
              Option.bind (R.get size) (R.get visible))
        in
        R.create_effect (fun () ->
            Option.iter
              (fun ({ top; bottom; _ } : Drawing.rect) ->
                Ui.push ui (Canvas_scroll (view.id, top, bottom)))
              (R.get shown)))
      visible

  let make ~width ~height ?(grows = fixed Wide) ~draw ?enabled ?visible
      ?on_press ?on_release ?on_double_press ?on_hover ?on_pointer ?on_key
      ?on_focus ?on_scroll ?on_size ?tip () =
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
              } ))
    in
    bind_enabled ui view enabled;
    paint ui view ~fit:(width, height) ~draw ?visible ?on_press ?on_release
      ?on_double_press ?on_hover ?on_pointer ?on_key ?on_focus ?on_scroll
      ?on_size ?tip ();
    view

  let picture ~width ~height drawing =
    if not (width > 0. && height > 0.) then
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

module Empty = struct
  let make ?(document = fixed false) ~title ~hint () =
    let back : Drawing.color = if once document then Document else Panel in
    let text : Drawing.color =
      if once document then Document_text else Panel_text
    in
    let muted : Drawing.color = Mixed (text, back, 0.4) in
    let wrapped ?bold ~size ~within text =
      let fits line = Drawing.text_width ?bold ~size line <= within in
      let rec fill lines line = function
        | [] -> List.rev (line :: lines)
        | word :: rest ->
            let longer = line ^ " " ^ word in
            if fits longer then fill lines longer rest
            else fill (line :: lines) word rest
      in
      match
        List.filter
          (fun word -> not (String.equal word ""))
          (String.split_on_char ' ' text)
      with
      | [] -> []
      | word :: rest -> fill [] word rest
    in
    let draw ({ width; height; em; _ } : Drawing.size) =
      let within = Float.max em (width -. (2. *. em)) in
      let big = em *. 1.3 in
      let big_step = big *. 1.3 and step = em *. 1.4 and gap = em *. 0.6 in
      let titles = wrapped ~bold:true ~size:big ~within (R.get title) in
      let hints = wrapped ~size:em ~within (R.get hint) in
      let tall step lines = Float.of_int (List.length lines) *. step in
      let above = tall big_step titles +. gap in
      let top = (height -. above -. tall step hints) /. 2. in
      let written ?bold ~size ~step top =
        List.mapi (fun i line ->
            Drawing.text ~align:Center ?bold ~within muted ~size
              { x = width /. 2.; y = top +. (Float.of_int (i + 1) *. step) }
              line)
      in
      Drawing.fill back
        (Drawing.rounded
           { left = 0.; top = 0.; right = width; bottom = height })
      :: (written ~bold:true ~size:big ~step:big_step top titles
         @ written ~size:em ~step (top +. above) hints)
    in
    Canvas.make ~width:(Const 20.)
      ~height:(Const (fun _ -> 6.))
      ~grows:(fixed Canvas.Both)
      ~draw:(Derived (fun () -> draw))
      ()
end

module Search_field = struct
  let make ?(hint = fixed "") ?(size = fixed 1.) ?(border = fixed true) ~text
      ~on_change ?on_key ?(on_press = ignore) () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id ->
          Search_field_create
            (id, once hint, once size, once border, Option.is_some on_key))
    in
    Ui.handle ui view.id
      (On_query
         ( on_change,
           function
           | Key key -> Option.iter (fun f -> f key) on_key
           | Pressed _ -> on_press ()
           | Sized _ | Pressed_secondary _ | Moved _ | Focused _ | Scrolled _
           | Read _ | Seen _ | Left_it | Let_go ->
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
  let border = 2.
  let pad em = Float.round (em *. 0.3)
  let arrow_width em = Float.ceil (em *. 1.1)

  let width clock =
    let size = 100. in
    let written minutes =
      Drawing.text_width ~size (fst (Time_edit.written clock minutes)) /. size
    in
    List.fold_left
      (fun most (hour, minute) ->
        Float.max most (written ((hour * 60) + minute)))
      0.
      [ (10, 8); (12, 58); (22, 58) ]
    +. 2.2

  let draw ~text ~parts ~(edit : Time_edit.t) ~focused ~enabled
      ({ width; height; em; _ } : Drawing.size) =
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
        ~width:(Derived (fun () -> width (R.get clock)))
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
              Time_edit.step ~parts:(parts ()) edit (if by < 0. then 1 else -1)))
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
    Ui.handle ui view.id (On_select on_select);
    List.iter
      (fun tab ->
        let tab = once tab in
        Ui.push ui (Add_tab (view.id, tab.title, tab.view.id, tab.margin)))
      children;
    R.create_effect (fun () -> Ui.push ui (Set_page (view.id, R.get selected)));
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

  let list ~field ~lines ~selected ~on_select ?on_menu () =
    component @@ fun () ->
    let ui = Ui.current () in
    let menu = match on_menu with Some _ -> Ui.fresh ui | None -> -1 in
    let view = control ui (fun id -> List_create (id, field, menu)) in
    let is_selected = function
      | Heading _ -> false
      | Entry { value; _ } | Text { value; _ } -> R.get selected value
    in
    let at =
      list_of ui view ~items:lines ~equal:same ~native
        ~push:(fun lines -> Set_items (view.id, lines))
        ~select:(Some is_selected)
    in
    Ui.handle ui view.id
      (On_select
         (fun index ->
           match at index with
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

  let make ~lines ~selected ~on_select ?on_menu () =
    list ~field:false ~lines ~selected ~on_select ?on_menu ()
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

  let limits = function
    | None -> (unset, unset)
    | Some length -> (
        let ems = Float.max 0. in
        match R.get length with
        | Exactly length -> (ems length, ems length)
        | At_least least -> (ems least, unset)
        | At_most most -> (unset, ems most)
        | Between (least, most) -> (ems least, Float.max (ems least) (ems most))
        | Fill -> (unset, Float.infinity))

  let across : align option -> Native.align = function
    | None -> Unaligned
    | Some Left -> Start
    | Some Center -> Middle
    | Some Right -> Finish

  let down : valign option -> Native.align = function
    | None -> Unaligned
    | Some Top -> Start
    | Some Middle -> Middle
    | Some Bottom -> Finish

  let make ?width ?height ?align ?valign ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let frame (view : View.t) =
      R.create_effect (fun () ->
          let least_width, most_width = limits width in
          let least_height, most_height = limits height in
          Ui.push ui
            (Set_frame
               ( view.id,
                 least_width,
                 most_width,
                 least_height,
                 most_height,
                 across (Option.map R.get align),
                 down (Option.map R.get valign) )))
    in
    match children with
    | [ (R.Derived _ as child) ] ->
        let slot = group ui ~vertical:true No_spacing in
        frame slot;
        R.create_effect (fun () ->
            let (view : View.t) = R.get child in
            Ui.push ui (Insert (slot.id, 0, view.id));
            frame view);
        slot
    | children ->
        let view = one ui children in
        frame view;
        view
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
              } ))
    in
    Canvas.paint ui view ~draw ?on_press ?on_pointer ?on_key ?on_size ();
    Ui.push ui (Insert (view.id, 0, (one ui children : View.t).id));
    view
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

  let grid length = Float.round (length /. 4.) *. 4.
  let gap em = Float.round (em /. 2.)
  let line size = Float.ceil (size *. 1.36)
  let name_size em = em *. 1.1
  let detail_size em = em *. 0.9
  let heading_size em = em *. 0.85
  let picture_size em = Float.round (em *. 7. /. 3.)
  let detailed_height em = Float.round (em *. 3.4)

  let plain_height em =
    grid
      (Float.max (picture_size em) (line (name_size em))
      +. Float.round (gap em *. 1.5))

  let row_height em = function
    | Heading _ -> grid (line (heading_size em) +. (gap em *. 2.))
    | Item (_, { detail = ""; _ }) -> plain_height em
    | Item _ | Note _ -> detailed_height em

  let side = 5.
  let list_top = 5.
  let list_bottom = 7.
  let outer em = grid (em *. 0.7)
  let field_height em = detailed_height em +. Float.round (em /. 4.)
  let field_left = field_height
  let text_left em = field_left em +. em -. side

  let picture_left em =
    Float.round ((text_left em +. (gap em /. 2.) -. picture_size em) /. 2.)

  let corner em = em *. 0.55
  let radius () = corner (Drawing.font_size ())
  let edge : Drawing.color = Mixed (Panel, Panel_text, 0.38)
  let muted ~on text : Drawing.color = Mixed (text, on, 0.39)

  let draw_picture picture frame =
    match picture with
    | Icon source -> [ Drawing.icon source frame ]
    | Drawn { draw } -> draw frame

  let draw_return ~em ~right ~middle color =
    let size = Float.round em in
    let left = right -. (size *. 1.3) and arm = size /. 3. in
    let at x y : Drawing.point = { x; y } in
    ( left,
      Drawing.stroke color
        ~width:(Float.max 1. (Float.round (em /. 8.)))
        [
          Move_to (at right (middle -. (size /. 2.)));
          Line_to (at right middle);
          Line_to (at left middle);
          Move_to (at (left +. arm) (middle -. arm));
          Line_to (at left middle);
          Line_to (at (left +. arm) (middle +. arm));
        ] )

  let draw_item ~em ~numbered ~cut ~selected
      ({ left; top; right; bottom } as frame : Drawing.rect) i item =
    let gap = gap em and center = (top +. bottom) /. 2. in
    let muted = muted ~on:Panel Document_text in
    let name = name_size em and small = detail_size em in
    let picture = picture_size em in
    let picture_left = left +. picture_left em in
    let picture_top = Float.round (center -. (picture /. 2.)) in
    let text_left = left +. text_left em in
    let written_at y right text =
      if String.equal text "" then (right, [])
      else
        ( right -. Drawing.text_width ~size:small text -. (gap *. 3.),
          [ Drawing.text ~align:Right muted ~size:small { x = right; y } text ]
        )
    in
    let edge = right -. picture_left +. left in
    let edge, key =
      if not numbered then (edge, [])
      else if selected then
        let left, arrow =
          draw_return ~em ~right:edge ~middle:(Float.round center) muted
        in
        (left -. (gap *. 3.), [ arrow ])
      else if i < 9 then
        written_at center edge
          (Key.name (Command (Char (Char.chr (Char.code '1' + i)))))
      else (edge, [])
    in
    let has_detail = not (String.equal item.detail "") in
    let first =
      center -. ((line name +. if has_detail then line small else 0.) /. 2.)
    in
    let capitals = 0.71 in
    let name_at = first +. (name *. capitals) in
    let name_edge, note = written_at name_at edge item.note in
    let within edge = Float.max 0. (edge -. text_left) in
    let ring : Drawing.rect =
      let aside = gap /. 2. and above = gap /. 3. in
      {
        left = left +. aside;
        top = top +. above;
        right = right -. aside;
        bottom = bottom -. above;
      }
    in
    List.concat
      [
        (if selected then
           [
             Drawing.stroke Link ~width:(em /. 8.)
               (Drawing.rounded ~radius:(em *. 0.4) ring);
           ]
         else []);
        draw_picture item.picture
          {
            left = picture_left;
            top = picture_top;
            right = picture_left +. picture;
            bottom = picture_top +. picture;
          };
        [
          Drawing.text ~bold:selected ~within:(within name_edge) Document_text
            ~size:name
            { x = text_left; y = name_at }
            item.name;
        ];
        (if has_detail then
           [
             Drawing.text ~within:(within edge) ~cut muted ~size:small
               { x = text_left; y = first +. line name +. (small *. capitals) }
               item.detail;
           ]
         else []);
        note;
        key;
        [ Drawing.area frame item.value ];
      ]

  let draw_rows ~rows ~selected ~numbered ~cut ({ width; em; _ } : Drawing.size)
      =
    let draw_row top row =
      let bottom = top +. row_height em row in
      ( bottom,
        match row with
        | Heading text ->
            let y = bottom -. (gap em /. 2.) -. (em *. 0.55) in
            [
              Drawing.text ~bold:true
                (Mixed (Document_text, Panel, 0.5))
                ~size:(heading_size em)
                { x = picture_left em; y }
                text;
            ]
        | Note text ->
            [
              Drawing.text
                ~within:(Float.max 0. (width -. text_left em -. em))
                (muted ~on:Panel Document_text)
                ~size:em
                { x = text_left em; y = (top +. bottom) /. 2. }
                text;
            ]
        | Item (i, item) ->
            draw_item ~em ~numbered ~cut
              ~selected:(Option.equal Int.equal selected (Some i))
              { left = 0.; top; right = width; bottom }
              i item )
    in
    let (_ : float), drawn = List.fold_left_map draw_row 0. rows in
    List.concat drawn

  let rows_height em rows =
    List.fold_left (fun height row -> height +. row_height em row) 0. rows

  let reach ~rows ~selected ({ width; em; _ } : Drawing.size) =
    let rec find ~heading top = function
      | [] -> None
      | row :: rest -> (
          let bottom = top +. row_height em row in
          match row with
          | Item (i, _) when Option.equal Int.equal selected (Some i) ->
              let top = Option.value heading ~default:top in
              Some ({ left = 0.; top; right = width; bottom } : Drawing.rect)
          | Heading _ -> find ~heading:(Some top) bottom rest
          | Item _ | Note _ -> find ~heading:None bottom rest)
    in
    find ~heading:None 0. rows

  let clear_width em = em *. 2.4

  let draw_shape ~picture ~is_open ~clears
      ({ width; height; em; _ } : Drawing.size) =
    let at x y : Drawing.point = { x; y } in
    let left = field_left em +. 1. and step = field_height em +. 1. in
    let top = 1. and right = width -. 2. and bottom = height -. 2. in
    let shape =
      Drawing.polygon ~radius:(corner em)
        (at left top :: at right top :: at right bottom
        ::
        (if is_open then [ at 1. bottom; at 1. step; at left step ]
         else [ at left bottom ]))
    in
    let corner_picture =
      let size = Float.round (em *. 8. /. 3.) in
      let heavier_below_and_right = Float.round (em /. 6.) in
      let first =
        Float.round
          (((field_left em -. outer em -. size) /. 2.)
          +. heavier_below_and_right)
      in
      draw_picture picture
        {
          left = first;
          top = first;
          right = first +. size;
          bottom = first +. size;
        }
    in
    let clear =
      let arm = em *. 0.28 in
      let x = width -. side -. em -. arm and y = field_height em /. 2. in
      let across dy =
        Drawing.stroke
          (Mixed (Document_text, Document, 0.4))
          ~width:1.6
          [
            Move_to (at (x -. arm) (y -. dy)); Line_to (at (x +. arm) (y +. dy));
          ]
      in
      [
        across arm;
        across (-.arm);
        Drawing.area
          { left = right -. clear_width em; top; right; bottom = step }
          ();
      ]
    in
    List.concat
      [
        corner_picture;
        [ Drawing.fill Document shape ];
        (if is_open then
           [
             Drawing.stroke Panel ~width:1.
               [
                 Move_to (at (left -. corner em) step); Line_to (at right step);
               ];
           ]
         else []);
        [ Drawing.stroke edge ~width:1. shape ];
        (if clears then clear else []);
      ]

  let draw_frame ({ width; height; em; _ } : Drawing.size) =
    let within inset : Drawing.rect =
      {
        left = inset;
        top = inset;
        right = width -. inset;
        bottom = height -. inset;
      }
    in
    let rounded inset = Drawing.rounded ~radius:(corner em) (within inset) in
    [
      Drawing.fill Panel (rounded 0.);
      Drawing.stroke edge ~width:1. (rounded 0.5);
    ]

  let footer_height em = grid (line em +. (gap em *. 3.)) -. 1.

  let draw_footer said ({ em; width; height; _ } : Drawing.size) =
    let y = height /. 2. and size = detail_size em in
    let muted = muted ~on:Panel Panel_text in
    let words (says, key) =
      Option.fold key ~none:says ~some:(fun key -> says ^ "  " ^ Key.name key)
    in
    match said with
    | [] -> []
    | first :: rest ->
        [
          Drawing.text ~align:Right muted ~size
            { x = width -. 2.; y }
            (words first);
          Drawing.text muted ~size { x = 1.; y }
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

  let make ?(width = fixed 40.) ?(framed = fixed false) ~picture
      ?(hint = fixed "") ~query ~on_query ~content ~same ?(note = R.Const "")
      ?(detail_cut = fixed Drawing.End) ?list_height ?(numbered = fixed false)
      ?(footer = R.Const []) ~on_open ?on_alternate ?(on_unfold = ignore)
      ?on_clear () =
    component @@ fun () ->
    let ui = Ui.current () in
    let em = Drawing.font_size () in
    let points points : spacing R.fixed = Const (Ems (points /. em)) in
    let numbered = once numbered and cut = once detail_cut in
    let same = once same in
    let query = R.create_memo ~equals:String.equal (fun () -> R.get query) in
    let content = R.create_memo (fun () -> R.get content) in
    let items =
      R.create_memo (fun () ->
          match R.get content with Items items -> items | Body _ -> [])
    in
    let rows =
      R.create_memo (fun () ->
          match R.get content with
          | Items items -> rows ~note:(R.get note) items
          | Body _ -> [])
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
    let chosen, choose = R.create_signal None in
    let has_items =
      R.create_memo ~equals:Bool.equal (fun () ->
          not (List.is_empty (R.get items)))
    in
    R.create_effect (fun () ->
        ignore (R.get query : string);
        ignore (R.get has_items : bool);
        R.set choose None);
    let selected =
      R.create_memo ~equals:(Option.equal Int.equal) (fun () ->
          let items = R.get items in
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
      Option.map (fun item -> item.value) (List.nth_opt (R.get items) i)
    in
    let go by =
      Option.iter
        (fun i ->
          let last = List.length (R.get items) - 1 in
          let i = Int.max 0 (Int.min last (i + by)) in
          Option.iter (fun value -> R.set choose (Some value)) (value_at i))
        (R.get selected)
    in
    let on_selected f = Option.iter f (Option.bind (R.get selected) value_at) in
    let on_key : Key.t -> unit = function
      | Up -> go (-1)
      | Down -> if R.get has_items then go 1 else on_unfold ()
      | Enter -> on_selected on_open
      | Command Enter -> Option.iter on_selected on_alternate
      | Command (Char ('1' .. '9' as c)) when numbered ->
          Option.iter on_open (value_at (Char.code c - Char.code '1'))
      | Left | Right | Page_up | Page_down | Home | End | Escape | Backspace
      | Delete | Char _ | Command _ ->
          ()
    in
    let field =
      Search_field.make ~hint ~size:(fixed 1.5) ~border:(fixed false)
        ~text:query ~on_change:on_query ~on_key
        ~on_press:(fun () -> if not (R.get has_items) then on_unfold ())
        ()
    in
    let field_row =
      let inset = em -. gap em in
      let after = if Option.is_some on_clear then clear_width em else inset in
      Frame.make
        ~height:(Const (Frame.Exactly (field_height em /. em)))
        ~children:
          [
            Const
              (Row.make ~spacing:(fixed No_spacing)
                 ~margin_left:(points (field_left em +. inset))
                 ~margin_right:(points after) ~margin_top:(points 3.)
                 ~margin_bottom:(points 3.) ~children:[ Const field ] ());
          ]
        ()
    in
    let list () =
      let keys = numbered || Option.is_some on_alternate in
      let canvas =
        Canvas.make ~width:(Const 8.)
          ~height:
            (Derived
               (fun () ->
                 let rows = R.get rows in
                 fun ({ em; _ } : Drawing.size) -> rows_height em rows /. em))
          ~draw:
            (Derived
               (fun () ->
                 draw_rows ~rows:(R.get rows) ~selected:(R.get selected)
                   ~numbered ~cut))
          ~visible:
            (Derived
               (fun () -> reach ~rows:(R.get rows) ~selected:(R.get selected)))
          ~on_press:(fun value ->
            R.set choose (Some value);
            on_open value)
          ?on_key:(if keys then Some on_key else None)
          ()
      in
      let scroll =
        Scroll.make ~fitted:(fixed true) ~children:[ Const canvas ] ()
      in
      match list_height with
      | None -> scroll
      | Some most ->
          Frame.make
            ~height:
              (Derived
                 (fun () ->
                   let whole = rows_height em (R.get rows) /. em in
                   Frame.Exactly
                     (Float.max (1. /. em) (Float.min (R.get most) whole))))
            ~children:[ Const scroll ] ()
    in
    let holder = group ui ~vertical:true No_spacing in
    let hold make =
      R.untrack (fun () ->
          let view =
            Column.make ~spacing:(fixed No_spacing) ~margin_left:(points side)
              ~margin_right:(points side) ~margin_top:(points list_top)
              ~margin_bottom:(points list_bottom)
              ~children:[ Const (make ()) ]
              ()
          in
          Ui.push ui (Insert (holder.id, 0, view.id)))
    in
    R.create_effect (fun () ->
        match R.get under with
        | Closed -> ()
        | Listed -> hold list
        | Holding view -> hold view);
    let clears () =
      Option.is_some on_clear && not (String.equal (R.get query) "")
    in
    let shape =
      Backdrop.make
        ~draw:
          (Derived
             (fun () ->
               draw_shape ~picture:(R.get picture) ~is_open:(is_open ())
                 ~clears:(clears ())))
        ?on_press:on_clear
        ~children:
          [
            Const
              (Column.make ~spacing:(fixed No_spacing)
                 ~children:[ Const field_row; Const holder ]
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
                 if List.is_empty (said ()) then outer else footer_height
               in
               fun ({ em; _ } : Drawing.size) -> height em /. em))
        ~draw:(Derived (fun () -> draw_footer (said ())))
        ()
    in
    let around = points (outer em) in
    let panel =
      Column.make ~spacing:(fixed No_spacing) ~margin_left:around
        ~margin_right:around ~margin_top:around
        ~children:[ Const shape; Const foot ]
        ()
    in
    let panel =
      if once framed then
        Backdrop.make ~draw:(Const draw_frame)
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
                (fun index make ->
                  let (view : View.t) = (once make) () in
                  Ui.push ui (Insert (holder.id, index, view.id)))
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
              (fun index make ->
                let (view : View.t) = (once make) value in
                Ui.push ui (Insert (holder.id, index, view.id)))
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

  let make ?(layout = fixed Vertical) ?(spacing = fixed Default) ~key ~each
      ~children () =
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
                           { set; view = make_row get; dispose })))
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
    let at =
      list_of ui view ~items:rows ~equal:(List.equal String.equal)
        ~native:(fun row -> row.cells)
        ~push:(fun rows -> Set_rows (view.id, rows))
        ~select:(Some (fun row -> R.get selected row.value))
    in
    Ui.handle ui view.id
      (On_select
         (fun index -> on_select (Option.map (fun row -> row.value) (at index))));
    view
end

module Tile = struct
  let make ?icon ~on_click ~children () =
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
          let icon = Icon.place ui 48. source in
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
  let side = 1.6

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

  let ring center ~em ~start ~part =
    let radius = em *. 0.46 and pen = em /. 6. in
    [
      Drawing.stroke
        (Faded (Document_text, 0.15))
        ~width:pen
        (Drawing.circle center ~radius);
      Drawing.stroke Link ~width:pen (arc center ~radius ~start ~part);
    ]

  let draw ~sign ~progress ~hovered
      ({ width; height; em; read = _; seen = _ } as size : Drawing.size) =
    let center : Drawing.point = { x = width /. 2.; y = height /. 2. } in
    let disc () =
      Drawing.fill
        (Faded (Document_text, 0.1))
        (Drawing.circle center ~radius:(Float.min width height /. 2.))
    in
    (match progress with
      | Turning turn -> ring center ~em ~start:turn ~part:0.25
      | Filled value ->
          ring center ~em ~start:0. ~part:(Float.max 0. (Float.min 1. value))
      | Ready ->
          if hovered then disc () :: sign ~hovered size else sign ~hovered size)
    @ [
        Drawing.area { left = 0.; top = 0.; right = width; bottom = height } ();
      ]

  let make ~sign ~tip ?(progress : progress R.accessor = Const Ready) ~on_click
      () =
    component @@ fun () ->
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
