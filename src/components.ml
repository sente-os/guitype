module R = Reactive

module View = struct
  type t = { id : Native.id }

  let focus (view : t) = Ui.push (Ui.current ()) (Focus view.id)
end

type text = string R.accessor list
type children = View.t R.accessor list
type spacing = Default | Small | Half_item | No_spacing

let native_spacing : spacing -> Native.spacing = function
  | Default -> Default
  | Small -> Small
  | Half_item -> Half_item
  | No_spacing -> No_spacing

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

  let make ?(size = fixed (0., 0.)) ?(margin = fixed true) ?toolbar
      ?(shortcuts = fixed []) ?(menus = fixed []) ?(program_menu = fixed []) ?(resizable = fixed true) ?full_screen ?on_settings
      ?on_drop ~title ~on_close ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui (Window_create (id, once margin, once resizable));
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

module Pixel_canvas = struct
  type box = { x : int; y : int; width : int; height : int }

  type mark =
    | Piece of { picture : Picture.t; from : box; x : int; y : int }
    | Fill of Color.t * box
    | Write of { text : string; color : Color.t; x : int; y : int; width : int; right : bool }

  type held = Alone | Shift | Command
  type pointer = Pressed of held | Moved | Released | Scrolled | Double_clicked

  module Ids = Map.Make (Int)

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
        Ids.iter
          (fun id (p : Picture.t) ->
            if not (Ids.mem id !kept) then
              Ui.push ui (Add_picture (view.id, id, p.width, p.height, p.pixels)))
          used;
        Ui.push ui (Set_pixels (view.id, List.map native marks));
        Ids.iter
          (fun id _ -> if not (Ids.mem id used) then Ui.push ui (Drop_picture (view.id, id)))
          !kept;
        kept := used);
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
  type field = { label : Native.id; view : Native.id }

  module Field = struct
    let make ~label:text ~children () =
      component @@ fun () ->
      let ui = Ui.current () in
      let label = label ui ~font:Plain ~alignment:Right ~fill:false ~truncate:false [ text ] in
      let (view : View.t) = one ui children in
      { label = label.id; view = view.id }
  end

  let make ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Form_create id) in
    List.iter
      (fun child ->
        let (field : field) = once child in
        Ui.push ui (Form_add (view.id, field.label, field.view)))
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
  let make ?(label = fixed "") ?(width = fixed 0.) ?enabled ~text ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Text_field_create (id, once label, once width)) in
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

  let make ~value ?(spans = R.Const []) ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Text_area_create id) in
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

  let make ?(thumb = fixed Block) ?color ?(thickness = fixed 0.65) ?(width = fixed 5.) ?enabled
      ~value ~on_change () =
    component @@ fun () ->
    let ui = Ui.current () in
    let triangle = match once thumb with Triangle -> true | Block -> false in
    let color = Option.fold color ~none:(-1) ~some:(fun color -> Color.packed (once color)) in
    let view =
      control ui (fun id -> Slider_create (id, triangle, color, once thickness, once width))
    in
    Ui.handle ui view.id (On_select (fun step -> on_change (Float.of_int step /. steps)));
    R.create_effect (fun () -> Ui.push ui (Set_value (view.id, R.get value)));
    bind_enabled ui view enabled;
    view
end

module Palette = struct
  let make ?(width = fixed 40.) ?(margin = fixed 1.) ?(query_height = fixed 4.) ?(hint = fixed "") ?icon ~shown ~query ~on_query ~on_dismiss ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui and query_id = Ui.fresh ui in
    let (icon : View.t option) = Option.map (fun icon -> Icon.place ui 32. icon) icon in
    let icon_id = match icon with Some icon -> icon.id | None -> -1 in
    Ui.push ui
      (Palette_create
         (id, once width, once margin, once query_height, query_id, icon_id, once hint));
    Ui.handle ui id (On_close on_dismiss);
    Ui.handle ui query_id (On_change on_query);
    R.create_effect (fun () -> Ui.push ui (Set_text (query_id, R.get query)));
    let content = one ui children in
    Ui.push ui (Insert (id, 0, content.id));
    R.create_effect (fun () -> Ui.push ui (Palette_show (id, R.get shown)));
    R.on_cleanup (fun () -> Ui.push ui (Window_destroy id))
end

module Popover = struct
  let make ~at ~on_dismiss ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let id = Ui.fresh ui in
    Ui.push ui (Popover_create id);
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

  let make ~width ~height ?(grows = fixed Wide) ~draw ?enabled ?visible ?(on_press = fun _ -> ())
      ?on_release ?on_double_press ?on_hover ?on_key ?on_focus ?on_scroll ?tip () =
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
              } ))
    in
    bind_enabled ui view enabled;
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
        Ui.push ui (Set_canvas_size (view.id, width, height)));
    let areas = ref [] and tips = ref [] in
    let area point =
      List.find_map
        (fun (rect, value) -> if Drawing.contains rect point then Some value else None)
        !areas
    in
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
             | None, _ -> ())
         | Read (file, kept, width, height) ->
             if List.exists (same_picture (file, kept)) !wanted then (
               Hashtbl.replace pictures (file, Int.of_float kept)
                 { Drawing.file; kept; width; height };
               R.update set_read succ)
         | Seen (top, bottom) -> R.set set_part (Some (top, bottom))
         | Moved (x, y) -> Option.iter (fun f -> f (area { x; y })) on_hover
         | Let_go -> Option.iter (fun f -> f ()) on_release
         | Left_it -> Option.iter (fun f -> f None) on_hover
         | Key k -> Option.iter (fun f -> f (key k)) on_key
         | Focused focused -> Option.iter (fun f -> f focused) on_focus
         | Scrolled by -> Option.iter (fun f -> f by) on_scroll));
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
      visible;
    view
end

module Icon_button = struct
  type sign = Install | Update | Uninstall
  type progress = Ready | Turning of float | Filled of float

  let is_ready = function Ready -> true | Turning _ | Filled _ -> false
  let side = 1.6

  let arc ({ x; y } : Drawing.point) ~radius ~start ~part : Drawing.path =
    let steps = Int.max 1 (Float.to_int (Float.ceil (part *. 48.))) in
    let at i : Drawing.point =
      let turn = start +. (part *. Float.of_int i /. Float.of_int steps) in
      let angle = turn *. 2. *. Float.pi in
      { x = x +. (radius *. Float.sin angle); y = y -. (radius *. Float.cos angle) }
    in
    List.init (steps + 1) (fun i : Drawing.step ->
        if i = 0 then Move_to (at i) else Line_to (at i))

  let lines sign ~em (center : Drawing.point) : Drawing.path =
    let at (x, y) : Drawing.point =
      { x = center.x +. ((x -. 0.5) *. em); y = center.y +. ((y -. 0.5) *. em) }
    in
    let line : _ -> Drawing.path = function
      | [] -> []
      | first :: rest -> Move_to (at first) :: List.map (fun p -> Drawing.Line_to (at p)) rest
    in
    match sign with
    | Install ->
        line [ (0.5, 0.08); (0.5, 0.64) ]
        @ line [ (0.25, 0.41); (0.5, 0.66); (0.75, 0.41) ]
        @ line [ (0.12, 0.92); (0.88, 0.92) ]
    | Update ->
        arc center ~radius:(em *. 0.4) ~start:0.18 ~part:0.8
        @ line [ (0.64, 0.02); (0.5, 0.1); (0.64, 0.24) ]
    | Uninstall ->
        line [ (0.1, 0.22); (0.9, 0.22) ]
        @ line [ (0.36, 0.2); (0.36, 0.06); (0.64, 0.06); (0.64, 0.2) ]
        @ line [ (0.2, 0.24); (0.26, 0.94); (0.74, 0.94); (0.8, 0.24) ]

  let draw ~sign ~progress ~hovered ({ width; height; em; read = _; seen = _ } : Drawing.size) =
    let center : Drawing.point = { x = width /. 2.; y = height /. 2. } in
    let ink part : Drawing.color = Faded (Document_text, part) in
    let pen = em /. 9. in
    let ring ~start ~part =
      let radius = em *. 0.46 in
      [
        Drawing.stroke (ink 0.15) ~width:(pen *. 1.5) (Drawing.circle center ~radius);
        Drawing.stroke Link ~width:(pen *. 1.5) (arc center ~radius ~start ~part);
      ]
    in
    match progress with
    | Turning turn -> ring ~start:turn ~part:0.25
    | Filled value -> ring ~start:0. ~part:(Float.max 0. (Float.min 1. value))
    | Ready ->
        let color : Drawing.color =
          match (sign, hovered) with
          | (Install | Update), _ -> Link
          | Uninstall, true -> ink 0.8
          | Uninstall, false -> ink 0.35
        in
        (if hovered then
           [ Drawing.fill (ink 0.1) (Drawing.circle center ~radius:(Float.min width height /. 2.)) ]
         else [])
        @ [
            Drawing.stroke color ~width:pen (lines sign ~em:(em *. 0.95) center);
            Drawing.area { left = 0.; top = 0.; right = width; bottom = height } ();
          ]

  let make ~sign ~tip ?(progress : progress R.accessor = Const Ready) ~on_click () =
    component @@ fun () ->
    let ui = Ui.current () in
    let hovered, set_hovered = R.create_signal ~equals:Bool.equal false in
    let pressed = ref false in
    let view =
      Canvas.make ~width:(Const side)
        ~height:(Const (fun _size -> side))
        ~grows:(fixed Canvas.Fixed)
        ~draw:
          (Derived
             (fun () ->
               draw ~sign:(R.get sign) ~progress:(R.get progress) ~hovered:(R.get hovered)))
        ~on_press:(fun () ->
          R.set set_hovered true;
          pressed := true)
        ~on_hover:(fun over -> R.set set_hovered (Option.is_some over))
        ~on_release:(fun () ->
          let act = !pressed && R.get hovered && is_ready (R.get progress) in
          pressed := false;
          if act then on_click ())
        ()
    in
    let tip = R.create_memo ~equals:String.equal (fun () -> R.get tip) in
    R.create_effect (fun () -> Ui.push ui (Set_tip (view.id, R.get tip)));
    view
end

module Tools = struct
  type 'a tool = { value : 'a; tip : string; draw : 'area. Drawing.rect -> 'area Drawing.t list }

  let side = 2.1
  let picture = 1.3
  let apart = 0.9

  let after = 0.5

  let places ~width groups =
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

  let make ~tools ?(labelled = fixed false) ~lit ~on_press () =
    component @@ fun () ->
    let labelled = once labelled in
    let wide tool =
      if not labelled then side
      else
        let em = Drawing.font_size () in
        side +. (Drawing.text_width ~size:em tool.tip /. em) +. after
    in
    let tools, ends = places ~width:wide (once tools) in
    let width =
      List.fold_left (fun widest (x, tool) -> Float.max widest (x +. wide tool)) 0. tools
    in
    let hovered, set_hovered = R.create_signal ~equals:(Option.equal Int.equal) None in
    let draw ({ em; _ } : Drawing.size) =
      let lit = R.get lit and hovered = R.get hovered in
      let tool i (x, (tool : _ tool)) =
        let left = Float.round (x *. em) in
        let edge = Float.round (side *. em) in
        let right = Float.round ((x +. wide tool) *. em) in
        let frame : Drawing.rect = { left; top = 0.; right; bottom = edge } in
        let in_ = Float.round ((side -. picture) /. 2. *. em) in
        let inner : Drawing.rect =
          { left = left +. in_; top = in_; right = left +. edge -. in_; bottom = edge -. in_ }
        in
        (if lit tool.value then [ Drawing.button ~pressed:true frame ]
         else if Option.equal Int.equal hovered (Some i) then [ Drawing.button frame ]
         else [])
        @ tool.draw inner
        @ (if labelled then
             [
               Drawing.text Panel_text ~size:em
                 { x = left +. edge -. (0.1 *. em); y = edge /. 2. }
                 tool.tip;
             ]
           else [])
        @ [ Drawing.area frame i ]
      in
      let line x =
        let x = Float.round ((x +. (apart /. 2.)) *. em) in
        Drawing.fill (Mixed (Panel, Panel_text, 0.25))
          (Drawing.rounded
             { left = x; top = em *. 0.3; right = x +. 1.; bottom = (side -. 0.3) *. em })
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

module Banner = struct
  let height = 16.
  let black = Drawing.Rgb (Color.rgb ~red:0 ~green:0 ~blue:0)
  let white = Drawing.Rgb (Color.rgb ~red:255 ~green:255 ~blue:255)

  let at_bottom ({ left; bottom; _ } : Drawing.rect) ~width ~height : Drawing.rect =
    { left; top = bottom -. height; right = left +. width; bottom }

  let fitted picture area =
    let { Drawing.left; top; right; bottom } = Drawing.fitted picture area in
    at_bottom area ~width:(right -. left) ~height:(bottom -. top)

  let draw_background ({ width; height; _ } : Drawing.size) picture =
    let whole : Drawing.rect = { left = 0.; top = 0.; right = width; bottom = height } in
    [
      Drawing.picture picture whole;
      Drawing.gradient whole
        ({ x = 0.; y = height *. 0.45 }, Faded (Panel, 0.))
        ({ x = 0.; y = height }, Panel);
      Drawing.gradient whole
        ({ x = 0.; y = 0. }, Faded (black, 0.43))
        ({ x = width *. 0.6; y = 0. }, Faded (black, 0.));
    ]

  let draw ~background ~logo ~cover ~icon ~title ({ width; height; em; read; _ } as size : Drawing.size)
      =
    let picture file = Option.bind file (fun file -> read file) in
    let background = picture background in
    let margin = em *. 1.5 in
    let area : Drawing.rect =
      { left = margin; top = margin; right = width *. 0.45; bottom = height -. margin }
    in
    let titled left y =
      let color = match background with Some _ -> white | None -> Panel_text in
      Drawing.text ~bold:true
        ~within:(Float.max 0. (width -. margin -. left))
        color ~size:(em *. 2.5) { x = left; y } title
    in
    let bottom = area.bottom -. (em *. 1.6) in
    let over =
      match (picture logo, picture cover, icon) with
      | Some logo, _, _ -> [ Drawing.picture logo (fitted logo area) ]
      | None, Some cover, _ ->
          let box = { area with right = area.left +. (area.bottom -. area.top) } in
          let frame = fitted cover box in
          [ Drawing.picture cover frame; titled (frame.right +. margin) bottom ]
      | None, None, Some icon ->
          let size = Float.round (em *. 16. /. 3.) in
          let frame = at_bottom area ~width:size ~height:size in
          [
            Drawing.icon icon frame;
            titled (frame.right +. em) ((frame.top +. frame.bottom) /. 2.);
          ]
      | None, None, None -> [ titled area.left bottom ]
    in
    Option.fold background ~none:[] ~some:(draw_background size) @ over

  let make ?(background = R.Const None) ?(logo = R.Const None) ?(cover = R.Const None)
      ?(icon = R.Const None) ~children () =
    component @@ fun () ->
    let draw size =
      draw ~background:(R.get background) ~logo:(R.get logo) ~cover:(R.get cover)
        ~icon:(R.get icon)
        ~title:(String.concat "" (List.map R.get children))
        size
    in
    Canvas.make ~width:(Const 20.) ~height:(Const (fun _ -> height)) ~draw:(Const draw) ()
end

module Gallery = struct
  let frames files ({ width; em; read; _ } : Drawing.size) =
    let height = Float.round (em *. 9.) and gap = Float.round (em *. 0.5) in
    let place (left, top) (i, (picture : Drawing.picture)) =
      let wide = Float.round (picture.width *. height /. picture.height) in
      let left, top =
        if left > 0. && left +. wide > width then (0., top +. height +. gap) else (left, top)
      in
      let frame : Drawing.rect = { left; top; right = left +. wide; bottom = top +. height } in
      ((left +. wide +. gap, top), (i, picture, frame))
    in
    List.mapi (fun i file -> Option.map (fun picture -> (i, picture)) (read ~height file)) files
    |> List.filter_map Fun.id
    |> List.fold_left_map place (0., 0.)
    |> snd

  let bottom frames =
    List.fold_left
      (fun most (_, _, ({ bottom; _ } : Drawing.rect)) -> Float.max most bottom)
      0. frames

  let large ~title ~files ~first ~close =
    let place, set_place = R.create_signal ~equals:Int.equal first in
    let count () = List.length (R.get files) in
    let turn by =
      let next = R.get place + by in
      if next >= 0 && next < count () then R.set set_place next
    in
    let draw ({ width; height; read; _ } : Drawing.size) =
      let whole : Drawing.rect = { left = 0.; top = 0.; right = width; bottom = height } in
      let picture = Option.bind (List.nth_opt (R.get files) (R.get place)) (fun file -> read file) in
      Drawing.fill Banner.black (Drawing.rounded whole)
      :: Option.fold picture ~none:[] ~some:(fun picture ->
             [ Drawing.picture picture (Drawing.fitted picture whole) ])
    in
    let view =
      Canvas.make ~width:(Const 20.) ~height:(Const (fun _ -> 15.)) ~grows:(Const Both)
        ~draw:(Const draw)
        ~on_key:(function
          | Left -> turn (-1)
          | Right | Typed ' ' -> turn 1
          | Up | Down | Page_up | Page_down | Home | End | Enter | Backspace | Delete | Typed _
          | Command _ ->
              ())
        ()
    in
    Window.make
      ~size:(Const (70., 40.))
      ~margin:(Const false)
      ~shortcuts:(Const [ (Window.Escape, close) ])
      ~title:
        (Derived
           (fun () ->
             Printf.sprintf "%s: screenshot %d of %d" (R.get title) (R.get place + 1) (count ())))
      ~on_close:close
      ~children:[ Const view ]
      ();
    View.focus view

  let make ~title ~files () =
    component @@ fun () ->
    let opened, set_opened = R.create_signal None in
    Window.while_
      (Derived (fun () -> Option.is_some (R.get opened)))
      (fun () ->
        Option.iter
          (fun first -> large ~title ~files ~first ~close:(fun () -> R.set set_opened None))
          (R.get opened));
    let draw size =
      List.concat_map
        (fun (i, picture, frame) -> [ Drawing.picture picture frame; Drawing.area frame i ])
        (frames (R.get files) size)
    in
    Canvas.make ~width:(Const 10.)
      ~height:(Const (fun size -> bottom (frames (R.get files) size) /. size.em))
      ~draw:(Const draw)
      ~on_press:(fun i -> R.set set_opened (Some i))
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

module Agenda = struct
  type line =
    | Day of { name : string; date : string }
    | Event of {
        color : Color.t;
        all_day : bool;
        title : string;
        detail : string;
        on_open : unit -> unit;
      }
    | Note of string
    | Action of { text : string; on_act : unit -> unit; aside : (string * (unit -> unit)) option }

  type target = { place : int * bool; run : unit -> unit }

  let same_place (line, aside) (other, other_aside) = line = other && Bool.equal aside other_aside

  let height i = function
    | Event { detail = ""; _ } -> 1.75
    | Event _ -> 3.1
    | Note _ -> 2.
    | Day _ | Action _ -> if i = 0 then 2. else 2.8

  let total lines = List.fold_left ( +. ) 0. (List.mapi height lines)
  let muted : Drawing.color = Mixed (Panel_text, Panel, 0.43)

  let draw_line ~hovered ~em ~right ~top i line =
    let bottom = top +. (height i line *. em) in
    let indent = em *. 1.1 in
    let row left : Drawing.rect = { left; top; right; bottom } in
    let is_over place = Option.equal same_place hovered (Some place) in
    let text ?align ?bold ?(left = 0.) color y =
      Drawing.text ?align ?bold ~within:(right -. left) color ~size:em
        { x = (match align with Some Drawing.Right -> right | Some (Left | Center) | None -> left); y }
    in
    let middle = Float.round (bottom -. em) in
    match line with
    | Day { name; date } ->
        [
          Drawing.text ~bold:true ~within:(right *. 0.6) Panel_text ~size:em
            { x = 0.; y = middle } name;
          text ~align:Right muted middle date;
        ]
    | Event { color; all_day; title; detail; on_open } ->
        let middle = Float.round (top +. (em *. 0.85)) and center = em *. 0.3 in
        let mark =
          if all_day then
            let half = em *. 0.18 in
            Drawing.rounded ~radius:half
              {
                left = center -. half;
                top = middle -. (em /. 2.);
                right = center +. half;
                bottom = middle +. (em /. 2.);
              }
          else Drawing.circle { x = center; y = middle } ~radius:(em *. 0.28)
        in
        [
          Drawing.fill (Rgb color) mark;
          text ~left:indent (if is_over (i, false) then Link else Panel_text) middle title;
          Drawing.area (row 0.) { place = (i, false); run = on_open };
        ]
        @
        if String.equal detail "" then []
        else [ text ~left:indent muted (middle +. (em *. 1.35)) detail ]
    | Note note -> [ text muted middle note ]
    | Action { text = action; on_act; aside } ->
        let color place : Drawing.color = if is_over place then Link else muted in
        let reach = em *. 0.32 in
        let plus =
          Drawing.
            [
              Move_to { x = 0.; y = middle };
              Line_to { x = reach *. 2.; y = middle };
              Move_to { x = reach; y = middle -. reach };
              Line_to { x = reach; y = middle +. reach };
            ]
        in
        [
          Drawing.stroke (color (i, false)) ~width:(em /. 8.) plus;
          text ~left:indent (color (i, false)) middle action;
          Drawing.area (row 0.) { place = (i, false); run = on_act };
        ]
        @ Option.fold aside ~none:[] ~some:(fun (aside, run) ->
              let left = right -. Drawing.text_width ~size:em aside -. (em *. 0.4) in
              [
                text ~align:Right (color (i, true)) middle aside;
                Drawing.area (row left) { place = (i, true); run };
              ])

  let draw ~lines ~hovered ({ width; em; _ } : Drawing.size) =
    let (_ : float), drawn =
      List.fold_left_map
        (fun top (i, line) ->
          (top +. (height i line *. em), draw_line ~hovered ~em ~right:width ~top i line))
        0.
        (List.mapi (fun i line -> (i, line)) lines)
    in
    List.concat drawn

  let make ~lines () =
    component @@ fun () ->
    let hovered, set_hovered = R.create_signal ~equals:(Option.equal same_place) None in
    let lines = R.create_memo ~equals:(fun _ _ -> false) (fun () -> R.get lines) in
    let draw size = draw ~lines:(R.get lines) ~hovered:(R.get hovered) size in
    Canvas.make ~width:(Const 8.)
      ~height:(Const (fun _ -> total (R.get lines)))
      ~draw:(Const draw)
      ~on_press:(fun { run; _ } -> run ())
      ~on_hover:(fun target -> R.set set_hovered (Option.map (fun { place; _ } -> place) target))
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
  type tab = { title : string; view : View.t }

  module Tab = struct
    let make ~title ~children () =
      component @@ fun () -> { title = once title; view = one (Ui.current ()) children }
  end

  let make ~selected ~on_select ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> Tabs_create id) in
    Ui.handle ui view.id (On_select on_select);
    List.iter
      (fun tab ->
        let tab = once tab in
        Ui.push ui (Add_tab (view.id, tab.title, tab.view.id)))
      children;
    R.create_effect (fun () -> Ui.push ui (Set_page (view.id, R.get selected)));
    view
end

module Scroll = struct
  let make ?(document = fixed true) ?(border = fixed true) ?(fitted = fixed false) ~children () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view =
      control ui (fun id -> Scroll_create (id, once document, once border, once fitted))
    in
    let content = one ui children in
    Ui.push ui (Insert (view.id, 0, content.id));
    view
end

module Covers = struct
  type 'a cover = {
    title : string;
    picture : string option;
    icon : Icon.source option;
    note : string;
    value : 'a;
  }

  type empty = { title : string; hint : string }

  let box = 0.75

  let sides aspect =
    let high = 13. *. Float.sqrt (box /. aspect) in
    (high *. aspect, high)

  type plan = {
    em : float;
    columns : int;
    cover : float;
    wide : float;
    tall : float;
    line : float;
    gap : float;
  }

  let plan ~aspect ({ width; em; _ } : Drawing.size) =
    let wide, cover = sides aspect in
    let wide = Float.round (em *. wide) and cover = Float.round (em *. cover) in
    let line = Float.ceil (em *. 1.36) in
    let gap = Float.round (em *. 1.5) in
    {
      em;
      columns = Int.max 1 (Int.of_float ((width -. gap) /. (wide +. gap)));
      cover;
      wide;
      tall = cover +. Float.round (em /. 2.) +. (2. *. line);
      line;
      gap;
    }

  let cell { columns; wide; tall; gap; _ } i : Drawing.rect =
    let left = gap +. (Float.of_int (i mod columns) *. (wide +. gap)) in
    let top = gap +. (Float.of_int (i / columns) *. (tall +. gap)) in
    { left; top; right = left +. wide; bottom = top +. tall }

  let inset ({ left; top; right; bottom } : Drawing.rect) by : Drawing.rect =
    { left = left +. by; top = top +. by; right = right -. by; bottom = bottom -. by }

  let rows { columns; _ } count = (count + columns - 1) / columns

  let height ~aspect count (size : Drawing.size) =
    let ({ tall; gap; em; _ } as plan) = plan ~aspect size in
    let rows = rows plan count in
    if count = 0 then 14. else (gap +. (Float.of_int rows *. (tall +. gap))) /. em

  let lines ~em ~wide title =
    let width = Drawing.text_width ~size:em in
    let line text = (text, Float.min wide (width text)) in
    let rec break before =
      match String.rindex_from_opt title before ' ' with
      | Some space when space > 0 ->
          let first = String.sub title 0 space in
          if width first <= wide then
            [ first; String.sub title (space + 1) (String.length title - space - 1) ]
          else break (space - 1)
      | Some _ | None -> [ title ]
    in
    if width title <= wide then [ line title ]
    else List.map line (break (String.length title - 1))

  let muted : Drawing.color = Mixed (Document_text, Document, 0.4)

  let draw_box plan ~(read : ?height:float -> string -> Drawing.picture option)
      ~frame:({ left; top; right; bottom } as frame : Drawing.rect) (c : _ cover) =
    let em = plan.em in
    match Option.bind c.picture (fun file -> read ~height:plan.cover file) with
    | Some picture -> [ Drawing.picture picture frame ]
    | None ->
        let center = (left +. right) /. 2. and middle = (top +. bottom) /. 2. in
        Drawing.fill
          (Mixed (Document, Banner.black, 0.15))
          (Drawing.rounded ~radius:(Float.round (em /. 3.)) frame)
        ::
        (match c.icon with
        | Some icon ->
            let half = Float.round (plan.wide /. 4.) in
            let left = Float.round (center -. half) and top = Float.round (middle -. half) in
            [
              Drawing.icon icon
                { left; top; right = left +. (half *. 2.); bottom = top +. (half *. 2.) };
            ]
        | None when String.equal c.note "" -> []
        | None ->
            [
              Drawing.text ~align:Center ~within:plan.wide muted ~size:em
                { x = center; y = middle } c.note;
            ])

  let draw_cover plan ~read ~lines ~selected i (c : _ cover) =
    let em = plan.em in
    let cell = cell plan i in
    let frame = { cell with bottom = cell.top +. plan.cover } in
    let center = (cell.left +. cell.right) /. 2. in
    let outline =
      let width = Float.max 2. (Float.round (em /. 6.)) in
      if selected then
        [ Drawing.stroke Highlight ~width (Drawing.rounded (inset frame (-.(width /. 2.) -. 1.))) ]
      else []
    in
    let title row (text, wide) =
      let y =
        frame.bottom +. Float.round (em /. 2.) +. (plan.line *. (Float.of_int row +. 0.5))
      in
      let half = (wide /. 2.) +. 4. in
      (if selected then
         [
           Drawing.fill Selected
             (Drawing.rounded ~radius:3.
                {
                  left = center -. half;
                  top = y -. (plan.line /. 2.);
                  right = center +. half;
                  bottom = y +. (plan.line /. 2.);
                });
         ]
       else [])
      @ [
          Drawing.text ~align:Center ~within:plan.wide
            (if selected then Selected_text else Document_text)
            ~size:em { x = center; y } text;
        ]
    in
    draw_box plan ~read ~frame c
    @ outline
    @ List.concat (List.mapi title (lines ~em ~wide:plan.wide c.title))
    @ [ Drawing.area cell (Some c.value) ]

  let draw_empty { title; hint } ({ width; em; _ } : Drawing.size) =
    let says ?bold size y text =
      Drawing.text ~align:Center ?bold ~within:width muted ~size { x = width /. 2.; y } text
    in
    [ says ~bold:true (em *. 1.3) (em *. 9.) title; says em (em *. 11.) hint ]

  let drawn { tall; gap; _ } ({ top; bottom; _ } : Drawing.rect) =
    let row y = Float.to_int (Float.floor ((y -. gap) /. (tall +. gap))) in
    let more = bottom -. top in
    (row (top -. more), row (bottom +. more))

  let make ~covers ~selected ~on_select ~on_open ?(on_delete = fun _ -> ()) ?(on_end = fun () -> ())
      ?(aspect = fixed box) ?(empty = R.Const { title = ""; hint = "" }) () =
    component @@ fun () ->
    let aspect = once aspect in
    let plan = plan ~aspect in
    let at_end, set_at_end = R.create_signal ~equals:Bool.equal false in
    let measured = Hashtbl.create 64 in
    let lines ~em ~wide title =
      let key = Printf.sprintf "%g %g %s" em wide title in
      match Hashtbl.find_opt measured key with
      | Some lines -> lines
      | None ->
          let found = lines ~em ~wide title in
          Hashtbl.replace measured key found;
          found
    in
    let place () = List.find_index (fun (c : _ cover) -> R.get selected c.value) (R.get covers) in
    let columns = ref 1 in
    let draw (size : Drawing.size) =
      let plan = plan size in
      columns := plan.columns;
      let whole : Drawing.rect =
        { left = 0.; top = 0.; right = size.width; bottom = size.height }
      in
      Drawing.area whole None
      ::
      (match R.get covers with
      | [] ->
          R.set set_at_end false;
          draw_empty (R.get empty) size
      | covers ->
          let first, last = drawn plan (size.seen ()) in
          R.set set_at_end (last >= rows plan (List.length covers) - 1);
          List.concat
            (List.mapi
               (fun i (c : _ cover) ->
                 let row = i / plan.columns in
                 if row < first || row > last then []
                 else draw_cover plan ~read:size.read ~lines ~selected:(R.get selected c.value) i c)
               covers))
    in
    let visible (size : Drawing.size) =
      Option.map (fun i -> inset (cell (plan size) i) (-.size.em)) (place ())
    in
    let go to_ =
      let last = List.length (R.get covers) - 1 in
      let i = match place () with None -> 0 | Some i -> to_ i last in
      if i >= 0 && i <= last then
        Option.iter (fun (c : _ cover) -> on_select (Some c.value)) (List.nth_opt (R.get covers) i)
    in
    let chosen f =
      Option.iter
        (fun (c : _ cover) -> f c.value)
        (Option.bind (place ()) (List.nth_opt (R.get covers)))
    in
    let canvas =
      Canvas.make
        ~width:(Const (fst (sides aspect) +. 3.))
        ~height:(Const (fun size -> height ~aspect (List.length (R.get covers)) size))
        ~draw:(Const draw) ~visible:(Const visible) ~on_press:on_select
        ~on_double_press:(Option.iter on_open)
        ~on_key:(function
          | Left -> go (fun i _ -> Int.max 0 (i - 1))
          | Right -> go (fun i last -> Int.min last (i + 1))
          | Up -> go (fun i _ -> if i >= !columns then i - !columns else i)
          | Down -> go (fun i last -> Int.min last (i + !columns))
          | Home -> go (fun _ _ -> 0)
          | End -> go (fun _ last -> last)
          | Enter -> chosen on_open
          | Delete -> chosen on_delete
          | Page_up | Page_down | Backspace | Typed _ | Command _ -> ())
        ()
    in
    let count = R.create_memo ~equals:Int.equal (fun () -> List.length (R.get covers)) in
    R.create_effect (fun () ->
        ignore (R.get count : int);
        if R.get at_end then R.untrack on_end);
    Scroll.make ~border:(Const false) ~children:[ Const canvas ] ()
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

  let make ~lines ~selected ~on_select () =
    component @@ fun () ->
    let ui = Ui.current () in
    let view = control ui (fun id -> List_create id) in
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
end

module Separator = struct
  let make ?(label = fixed "") () =
    component @@ fun () -> control (Ui.current ()) (fun id -> Separator_create (id, once label))
end

module Glue = struct
  let make () = component @@ fun () -> control (Ui.current ()) (fun id -> Glue_create id)
end

let lay_out ~vertical ?(spacing = fixed Default) ?(margin = fixed false) children =
  component @@ fun () ->
  let ui = Ui.current () in
  let view = group ui ~vertical (once spacing) in
  if once margin then Ui.push ui (Set_margin view.id);
  insert_all ui view children;
  view

module Row = struct
  let make ?spacing ~children () = lay_out ~vertical:false ?spacing children
end

module Column = struct
  let make ?spacing ?margin ~children () = lay_out ~vertical:true ?spacing ?margin children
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
      | Grid width -> control ui (fun id -> Grid_create (id, width))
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

module Results = struct
  type 'a item = {
    icon : Icon.source;
    name : string;
    detail : string;
    group : string;
    value : 'a;
  }

  type 'a row = Heading of string | Item of int * 'a item

  let rows items =
    let row group (i, item) =
      ( item.group,
        if String.equal item.group "" || String.equal item.group group then [ Item (i, item) ]
        else [ Heading item.group; Item (i, item) ] )
    in
    let (_ : string), rows = List.fold_left_map row "" (List.mapi (fun i item -> (i, item)) items) in
    List.concat rows

  let gap em = Float.round (em /. 2.)
  let line size = Float.ceil (size *. 1.36)
  let grid length = Float.round (length /. 4.) *. 4.
  let icon_size em = Float.round (em *. 8. /. 3.)
  let name_size em = em *. 1.35

  let middle = 0.71

  let row_height em = function
    | Heading _ -> grid (line (em *. 0.85) +. (gap em *. 2.))
    | Item (_, { detail; _ }) ->
        let lines = line (name_size em) +. if String.equal detail "" then 0. else line em in
        grid (Float.max (icon_size em) lines +. Float.round (gap em *. 1.5))

  let keys_height em = grid (line em +. (gap em *. 3.)) -. 1.
  let height rows em = List.fold_left (fun h row -> h +. row_height em row) 0. rows

  let reach ~selected rows em =
    let rec find ~heading top = function
      | [] -> None
      | (Heading _ as row) :: rest -> find ~heading:(Some top) (top +. row_height em row) rest
      | (Item (_, item) as row) :: rest ->
          let bottom = top +. row_height em row in
          if selected item.value then Some (Option.value heading ~default:top, bottom)
          else find ~heading:None bottom rest
    in
    find ~heading:None 0. rows

  let muted ~on text : Drawing.color = Mixed (text, on, 0.39)
  let margin em = Float.round (gap em *. 2.5)

  let side = 5.

  let text_left em = margin em +. icon_size em +. (gap em *. 2.)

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

  let draw_item ~em ~selected ({ left; top; right; bottom } as frame : Drawing.rect) i item =
    let gap = gap em and center = (top +. bottom) /. 2. in
    let ink : Drawing.color = Document_text in
    let muted = muted ~on:Panel ink in
    let icon = icon_size em in
    let icon_left = left +. margin em in
    let icon_top = Float.round (center -. (icon /. 2.)) in
    let text_left = left +. text_left em in
    let edge = right -. margin em in
    let edge, key =
      if selected then
        let left, arrow = draw_return ~em ~right:edge ~middle:(Float.round center) muted in
        (left -. (gap *. 3.), [ arrow ])
      else if i < 9 then
        let hint = Wording.command (Int.to_string (i + 1)) in
        ( edge -. Drawing.text_width ~size:em hint -. (gap *. 3.),
          [ Drawing.text ~align:Right muted ~size:em { x = edge; y = center } hint ] )
      else (edge, [])
    in
    let within = Float.max 0. (edge -. text_left) in
    let name = name_size em in
    let has_detail = not (String.equal item.detail "") in
    let first = center -. ((line name +. if has_detail then line em else 0.) /. 2.) in
    let ring : Drawing.rect =
      let aside = gap /. 2. and above = gap /. 3. in
      {
        left = left +. aside;
        top = top +. above;
        right = right -. aside;
        bottom = bottom -. above;
      }
    in
    (if selected then
       [ Drawing.stroke Link ~width:(em /. 8.) (Drawing.rounded ~radius:(em *. 0.4) ring) ]
     else [])
    @ [
        Drawing.icon item.icon
          { left = icon_left; top = icon_top; right = icon_left +. icon; bottom = icon_top +. icon };
        Drawing.text ~bold:selected ~within ink ~size:name { x = text_left; y = first +. (name *. middle) } item.name;
      ]
    @ (if has_detail then
         [
           Drawing.text ~within ~cut:Middle muted ~size:em
             { x = text_left; y = first +. line name +. (em *. middle) }
             item.detail;
         ]
       else [])
    @ key
    @ [ Drawing.area frame item.value ]

  let draw_keys keys ({ em; width; height; _ } : Drawing.size) =
    let y = height /. 2. in
    let muted = muted ~on:Panel Panel_text in
    let says (says, key) = says ^ "  " ^ key in
    match keys with
    | [] -> []
    | [ key ] -> [ Drawing.text ~align:Right muted ~size:em { x = width -. 1.; y } (says key) ]
    | key :: other :: _ ->
        [
          Drawing.text ~align:Right muted ~size:em { x = width -. 1.; y } (says key);
          Drawing.text muted ~size:em { x = 1.; y } (says other);
        ]

  let draw ~rows ~selected ({ width; em; _ } : Drawing.size) =
    let draw_row top row =
      let bottom = top +. row_height em row in
      ( bottom,
        match row with
        | Heading text ->
            [
              Drawing.text ~bold:true (Mixed (Document_text, Panel, 0.5)) ~size:(em *. 0.85)
                { x = margin em; y = bottom -. (gap em /. 2.) -. (em *. 0.55) }
                text;
            ]
        | Item (i, item) ->
            draw_item ~em ~selected:(selected item.value)
              { left = 0.; top; right = width; bottom }
              i item )
    in
    let (_ : float), drawn = List.fold_left_map draw_row 0. rows in
    List.concat drawn

  let canvas ~items ~selected ~on_select ~on_open ~on_reveal =
    let items () = R.get items in
    let place () = List.find_index (fun item -> R.get selected item.value) (items ()) in
    let chosen f =
      Option.iter (fun item -> f item.value) (Option.bind (place ()) (List.nth_opt (items ())))
    in
    let go by =
      let last = List.length (items ()) - 1 in
      let i = Option.value (place ()) ~default:(-1) + by in
      Option.iter
        (fun item -> on_select item.value)
        (List.nth_opt (items ()) (Int.max 0 (Int.min last i)))
    in
    let draw size = draw ~rows:(rows (items ())) ~selected:(R.get selected) size in
    let visible ({ em; width; _ } : Drawing.size) =
      Option.map
        (fun (top, bottom) : Drawing.rect -> { left = 0.; top; right = width; bottom })
        (reach ~selected:(R.get selected) (rows (items ())) em)
    in
    Canvas.make ~width:(Const 8.)
      ~height:(Const (fun ({ em; _ } : Drawing.size) -> height (rows (items ())) em /. em))
      ~draw:(Const draw) ~visible:(Const visible)
      ~on_press:(fun value ->
        on_select value;
        on_open value)
      ~on_key:(function
        | Up -> go (-1)
        | Down -> go 1
        | Enter -> chosen on_open
        | Command Enter -> Option.iter chosen on_reveal
        | Command (Typed ('1' .. '9' as c)) ->
            Option.iter
              (fun item -> on_open item.value)
              (List.nth_opt (items ()) (Char.code c - Char.code '1'))
        | Left | Right | Page_up | Page_down | Home | End | Backspace | Delete | Typed _ | Command _
          ->
            ())
      ()

  let keys ~on_reveal =
    let keys =
      ("Open", "Enter")
      :: (if Option.is_some on_reveal then [ (Wording.show_file, Wording.command "Enter") ] else [])
    in
    Canvas.make ~width:(Const 8.)
      ~height:(Const (fun ({ em; _ } : Drawing.size) -> keys_height em /. em))
      ~draw:(Const (draw_keys keys)) ()

  let nothing ~says =
    let draw ({ em; height; width; _ } : Drawing.size) =
      [
        Drawing.text ~within:width (muted ~on:Panel Panel_text) ~size:em
          { x = side +. text_left em; y = height /. 2. }
          (R.get says);
      ]
    in
    Canvas.make ~width:(Const 8.)
      ~height:(Const (fun ({ em; _ } : Drawing.size) -> keys_height em /. em))
      ~draw:(Const draw) ()

  let make ~items ~selected ~on_select ~on_open ?on_reveal ?(empty = R.Const "") () =
    component @@ fun () ->
    let found = R.create_memo ~equals:Bool.equal (fun () -> not (List.is_empty (R.get items))) in
    let says = R.create_memo ~equals:String.equal (fun () -> R.get empty) in
    let silent () = (not (R.get found)) && not (String.equal (R.get says) "") in
    Column.make ~spacing:(Const No_spacing)
      ~children:
        [
          Const
            (Show.make ~when_:found
               ~children:
                 [
                   Const
                     (fun () ->
                       let list =
                         Scroll.make ~fitted:(fixed true)
                           ~children:
                             [ Const (canvas ~items ~selected ~on_select ~on_open ~on_reveal) ]
                           ()
                       in
                       Column.make ~spacing:(Const No_spacing)
                         ~children:[ Const list; Const (keys ~on_reveal) ]
                         ());
                 ]
               ());
          Const
            (Show.make
               ~when_:(Derived silent)
               ~children:[ Const (fun () -> nothing ~says) ]
               ());
        ]
      ()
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
