module R = Reactive

module View = struct
  type t = { id : Native.id }

  let focus (view : t) = Ui.push (Ui.current ()) (Focus view.id)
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
  { id }

let bind_text ui (view : View.t) (text : text) =
  let text =
    R.create_memo ~equals:String.equal (fun () -> String.concat "" (List.map R.get text))
  in
  R.create_effect (fun () -> Ui.push ui (Set_text (view.id, R.get text)))

let bind_enabled ui (view : View.t) = function
  | None -> ()
  | Some enabled -> R.create_effect (fun () -> Ui.push ui (Set_enabled (view.id, R.get enabled)))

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
  let shown = R.create_memo ~equals:(List.equal equal) (fun () -> List.map native (R.get items)) in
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
  let view = control ui (fun id -> Label_create (id, font, alignment, truncate, fill)) in
  bind_text ui view text;
  view

module Menu = struct
  type t = { id : Native.id }
  type shortcut = Command of char | Shift_command of char
  type entry = { entry : Native.id }

  let make ~title ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui (Menu_create (id, once title));
    R.on_cleanup (fun () -> Ui.push ui (Remove id));
    List.iter (fun child -> Ui.push ui (Add_menu_item (id, (once child).entry))) children;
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
      let key, shifted =
        match Option.map once shortcut with
        | None -> ("", false)
        | Some (Command c) -> (String.make 1 (Char.uppercase_ascii c), false)
        | Some (Shift_command c) -> (String.make 1 (Char.uppercase_ascii c), true)
      in
      let id = entry ui (fun id -> Menu_item_create (id, key, shifted)) in
      Ui.handle ui id (On_click on_click);
      bind_text ui { id } children;
      bind_enabled ui { id } enabled;
      Option.iter
        (fun checked ->
          R.create_effect (fun () -> Ui.push ui (Set_checked (id, R.get checked))))
        checked;
      { entry = id }
  end

  module Separator = struct
    let make () =
      component @@ fun () -> { entry = entry (Ui.current ()) (fun id -> Menu_separator_create id) }
  end
end

module Window = struct
  type key = Left_arrow | Right_arrow | Up_arrow | Down_arrow | Char of char
  type shortcut = Escape | Command of key

  let native_shortcut : shortcut -> Native.shortcut = function
    | Escape -> Escape
    | Command Left_arrow -> Command Left_arrow
    | Command Right_arrow -> Command Right_arrow
    | Command Up_arrow -> Command Up_arrow
    | Command Down_arrow -> Command Down_arrow
    | Command (Char c) -> Command (Char (Char.lowercase_ascii c))

  let furnish ui id ~menus ~shortcuts ?on_drop ~title children =
    List.iter
      (fun (shortcut, on_press) ->
        let key_id = Ui.fresh ui in
        Ui.handle ui key_id (On_click on_press);
        Ui.push ui (Add_shortcut (id, native_shortcut shortcut, key_id)))
      (once shortcuts);
    List.iter (fun (menu : Menu.t) -> Ui.push ui (Add_menu (id, menu.id))) (once menus);
    Option.iter
      (fun on_drop ->
        let drops = Ui.fresh ui in
        Ui.handle ui drops (On_chosen on_drop);
        Ui.push ui (Accept_drops (id, drops)))
      on_drop;
    let content = one ui children in
    Ui.push ui (Insert (id, 0, content.id));
    R.create_effect (fun () -> Ui.push ui (Window_set_title (id, R.get title)))

  let make ?(size = fixed (0., 0.)) ?(margin = fixed Window_spacing) ?toolbar
      ?(shortcuts = fixed []) ?(menus = fixed []) ?(program_menu = fixed []) ?(resizable = fixed true) ?full_screen ?on_settings
      ?on_drop ~title ~on_close ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui (Window_create (id, native_spacing (once margin), once resizable));
    Ui.handle ui id (On_close on_close);
    furnish ui id ~menus ~shortcuts ?on_drop ~title children;
    Option.iter
      (fun on_settings ->
        let item = Ui.fresh ui in
        Ui.handle ui item (On_click on_settings);
        Ui.push ui (Add_settings (id, item)))
      on_settings;
    List.iter
      (fun (item : Menu.entry) -> Ui.push ui (Add_program_item (id, item.entry)))
      (once program_menu);
    Option.iter
      (fun bar ->
        let (bar : View.t) = once bar in
        Ui.push ui (Set_toolbar (id, bar.id)))
      toolbar;
    let width, height = once size in
    Ui.push ui (Window_show (id, width, height));
    Option.iter
      (fun full -> R.create_effect (fun () -> Ui.push ui (Window_full_screen (id, R.get full))))
      full_screen;
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))

  let while_ shown make =
    let shown = R.create_memo (fun () -> R.get shown) in
    R.create_effect (fun () -> if R.get shown then R.untrack make)
end

module Label = struct
  let make ?(truncate = fixed false) ?(fill = fixed true) ~children () =
    component @@ fun () ->
    label (Ui.current ()) ~font:Plain ~fill:(once fill) ~truncate:(once truncate) children
end

module Heading = struct
  let make ~children () =
    component @@ fun () -> label (Ui.current ()) ~font:Heading ~truncate:false children
end

module Title = struct
  let make ~children () =
    component @@ fun () -> label (Ui.current ()) ~font:Title ~truncate:true children
end

module Paragraph = struct
  let make ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Paragraph_create id) in
    bind_text ui view children;
    view
end

module Icon = struct
  type source = Drawing.icon = File of string | Type of string | Picture of string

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
    | Icon_file, Icon_file | Icon_type, Icon_type | Icon_picture, Icon_picture -> true
    | (Icon_file | Icon_type | Icon_picture), _ -> false

  let place ui size source =
    let view = control ui (fun id -> Icon_create (id, size)) in
    let source = R.create_memo ~equals:same (fun () -> R.get source) in
    R.create_effect (fun () ->
        let kind, source = native (R.get source) in
        Ui.push ui (Set_icon (view.id, kind, source)));
    view

  let make ~size ~source () = component @@ fun () -> place (Ui.current ()) (once size) source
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
    | Write of { text : string; color : Color.t; x : int; y : int; width : int; right : bool }

  type held = Alone | Shift | Command
  type pointer = Pressed of held | Moved | Released | Scrolled | Double_clicked


  let native = function
    | Piece { picture; from; x; y } ->
        Native.Piece (picture.id, from.x, from.y, from.width, from.height, x, y)
    | Fill (color, { x; y; width; height }) ->
        Native.Fill (Color.packed color, x, y, width, height)
    | Write { text; color; x; y; width; right } ->
        Native.Write (Color.packed color, x, y, width, right, text)


  let make ~width ~height ?(scale = R.Const 1) ?drag ?menu ?minimize ?resize
      ?(on_resize = fun ~width:_ ~height:_ -> ()) ?on_drop ~drawing ~on_pointer () =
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
    R.create_effect (fun () -> Ui.push ui (Set_pixel_canvas (view.id, R.get width, R.get height, R.get scale)));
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

module Skin_window = struct
  let make ?(menus = fixed []) ?(shortcuts = fixed []) ?on_drop ?on_key ~title ~on_close
      ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui and keys = Ui.fresh ui in
    Ui.push ui (Skin_window_create (id, keys));
    Ui.handle ui id (On_close on_close);
    Option.iter
      (fun on_key -> Ui.handle ui keys (On_change (fun text -> String.iter on_key text)))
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
      let value = control ui (fun id -> Paragraph_create id) in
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
      let label = label ui ~font:Plain ~alignment:Right ~fill:false ~truncate:false [ text ] in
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
    R.create_effect (fun () -> Ui.push ui (Set_checked (view.id, R.get checked)));
    bind_text ui view children;
    bind_enabled ui view enabled;
    view
end

module Text_field = struct
  let make ?(label = fixed "") ?enabled ~text ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Text_field_create (id, once label)) in
    Ui.handle ui view.id (On_change on_change);
    bind_text ui view [ text ];
    bind_enabled ui view enabled;
    view
end

module Text_area = struct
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

  type value = { text : string; from : int; upto : int }

  let same a b = a.from = b.from && a.upto = b.upto && String.equal a.text b.text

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
        (match span.tone with Text -> Text_tone | Muted -> Muted_tone | Link -> Link_tone);
    }

  let make ~value ?(spans = R.Const []) ?(field = fixed false) ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Text_area_create (id, once field)) in
    let known = ref { text = ""; from = 0; upto = 0 } and revision = ref 0 in
    Ui.handle ui view.id
      (On_edited
         (fun at text from upto ->
           revision := at;
           known := { text; from; upto };
           on_change !known));
    let spans = R.create_memo ~equals:(fun _ _ -> false) (fun () -> R.get spans) in
    let styled = ref [] in
    R.create_effect (fun () ->
        let value = R.get value and spans = R.get spans in
        if not (same value !known) then (
          known := value;
          Ui.push ui
            (Set_text_area (view.id, !revision, value.text, value.from, value.upto)));
        if spans != !styled then (
          styled := spans;
          Ui.push ui (Set_spans (view.id, String.length value.text, List.map native spans))));
    view

  let command command (view : View.t) = Ui.push (Ui.current ()) (Text_command (view.id, command))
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
      (On_select (fun index -> Option.iter (fun (_text, choice) -> on_choose choice) (at index)));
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

  let steps = 1000.

  let make ?(thumb = fixed Block) ?color ?(thickness = fixed 0.65) ?enabled
      ~value ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let triangle = match once thumb with Triangle -> true | Block -> false in
    let color = Option.fold color ~none:(-1) ~some:(fun color -> Color.packed (once color)) in
    let view =
      control ui (fun id -> Slider_create (id, triangle, color, once thickness))
    in
    Ui.handle ui view.id (On_select (fun step -> on_change (Float.of_int step /. steps)));
    R.create_effect (fun () -> Ui.push ui (Set_value (view.id, R.get value)));
    bind_enabled ui view enabled;
    view
end

module Media_buttons = struct
  type state = Playing | Paused | Stopped
  type button = Previous | Play_pause | Stop | Next

  let make ~state ?previous ?next ~on_press () =
    component @@ fun () ->
    let ui = Ui.current () in
    let row = group ui ~vertical:false No_spacing in
    let button index symbol ~left ~right enabled pressed =
      let view = control ui (fun id -> Media_button_create (id, symbol, left, right)) in
      Ui.handle ui view.id (On_click (fun () -> on_press pressed));
      bind_enabled ui view enabled;
      Ui.push ui (Insert (row.id, index, view.id));
      view
    in
    ignore (button 0 Skip_back ~left:true ~right:false previous Previous : View.t);
    let play = button 1 Play_pause ~left:false ~right:false None Play_pause in
    ignore (button 2 Stop_symbol ~left:false ~right:false None Stop : View.t);
    ignore (button 3 Skip_forward ~left:false ~right:true next Next : View.t);
    R.create_effect (fun () ->
        Ui.push ui
          (Set_media_state
             ( play.id,
               match R.get state with
               | Playing -> Media_playing
               | Paused -> Media_paused
               | Stopped -> Media_stopped )));
    row
end

module Palette = struct
  let make ?(margin = fixed Window_spacing) ?(top = fixed 0.2) ~shown ~on_dismiss ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui (Palette_create (id, native_spacing (once margin), once top));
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
        match (R.get at : App.frame option) with
        | Some { left; top; right; bottom } ->
            Ui.push ui (Popover_show (id, left, top, right, bottom))
        | None -> Ui.push ui (Popover_dismiss id));
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))
end

module Canvas = struct
  type growth = Fixed | Wide | Both

  type key =
    | Left
    | Right
    | Up
    | Down
    | Page_up
    | Page_down
    | Home
    | End
    | Enter
    | Backspace
    | Delete
    | Typed of char
    | Command of key

  type pointer = Pressed | Double_pressed | Secondary_pressed | Dragged | Released | Scrolled of float

  let rec key : Native.canvas_key -> key = function
    | Key_left -> Left
    | Key_right -> Right
    | Key_up -> Up
    | Key_down -> Down
    | Key_page_up -> Page_up
    | Key_page_down -> Page_down
    | Key_home -> Home
    | Key_end -> End
    | Key_enter -> Enter
    | Key_backspace -> Backspace
    | Key_delete -> Delete
    | Key_typed code -> Typed (Char.chr (code land 0xff))
    | Key_command held -> Command (key held)

  let same_size (a : Drawing.size) (b : Drawing.size) =
    Float.equal a.width b.width && Float.equal a.height b.height && Float.equal a.em b.em

  let whole ~width ~height : Drawing.rect = { left = 0.; top = 0.; right = width; bottom = height }

  let unmeasured width : Drawing.size =
    let em = Drawing.font_size () in
    let width = width *. em in
    { width; height = 0.; em; read = (fun ?height:_ _ -> None); seen = (fun () -> whole ~width ~height:0.) }

  let same_picture (file, kept) (file', kept') = String.equal file file' && Float.equal kept kept'

  let paint ui (view : View.t) ?fit ~draw ?visible ?(on_press = fun _ -> ()) ?on_release
      ?on_double_press ?on_hover ?on_pointer ?on_key ?on_focus ?on_scroll ?tip () =
    let size, set_size = R.create_signal ~equals:(Option.equal same_size) None in
    let pictures = Hashtbl.create 8 in
    let wanted = ref [] in
    let read, set_read = R.create_signal ~equals:Int.equal 0 in
    let same_part (a, b) (c, d) = Float.equal a c && Float.equal b d in
    let part, set_part = R.create_signal ~equals:(Option.equal same_part) None in
    let asking asked f (size : Drawing.size) =
      let before = !asked in
      asked := [];
      let read ?height:(kept = 0.) file =
        ignore (R.get read : int);
        asked := (file, kept) :: !asked;
        Hashtbl.find_opt pictures (file, Int.of_float kept)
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
      if not (List.equal same_picture before !asked) then (
        let all = List.sort_uniq
          (fun (a, kept) (b, kept') ->
            match String.compare a b with 0 -> Float.compare kept kept' | order -> order)
          (!by_fit @ !by_drawing)
        in
        if not (List.equal same_picture all !wanted) then (
          wanted := all;
          Hashtbl.filter_map_inplace
            (fun _ (picture : Drawing.picture) ->
              if List.exists (same_picture (picture.file, picture.kept)) all then Some picture
              else None)
            pictures;
          Ui.push ui (Set_pictures (view.id, all))))
    in
    Option.iter
      (fun (width, height) ->
        let fit =
          R.create_memo ~equals:(fun (a, b) (c, d) -> Float.equal a c && Float.equal b d) (fun () ->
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
        (fun (rect, value) -> if Drawing.contains rect point then Some value else None)
        !areas
    in
    let held : Drawing.point option ref = ref None in
    let point what (at : Drawing.point) = Option.iter (fun f -> f what at) on_pointer in
    Ui.handle ui view.id
      (On_canvas
         (function
         | Sized (width, height, em) -> 
             R.set set_size
               (Some
                  {
                    width;
                    height;
                    em;
                    read = (fun ?height:_ _ -> None);
                    seen = (fun () -> whole ~width ~height);
                  })
         | Pressed (x, y, presses) -> (
             match (area { x; y }, on_double_press) with
             | Some value, Some f when presses = 2 -> f value
             | Some value, _ -> on_press value
             | None, _ ->
                 held := Some { x; y };
                 point (if presses = 2 then Double_pressed else Pressed) { x; y })
         | Pressed_secondary (x, y) -> point Secondary_pressed { x; y }
         | Read (file, kept, width, height) ->
             if List.exists (same_picture (file, kept)) !wanted then (
               Hashtbl.replace pictures (file, Int.of_float kept)
                 { Drawing.file; kept; width; height };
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
         | Key k -> Option.iter (fun f -> f (key k)) on_key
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
                let said = List.map (fun (rect, value) -> (rect, tip value)) drawn in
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
                   | Shape (Pixels (picture, _)) -> Ids.add picture.id picture used
                   | Shape
                       ( Fill _ | Stroke _ | Text _ | Field _ | Button _ | Image _ | Icon _
                       | Gradient _ )
                   | Area _ ->
                       used)
                 Ids.empty drawing);
            Ui.push ui
              (Set_drawing
                 ( view.id,
                   List.filter_map
                     (fun (part : _ Drawing.t) ->
                       match part with Shape shape -> Some shape | Area _ -> None)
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

  let make ~width ~height ?(grows = fixed Wide) ~draw ?enabled ?visible ?on_press ?on_release
      ?on_double_press ?on_hover ?on_pointer ?on_key ?on_focus ?on_scroll ?tip () =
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
                wider = (match once grows with Fixed -> false | Wide | Both -> true);
                taller = (match once grows with Fixed | Wide -> false | Both -> true);
                points = Option.is_some on_pointer;
              } ))
    in
    bind_enabled ui view enabled;
    paint ui view ~fit:(width, height) ~draw ?visible ?on_press ?on_release ?on_double_press
      ?on_hover ?on_pointer ?on_key ?on_focus ?on_scroll ?tip ();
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

module Search_field = struct
  let make ?(hint = fixed "") ?(size = fixed 1.) ?(border = fixed true) ~text ~on_change
      ?on_key ?(on_press = ignore) () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id -> Search_field_create (id, once hint, once size, once border, Option.is_some on_key))
    in
    Ui.handle ui view.id
      (On_query
         ( on_change,
           function
           | Key key -> Option.iter (fun f -> f (Canvas.key key)) on_key
           | Pressed _ -> on_press ()
           | Sized _ | Pressed_secondary _ | Moved _ | Focused _ | Scrolled _ | Read _ | Seen _
           | Left_it | Let_go ->
               () ));
    R.create_effect (fun () -> Ui.push ui (Set_text (view.id, R.get text)));
    view
end

module Tools = struct
  type 'a tool = { value : 'a; tip : string; draw : 'area. Drawing.rect -> 'area Drawing.t list }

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

  let make ~tools ?(labelled = fixed false) ?(size = fixed 2.1) ?picture ?(apart = fixed 0.9) ~lit
      ~on_press () =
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
      List.fold_left (fun widest (x, tool) -> Float.max widest (x +. wide tool)) 0. tools
    in
    let hovered, set_hovered = R.create_signal ~equals:(Option.equal Int.equal) None in
    let draw ({ em; height; _ } : Drawing.size) =
      let lit = R.get lit and hovered = R.get hovered in
      let tool i (x, (tool : _ tool)) =
        let left = Float.round (x *. em) in
        let edge = Float.round (side *. em) in
        let right = Float.round ((x +. wide tool) *. em) in
        let frame : Drawing.rect = { left; top = 0.; right; bottom = height } in
        let drawn =
          Float.min height (edge -. (2. *. Float.round ((side -. picture) /. 2. *. em)))
        in
        let in_ = Float.round ((edge -. drawn) /. 2.) in
        let down = Float.round ((height -. drawn) /. 2.) in
        let inner : Drawing.rect =
          { left = left +. in_; top = down; right = left +. in_ +. drawn; bottom = down +. drawn }
        in
        (if lit tool.value then [ Drawing.button ~pressed:true frame ]
         else if Option.equal Int.equal hovered (Some i) then [ Drawing.button frame ]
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
        Drawing.fill (Mixed (Panel, Panel_text, 0.25))
          (Drawing.rounded
             { left = x; top = em *. 0.3; right = x +. 1.; bottom = height -. (em *. 0.3) })
      in
      List.map line ends @ List.concat (List.mapi tool tools)
    in
    Canvas.make ~width:(Const width)
      ~height:(Const (fun _ -> side))
      ~grows:(fixed Canvas.Fixed) ~draw:(Derived (fun () -> draw))
      ~on_press:(fun i ->
        Option.iter (fun (_x, tool) -> on_press tool.value) (List.nth_opt tools i))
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
      (fun most (hour, minute) -> Float.max most (written ((hour * 60) + minute)))
      0.
      [ (10, 8); (12, 58); (22, 58) ]
    +. 2.2

  let draw ~text ~parts ~(edit : Time_edit.t) ~focused ~enabled
      ({ width; height; em; _ } : Drawing.size) =
    let back : Drawing.color = if enabled then Document else Mixed (Document, Panel, 0.5) in
    let ink : Drawing.color = if enabled then Document_text else Mixed (Document_text, back, 0.55) in
    let x byte =
      border +. pad em +. Drawing.text_width ~size:em (String.sub text 0 byte)
    in
    let write color byte text = Drawing.text color ~size:em { x = x byte; y = height /. 2. } text in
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
    let whole left : Drawing.rect = { left; top = 0.; right = width; bottom = height } in
    let arrow = whole (width -. border -. arrow_width em) in
    let center = Float.round ((arrow.left +. width -. border) /. 2.) in
    let middle = Float.round (height /. 2.) in
    let half = em *. 0.32 and tall = em *. 0.2 in
    [ Drawing.field ~focused ~enabled back (whole 0.); write ink 0 text ]
    @ chosen
    @ [
        Drawing.fill (Mixed (ink, back, 0.51))
          (Drawing.polygon
             [
               { x = center -. half; y = middle -. tall };
               { x = center +. half; y = middle -. tall };
               { x = center; y = middle +. tall };
             ]);
      ]
    @ List.mapi
        (fun i (_, start, _) -> Drawing.area (whole (if i = 0 then 0. else x start)) (Part i))
        parts
    @ [ Drawing.area arrow Arrow ]

  let menu_every = 30
  let menu_rows = 12

  let make ?(enabled = R.Const true) ?(clock = R.Const Locale.System) ~time ~on_change () =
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
    let written = R.create_memo (fun () -> Time_edit.written (R.get clock) (R.get edit).minutes) in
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
      (On_select (fun index -> change (fun edit -> Time_edit.set edit (index * menu_every))));
    let draw size =
      let text, parts = R.get written in
      draw ~text ~parts ~edit:(R.get edit) ~focused:(R.get focused) ~enabled:(R.get enabled) size
    in
    let on_key (key : Canvas.key) =
      let parts = parts () in
      match key with
      | Up -> change (fun edit -> Time_edit.step ~parts edit 1)
      | Down -> change (fun edit -> Time_edit.step ~parts edit (-1))
      | Page_up -> change (fun edit -> Time_edit.page ~parts edit 1)
      | Page_down -> change (fun edit -> Time_edit.page ~parts edit (-1))
      | Left -> change (fun edit -> Time_edit.go ~parts edit (edit.at - 1))
      | Right -> change (fun edit -> Time_edit.go ~parts edit (edit.at + 1))
      | Home -> change (fun edit -> Time_edit.go ~parts edit 0)
      | End -> change (fun edit -> Time_edit.go ~parts edit (List.length parts - 1))
      | Backspace | Delete -> change (fun edit -> Time_edit.go ~parts edit edit.at)
      | Typed c -> change (fun edit -> Time_edit.typed ~parts edit c)
      | Enter | Command _ -> ()
    in
    let field = height () in
    let view = ref None in
    let open_menu (view : View.t) =
      let times =
        List.init (Time_edit.day / menu_every) (fun i ->
            fst (Time_edit.written (R.get clock) (i * menu_every)))
      in
      let { Time_edit.minutes; _ } = R.get edit in
      let marked = if minutes mod menu_every = 0 then minutes / menu_every else -1 in
      Ui.push ui (Menu_show (view.id, picked, menu_rows, times, marked))
    in
    let canvas =
      Canvas.make
        ~width:(Derived (fun () -> width (R.get clock)))
        ~height:(Const (fun _ -> field)) ~grows:(Const Fixed) ~draw:(Const draw) ~enabled ~on_key
        ~on_press:(function
          | Part at -> change (fun edit -> Time_edit.go ~parts:(parts ()) edit at)
          | Arrow -> Option.iter open_menu !view)
        ~on_focus:(fun focus ->
          if focus then change (fun edit -> Time_edit.go ~parts:(parts ()) edit 0);
          R.set set_focused focus)
        ~on_scroll:(fun by ->
          change (fun edit -> Time_edit.step ~parts:(parts ()) edit (if by < 0. then 1 else -1)))
        ()
    in
    view := Some canvas;
    canvas
end

module Month = struct
  let days_shown = 42

  let same ((year, month, day) : Ptime.date) ((year', month', day') : Ptime.date) =
    year = year' && month = month' && day = day'

  let after (date : Ptime.date) days =
    match Option.bind (Ptime.of_date date) (fun t -> Ptime.add_span t (Ptime.Span.v (days, 0L))) with
    | Some t -> Ptime.to_date t
    | None -> date

  let place : Ptime.weekday -> int = function
    | `Sun -> 0
    | `Mon -> 1
    | `Tue -> 2
    | `Wed -> 3
    | `Thu -> 4
    | `Fri -> 5
    | `Sat -> 6

  let days ~first_weekday ((year, month, _) : Ptime.date) =
    let first = (year, month, 1) in
    match Ptime.of_date first with
    | None -> []
    | Some t ->
        let before = (place (Ptime.weekday t) - place first_weekday + 7) mod 7 in
        List.init days_shown (fun i -> after first (i - before))

  let shift ((year, month, day) as date : Ptime.date) months =
    let month = (year * 12) + month - 1 + months in
    let rec fit day =
      let date = (month / 12, (month mod 12) + 1, day) in
      match Ptime.of_date date with
      | Some _ -> Some date
      | None -> if day > 28 then fit (day - 1) else None
    in
    Option.value (fit day) ~default:date

  let week : Ptime.weekday list = [ `Sun; `Mon; `Tue; `Wed; `Thu; `Fri; `Sat ]

  type target = Day of Ptime.date | Turn of int

  let turns = [ -1; 0; 1 ]
  let muted ground ink part : Drawing.color = Mixed (ground, ink, part)

  type plan = {
    em : float;
    title : float;
    column : int -> float;
    row : int -> float;
    turner : int -> Drawing.rect;
  }

  let edge = 1.

  let title_height = 2.2
  let weekdays_height = 2.
  let week_height = 2.65
  let width = 24.5
  let height = title_height +. weekdays_height +. (week_height *. 6.) +. 0.1

  let plan ({ width; height; em; _ } : Drawing.size) =
    let title = Float.ceil (em *. title_height) in
    let header = title +. Float.ceil (em *. weekdays_height) in
    let part whole i count = Float.round (whole *. Float.of_int i /. count) in
    let turner turn : Drawing.rect =
      let size = Float.round (em *. 1.8) in
      let left = width -. edge -. (size *. Float.of_int (2 - turn)) in
      let top = Float.round ((title -. size) /. 2.) in
      { left; top; right = left +. size; bottom = top +. size }
    in
    {
      em;
      title;
      column = (fun i -> edge +. part (width -. (edge *. 2.)) i 7.);
      row = (fun i -> header +. part (height -. edge -. header) i 6.);
      turner;
    }

  let cell plan i : Drawing.rect =
    {
      left = plan.column (i mod 7);
      top = plan.row (i / 7);
      right = plan.column ((i mod 7) + 1);
      bottom = plan.row ((i / 7) + 1);
    }

  let middle ({ left; top; right; bottom } : Drawing.rect) : Drawing.point =
    { x = (left +. right) /. 2.; y = (top +. bottom) /. 2. }

  let outline plan ~first ~last =
    let top = plan.row (first / 7) and bottom = plan.row ((last / 7) + 1) in
    let start = plan.column (first mod 7) and stop = plan.column ((last mod 7) + 1) in
    let left = plan.column 0 and right = plan.column 7 in
    let corner x y : Drawing.point = { x; y } in
    let last_step =
      if stop < right then
        let y = plan.row (last / 7) in
        [ corner right y; corner stop y ]
      else []
    and first_step =
      if start > left then
        let y = plan.row ((first / 7) + 1) in
        [ corner left y; corner start y ]
      else []
    in
    Drawing.polygon ~radius:(plan.em *. 0.55)
      ([ corner start top; corner right top ]
      @ last_step
      @ [ corner stop bottom; corner left bottom ]
      @ first_step)

  let draw_turner plan ~hovered turn =
    let { em; _ } = plan and frame = plan.turner turn in
    let over = Option.equal Int.equal hovered (Some turn) in
    let sign = muted Panel_text Panel (if over then 0.31 else 0.51) in
    let ({ x; y } as middle : Drawing.point) = middle frame in
    let reach = em *. 0.36 in
    let shape =
      if turn = 0 then Drawing.circle middle ~radius:(reach *. 0.95)
      else
        let tip = reach *. Float.of_int turn in
        let back = x -. (tip *. 0.8) and half = reach *. 1.1 in
        Drawing.polygon
          [ { x = x +. tip; y }; { x = back; y = y -. half }; { x = back; y = y +. half } ]
    in
    (if over then
       [ Drawing.fill (muted Panel_text Panel 0.9) (Drawing.rounded ~radius:(em *. 0.4) frame) ]
     else [])
    @ [ Drawing.fill sign shape; Drawing.area frame (Turn turn) ]

  let draw_marks plan ({ top; bottom; _ } as cell : Drawing.rect) colors =
    let colors = List.filteri (fun i _ -> i < 3) colors in
    let radius = Float.max 1.5 (plan.em /. 7.) in
    let step = radius *. 3. in
    let x = (middle cell).x -. (step *. Float.of_int (List.length colors - 1) /. 2.) in
    let y = top +. ((bottom -. top) *. 0.78) in
    List.mapi
      (fun i color ->
        Drawing.fill (Rgb color)
          (Drawing.circle { x = x +. (step *. Float.of_int i); y } ~radius))
      colors

  let draw_day plan ~cell ~in_month ~is_today ~is_selected ~marks date =
    let { em; _ } = plan and ({ left; top; right; bottom } : Drawing.rect) = cell in
    let _year, _month, number = date in
    let { x; y } : Drawing.point = middle cell in
    let tall = bottom -. top -. (em *. 0.3) in
    let half = tall *. 1.15 /. 2. in
    let inner =
      Drawing.rounded ~radius:(em *. 0.4)
        { left = x -. half; top = y -. (tall /. 2.); right = x +. half; bottom = y +. (tall /. 2.) }
    in
    (if is_today then [ Drawing.stroke Link ~width:(em /. 8.) inner ]
     else if is_selected then
       let ground =
         if in_month then muted Document_text Document 0.86 else muted Panel_text Panel 0.88
       in
       [ Drawing.fill ground inner ]
     else [])
    @ [
        Drawing.text ~align:Center ~bold:is_today
          (if in_month then Document_text else muted Panel_text Panel 0.55)
          ~size:em
          { x = (left +. right) /. 2.; y = top +. ((bottom -. top) *. 0.46) }
          (Int.to_string number);
      ]
    @ draw_marks plan cell (marks date)
    @ [ Drawing.area cell (Day date) ]

  let draw ~title ~weekdays ~days ~today ~selected ~marks ~hovered size =
    let plan = plan size in
    let { em; _ } = plan in
    let in_month ((_, month, _) : Ptime.date) =
      let _, shown, _ = selected in
      month = shown
    in
    let ground =
      match List.find_index in_month days with
      | None -> []
      | Some first ->
          let last = first + List.length (List.filter in_month days) - 1 in
          let outline = outline plan ~first ~last in
          [
            Drawing.fill Document outline;
            Drawing.stroke
              (muted Panel (Rgb (Color.rgb ~red:0 ~green:0 ~blue:0)) 0.4)
              ~width:(em /. 12.) outline;
          ]
    in
    let weekday i name =
      Drawing.text ~align:Center (muted Panel_text Panel 0.43) ~size:em
        {
          x = (plan.column i +. plan.column (i + 1)) /. 2.;
          y = (plan.title +. plan.row 0) /. 2.;
        }
        name
    in
    let day i date =
      draw_day plan ~cell:(cell plan i) ~in_month:(in_month date) ~is_today:(same date today)
        ~is_selected:(same date selected) ~marks date
    in
    List.concat
      [
        [
          Drawing.text ~bold:true Panel_text ~size:(em *. 1.25)
            { x = 0.; y = plan.title /. 2. }
            title;
        ];
        List.concat_map (draw_turner plan ~hovered) turns;
        List.mapi weekday weekdays;
        ground;
        List.concat (List.mapi day days);
      ]

  let make ~today ~selected ?(marks = R.Const (fun _ -> [])) ?first_weekday ~on_select () =
    component @@ fun () ->
    let hovered, set_hovered = R.create_signal ~equals:(Option.equal Int.equal) None in
    let first_weekday () =
      match first_weekday with Some day -> R.get day | None -> Locale.first_weekday ()
    in
    let weekdays () =
      let first = place (first_weekday ()) in
      List.mapi
        (fun i _ ->
          let day = List.nth_opt week ((first + i) mod 7) in
          Locale.weekday_initial (Option.value day ~default:`Sun))
        week
    in
    let draw size =
      let selected = R.get selected in
      draw ~title:(Locale.month selected) ~weekdays:(weekdays ())
        ~days:(days ~first_weekday:(first_weekday ()) selected)
        ~today:(R.get today) ~selected ~marks:(R.get marks) ~hovered:(R.get hovered) size
    in
    let step days = on_select (after (R.get selected) days) in
    let turn months =
      on_select (if months = 0 then R.get today else shift (R.get selected) months)
    in
    Canvas.make ~width:(Const width) ~height:(Const (fun _ -> height)) ~draw:(Const draw)
      ~on_press:(function Day date -> on_select date | Turn months -> turn months)
      ~on_hover:(function
        | Some (Turn months) -> R.set set_hovered (Some months)
        | Some (Day _) | None -> R.set set_hovered None)
      ~on_key:(function
        | Left -> step (-1)
        | Right -> step 1
        | Up -> step (-7)
        | Down -> step 7
        | Page_up -> turn (-1)
        | Page_down -> turn 1
        | Home -> turn 0
        | End | Enter | Backspace | Delete | Typed _ | Command _ -> ())
      ()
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
  let make ?(document = fixed true) ?margin ?(border = fixed true) ?(fitted = fixed false) ~children () =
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
            (id, once document, native_spacing margin, once border, once fitted))
    in
    let content = one ui children in
    Ui.push ui (Insert (view.id, 0, content.id));
    view
end

module Sidebar = struct
  type 'a line = Heading of string | Entry of { icon : Icon.source; text : string; value : 'a }

  let same (a : Native.side_line) (b : Native.side_line) =
    match (a, b) with
    | Side_heading a, Side_heading b -> String.equal a b
    | Side_entry (kind_a, icon_a, a), Side_entry (kind_b, icon_b, b) ->
        Icon.same_kind kind_a kind_b && String.equal icon_a icon_b && String.equal a b
    | (Side_heading _ | Side_entry _), _ -> false

  let native : _ line -> Native.side_line = function
    | Heading text -> Side_heading text
    | Entry { icon; text; value = _ } ->
        let kind, source = Icon.native icon in
        Side_entry (kind, source, text)

  let list ~field ~lines ~selected ~on_select () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> List_create (id, field)) in
    let is_selected = function
      | Heading _ -> false
      | Entry { value; _ } -> R.get selected value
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
           | Some (Entry { value; _ }) -> on_select value
           | Some (Heading _) | None -> ()));
    view

  let make ~lines ~selected ~on_select () =
    list ~field:false ~lines ~selected ~on_select ()
end

module List_view = struct
  let make ~lines ~selected ~on_select () =
    Sidebar.list ~field:true ~lines ~selected ~on_select ()
end

module Separator = struct
  let make ?(label = fixed "") () =
    component @@ fun () -> control (Ui.current ()) (fun id -> Separator_create (id, once label))
end

module Glue = struct
  let make () = component @@ fun () -> control (Ui.current ()) (fun id -> Glue_create id)
end

module Frame = struct
  type length =
    | Exactly of float
    | At_least of float
    | At_most of float
    | Between of float * float
    | Fill

  type align = Left | Center | Right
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

let lay_out ~vertical ?(spacing = fixed Default) ?(margin = fixed No_spacing) ?margin_left
    ?margin_top ?margin_right ?margin_bottom children =
  component @@ fun () ->
  let ui = Ui.current () in
  let view = group ui ~vertical (once spacing) in
  let side own = native_spacing (once (Option.value own ~default:margin)) in
  Ui.push ui
    (Set_margin
       (view.id, side margin_left, side margin_top, side margin_right, side margin_bottom));
  insert_all ui view children;
  view

module Row = struct
  let make ?spacing ?margin ?margin_left ?margin_top ?margin_right ?margin_bottom ~children () =
    lay_out ~vertical:false ?spacing ?margin ?margin_left ?margin_top ?margin_right
      ?margin_bottom children
end

module Column = struct
  let make ?spacing ?margin ?margin_left ?margin_top ?margin_right ?margin_bottom ~children () =
    lay_out ~vertical:true ?spacing ?margin ?margin_left ?margin_top ?margin_right
      ?margin_bottom children
end

module Backdrop = struct
  let make ~draw ?on_press ?on_pointer ?on_key ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let keys = Option.is_some on_key in
    let points = Option.is_some on_press || Option.is_some on_pointer in
    let view =
      control ui (fun id ->
          Backdrop_create
            ( id,
              { keys; hovers = false; scrolls = false; wider = true; taller = true; points } ))
    in
    Canvas.paint ui view ~draw ?on_press ?on_pointer ?on_key ();
    Ui.push ui (Insert (view.id, 0, (one ui children : View.t).id));
    view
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
  type layout = Vertical | Horizontal | Grid of float
  type 'a row = { set : 'a R.setter; view : View.t; dispose : unit -> unit }

  let rec place ui (holder : View.t) rows index order = function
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

  let make ?(layout = fixed Vertical) ?(spacing = fixed Default) ~key ~each ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let key = once key in
    let holder =
      match once layout with
      | Vertical -> group ui ~vertical:true (once spacing)
      | Horizontal -> group ui ~vertical:false (once spacing)
      | Grid width -> control ui (fun id -> Grid_create (id, width, native_spacing (once spacing)))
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
                  (Option.iter (fun row -> row.dispose ()) (Hashtbl.find_opt rows k);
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
      (On_select (fun index -> on_select (Option.map (fun row -> row.value) (at index))));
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
      component @@ fun () -> label (Ui.current ()) ~font:Bold ~truncate:true children
  end

  module Text = struct
    let make ~children () =
      component @@ fun () -> label (Ui.current ()) ~font:Plain ~truncate:true children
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

  module Place = struct
    let make ~children () =
      component @@ fun () -> label (Ui.current ()) ~font:Bold ~truncate:true children
  end
end
