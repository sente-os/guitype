module Ids = Map.Make (Int)

type node = {
  kind : string;
  mutable text : string;
  mutable lines : string list;
  mutable selected : int;
  mutable children : Native.id list;
  mutable aside : Native.id list;
      (** What a sidebar shows in place of its children once it is folded, or
          unfolded again. *)
  mutable places : int option list option;
  mutable enabled : bool;
  mutable checked : bool;
  mutable shown : bool;
  mutable note : string;
  mutable drops : Native.id;
  mutable drawn : Drawing.text list;
  mutable pictures : int list;
  mutable read : (string * float) list;
  mutable size : float * float;
  mutable across : float option;
  mutable seen : (float * float) option;
  mutable frame : string;
  mutable margin : string;
  mutable hidden : bool;
  mutable look : string;
  hears_keys : bool;
  points : bool;
  takes : bool;
  keys : Native.id;
  asked_in : Native.id;
  mutable active : Native.id option;
  has_bar : bool;
}

type t = {
  ui : Ui.t;
  mutable nodes : node Ids.t;
  mutable shortcuts : (Native.id * string * Native.id) list;
  mutable unread : (Native.id * (string * float)) list;
  mutable reads : bool;
  mutable unsized : (Native.id * float * float) list;
  mutable unseen : (Native.id * (float * float)) list;
  mutable unviewed : (Native.id * int) list;
  mutable form_rows : (Native.id * Native.id) list;
  mutable front : Native.id option;
  mutable used : Native.id option;
  mutable held : Native.id option;
  mutable carried : Native.id option;
  mutable activated : Native.id list;
}

let children n =
  match n.places with
  | None -> n.children
  | Some places ->
      Seq.zip (List.to_seq places) (List.to_seq n.children)
      |> Seq.filter_map (fun (place, id) ->
          Option.map (fun place -> (place, id)) place)
      |> List.of_seq
      |> List.sort (fun (a, _) (b, _) -> Int.compare a b)
      |> List.map snd

let node ?(text = "") ?(lines = []) ?(shown = true) ?(has_bar = true)
    ?(keys = -1) ?(hears_keys = true) ?(points = true) ?(takes = false)
    ?(asked_in = Native.no_window) kind =
  {
    kind;
    text;
    lines;
    selected = -1;
    children = [];
    aside = [];
    places = None;
    enabled = true;
    checked = false;
    shown;
    note = "";
    drops = -1;
    drawn = [];
    pictures = [];
    size = (0., 0.);
    across = None;
    seen = None;
    frame = "";
    margin = "";
    hidden = false;
    look = "";
    hears_keys;
    points;
    takes;
    read = [];
    keys;
    asked_in;
    active = None;
    has_bar;
  }

let em = 10.

let reach ~seen:(first, last) ~height top bottom =
  let tall = last -. first in
  let to_ =
    if Float.compare top first < 0 then top
    else if Float.compare bottom last > 0 then Float.min top (bottom -. tall)
    else first
  in
  let first = Float.max 0. (Float.min to_ (height -. tall)) in
  (first, first +. tall)

let group_kinds = [ "column"; "row"; "split" ]
let is_group n = List.exists (String.equal n.kind) group_kinds
let at index list = if index < 0 then None else List.nth_opt list index

let side_line : Native.side_line -> string = function
  | Side_heading text -> "[" ^ text ^ "]"
  | Side_entry (_, _, text) -> text

let length name least most =
  let ems = Printf.sprintf "%s %s%g" name in
  if Float.equal most Float.infinity then [ name ^ " fill" ]
  else
    match (Float.compare least 0. >= 0, Float.compare most 0. >= 0) with
    | false, false -> []
    | true, true when Float.equal least most -> [ ems "" least ]
    | true, true -> [ Printf.sprintf "%s %g to %g" name least most ]
    | true, false -> [ ems "at least " least ]
    | false, true -> [ ems "at most " most ]

let spacing : Native.spacing -> string = function
  | Default -> "default"
  | Small -> "small"
  | Half_item -> "half item"
  | No_spacing -> "0"
  | Window_spacing -> "window"
  | Ems ems -> Printf.sprintf "%g" ems

let rec color_name : Drawing.color -> string = function
  | Panel -> "panel"
  | Panel_text -> "panel text"
  | Document -> "document"
  | Document_text -> "document text"
  | Link -> "link"
  | Selected -> "selected"
  | Selected_text -> "selected text"
  | Highlight -> "highlight"
  | Rgb color -> Printf.sprintf "#%06x" (Color.packed color)
  | Mixed (a, b, part) ->
      Printf.sprintf "%s and %g of %s" (color_name a) part (color_name b)
  | Contrast color -> "against " ^ color_name color
  | Faded (color, part) -> Printf.sprintf "%s at %g" (color_name color) part

let margin left top right bottom =
  match List.map spacing [ left; top; right; bottom ] with
  | [ left; top; right; bottom ] as sides
    when not (List.for_all (String.equal left) sides) ->
      Printf.sprintf "margin left %s, top %s, right %s, bottom %s" left top
        right bottom
  | _ -> ""

let aligned names (align : Native.align) =
  let start, middle, finish = names in
  match align with
  | Unaligned -> []
  | Start -> [ start ]
  | Middle -> [ middle ]
  | Finish -> [ finish ]

let leave t child =
  Ids.iter
    (fun _id n -> n.children <- List.filter (fun id -> id <> child) n.children)
    t.nodes

let gone t id =
  leave t id;
  t.nodes <- Ids.remove id t.nodes

let apply t (op : Native.op) =
  let add id n = t.nodes <- Ids.add id n t.nodes in
  let on id f = Option.iter f (Ids.find_opt id t.nodes) in
  let put holder index child =
    leave t child;
    on holder (fun n ->
        let before = List.filteri (fun i _ -> i < index) n.children in
        let after = List.filteri (fun i _ -> i >= index) n.children in
        n.children <- before @ (child :: after))
  in
  let append holder child = put holder Int.max_int child in
  let has_bar window =
    Option.fold ~none:false
      ~some:(fun n -> n.has_bar)
      (Ids.find_opt window t.nodes)
  in
  let bring_up id =
    t.used <- Some id;
    t.activated <- id :: t.activated
  in
  match op with
  | Window_create (id, _, _, _, main) ->
      let is_window _ n = String.equal n.kind "window" in
      let has_bar = main || not (Ids.exists is_window t.nodes) in
      add id (node ~shown:false ~has_bar "window")
  | Window_set_title (id, text) | Set_text (id, text) ->
      on id (fun n -> n.text <- text)
  | Window_show (id, _, _) ->
      on id (fun n -> n.shown <- true);
      bring_up id
  | Window_destroy id | Remove id | Dialog_dismiss id ->
      t.shortcuts <-
        List.filter
          (fun (window, _, _) -> not (Int.equal window id))
          t.shortcuts;
      gone t id
  | Label_create (id, font, _, _, _, size) ->
      add id
        (node
           (match font with
           | Heading -> "heading"
           | Title -> "title"
           | Plain | Bold | Fixed -> "label"));
      Option.iter
        (fun size -> on id (fun n -> n.look <- Printf.sprintf "size %g" size))
        size
  | Button_create (id, text) -> add id (node ~text "button")
  | Media_button_create (id, symbol, _, _, _, lit) ->
      add id
        (node
           ~text:
             (match symbol with
             | Skip_back -> "Previous"
             | Play_pause -> "Play"
             | Stop_symbol -> "Stop"
             | Skip_forward -> "Next")
           "button");
      on id (fun n -> n.look <- Printf.sprintf "lit #%06x" lit)
  | Set_media_state (id, state) ->
      on id (fun n ->
          n.text <-
            (match state with
            | Media_playing -> "Pause"
            | Media_paused | Media_stopped -> "Play"))
  | Text_field_create (id, label, hidden, keys, search) ->
      add id (node ~hears_keys:keys "field");
      on id (fun n ->
          n.note <- Option.fold search ~none:label ~some:fst;
          n.hidden <- hidden)
  | Tinted_create (id, _, _, _, _) -> add id (node "tinted")
  | Group_create (id, vertical, _) ->
      add id (node (if vertical then "column" else "row"))
  | Insert (holder, 1, child)
    when Option.fold ~none:false
           ~some:(fun n -> String.equal n.kind "sidebar")
           (Ids.find_opt holder t.nodes) ->
      on holder (fun n -> n.aside <- [ child ])
  | Insert (holder, index, child) -> put holder index child
  | Take_out (holder, child) ->
      on holder (fun n ->
          n.children <- List.filter (fun id -> id <> child) n.children)
  | Checkbox_create (id, text) -> add id (node ~text "checkbox")
  | Set_checked (id, checked) -> on id (fun n -> n.checked <- checked)
  | Set_enabled (id, enabled) -> on id (fun n -> n.enabled <- enabled)
  | Scroll_create (id, _, _, _, _, _) -> add id (node "scroll")
  | Item_create (id, _) -> add id (node "tile")
  | Pages_create id -> add id (node "pages")
  | Set_page (id, index) | Set_selected (id, index) ->
      on id (fun n -> n.selected <- index)
  | Slider_create (id, _, _, _, thumb) ->
      add id (node "slider");
      on id (fun n -> n.look <- Printf.sprintf "thumb #%06x" thumb)
  | Progress_create id -> add id (node "progress")
  | Set_value (id, value) ->
      on id (fun n -> n.text <- Printf.sprintf "%g" value)
  | Paragraph_create (id, _) -> add id (node "paragraph")
  | Glue_create id -> add id (node "glue")
  | Grid_create (id, _, _) -> add id (node "grid")
  | Grid_columns (id, most) ->
      on id (fun n -> n.note <- Printf.sprintf "at most %d columns" most)
  | Grid_part (id, total, places, fresh) ->
      on id (fun n -> n.places <- Some places);
      if fresh then t.unviewed <- (id, total) :: t.unviewed
  | Icon_create (id, size) ->
      add id (node "icon");
      on id (fun n -> n.look <- Printf.sprintf "%g pixels" size)
  | Set_icon (id, _, source) -> on id (fun n -> n.text <- source)
  | Tabs_create id -> add id (node "tabs")
  | Add_tab (id, title, child, _) ->
      on id (fun n -> n.lines <- n.lines @ [ title ]);
      append id child
  | Toolbar_create id -> add id (node "toolbar")
  | Tool_button_create (id, arrow) ->
      add id (node ~text:(Native.arrow_name arrow) "button")
  | Menu_button_create id -> add id (node "menu button")
  | Set_toolbar (id, bar) -> put id 0 bar
  | Add_shortcut (window, shortcut, id) ->
      t.shortcuts <- (window, Native.shortcut_name shortcut, id) :: t.shortcuts
  | Accept_drops (id, drops) -> on id (fun n -> n.drops <- drops)
  | Focus _ | Make_default _ -> ()
  | Set_margin (id, left, top, right, bottom) ->
      on id (fun n -> n.margin <- margin left top right bottom)
  | List_create (id, field, menu, _) ->
      add id (node ~keys:menu (if field then "list" else "sidebar"))
  | Set_items (id, items) ->
      on id (fun n -> n.lines <- List.map side_line items)
  | Separator_create (id, text) -> add id (node ~text "separator")
  | Menu_create (id, text) -> add id (node ~text "menu")
  | Menu_item_create (id, _) -> add id (node "item")
  | Menu_separator_create id -> add id (node "separator")
  | Menu_choice_create (id, text) -> add id (node ~text "submenu")
  | Add_menu_item (menu, item) -> append menu item
  | Add_menu (window, _)
  | Add_program_item (window, _)
  | Add_settings (window, _)
    when not (has_bar window) ->
      ()
  | Add_menu (window, menu) -> append window menu
  | Add_program_item (window, item) -> append window item
  | Add_settings (window, id) ->
      add id (node ~text:"Settings…" "item");
      append window id
  | Details_create (id, width, names) ->
      add id (node "details");
      on id (fun n ->
          n.look <- Printf.sprintf "%g ems, names %g at the least" width names)
  | Details_add (id, name, value) ->
      append id name;
      append id value
  | Set_choices (id, lines) -> on id (fun n -> n.lines <- lines)
  | Set_pictures (id, pictures) ->
      on id (fun n ->
          let among all (file, kept) =
            List.exists
              (fun (file', kept') ->
                String.equal file file' && Float.equal kept kept')
              all
          in
          let still =
            List.filter
              (fun (id', picture) -> id' <> id || among pictures picture)
              t.unread
          in
          t.unread <-
            List.filter_map
              (fun picture ->
                if among n.read picture then None else Some (id, picture))
              pictures
            @ still;
          n.read <- pictures)
  | Alert_show (id, asked_in, _, text, lines) ->
      add id (node ~text ~lines ~asked_in "alert")
  | Panel_show (id, asked_in, _, text, _)
  | Save_panel_show (id, asked_in, text, _, _) ->
      add id (node ~text ~asked_in "panel")
  | Menu_ask (id, items) ->
      add id (node ~lines:(List.map fst items) "asked menu");
      on id (fun n ->
          n.look <-
            (match List.filter snd items with
            | [] -> ""
            | marked -> "marked " ^ String.concat ", " (List.map fst marked)))
  | Palette_create (id, _, _, _, _) -> add id (node ~shown:false "palette")
  | Search_field_create (id, _, _, _, _, before, after) ->
      add id (node "query");
      Option.iter (append id) before;
      Option.iter (append id) after
  | Palette_show (id, shown) -> on id (fun n -> n.shown <- shown)
  | Popover_create (id, _) -> add id (node ~shown:false "popover")
  | Popover_show (id, _, _, _, _) -> on id (fun n -> n.shown <- true)
  | Popover_dismiss id -> on id (fun n -> n.shown <- false)
  | Dropdown_create (id, _, radius, outline, width, keyboard, background) ->
      add id (node ~shown:false "dropdown");
      on id (fun n ->
          n.look <-
            Printf.sprintf "radius %g on %s, %s%s" radius
              (color_name background)
              (match outline with
              | Some color ->
                  Printf.sprintf "outline %s, %g" (color_name color) width
              | None -> "no outline")
              (if keyboard then ", the keyboard" else ""))
  | Dropdown_show (id, shown) -> on id (fun n -> n.shown <- shown)
  | Set_field_colors (id, background, text, hint) ->
      on id (fun n ->
          n.look <-
            Printf.sprintf "%s on %s, hint %s" (color_name text)
              (color_name background) (color_name hint))
  | Canvas_scroll (id, top, bottom) ->
      on id (fun n ->
          Option.iter
            (fun seen ->
              let seen = reach ~seen ~height:(snd n.size *. em) top bottom in
              n.seen <- Some seen;
              t.unseen <- (id, seen) :: t.unseen)
            n.seen)
  | Window_full_screen _ -> ()
  | Window_front id ->
      t.front <- Some id;
      bring_up id
  | Tell_active (id, active) -> on id (fun n -> n.active <- Some active)
  | Canvas_create (id, { keys; takes; _ }) ->
      add id (node ~hears_keys:keys ~takes "canvas")
  | Carry (id, _, _, _, _) ->
      if Option.equal Int.equal t.held (Some id) then t.carried <- Some id
  | Window_at (id, x, y) ->
      on id (fun n -> n.frame <- Printf.sprintf "at %g, %g" x y)
  | Backdrop_create (id, { keys; points; _ }) ->
      add id (node ~hears_keys:keys ~points "backdrop");
      t.unsized <- (id, 40., 20.) :: t.unsized
  | Set_canvas_size (id, width, height) ->
      on id (fun n ->
          let width = Option.value n.across ~default:width in
          n.size <- (width, height);
          t.unsized <- (id, width, height) :: t.unsized)
  | Menu_show (id, picked, _, items, marked) ->
      add picked (node "menu");
      on picked (fun n ->
          n.lines <- items;
          n.selected <- marked);
      put id 0 picked
  | Set_drawing (id, shapes) ->
      on id (fun n ->
          n.drawn <-
            List.filter_map
              (fun (shape : Drawing.shape) ->
                match shape with
                | Text text -> Some text
                | Fill _ | Stroke _ | Field _ | Button _ | Image _ | Icon _
                | Gradient _ | Pixels _ | Tab_row _ ->
                    None)
              shapes;
          n.lines <-
            List.filter_map
              (fun (shape : Drawing.shape) ->
                match shape with
                | Image (picture, _, _) -> Some picture.file
                | Text _ | Fill _ | Stroke _ | Field _ | Button _ | Icon _
                | Gradient _ | Pixels _ | Tab_row _ ->
                    None)
              shapes;
          n.text <-
            String.concat " "
              (List.map (fun (text : Drawing.text) -> text.text) n.drawn))
  | Form_create id -> add id (node "form")
  | Form_add (id, label, field, _) ->
      t.form_rows <- (field, label) :: t.form_rows;
      append id label;
      append id field
  | Choice_create (id, _) -> add id (node "choice")
  | Table_create (id, _) -> add id (node "table")
  | Skin_window_create (id, keys) ->
      add id (node ~shown:false ~keys "skin window")
  | Pixel_canvas_create id -> add id (node "pixels")
  | Set_pixel_canvas (id, width, height, _) ->
      on id (fun n -> n.note <- Printf.sprintf "%d by %d" width height)
  | Text_area_create (id, field, submit, _, _, _, column) ->
      add id (node ~keys:submit "text area");
      if not field then
        on id (fun n -> n.look <- Printf.sprintf "column %g ems" column)
  | Split_create (id, _, _) -> add id (node "split")
  | Wrap_create (id, _) -> add id (node "wrap")
  | Live_create id -> add id (node "live view")
  | Set_live (id, _, _, width, height) ->
      on id (fun n -> n.note <- Printf.sprintf "%d by %d" width height)
  | Clear_live id -> on id (fun n -> n.note <- "")
  | Set_cursor _ -> ()
  | Set_text_area (id, _, text, _, _) -> on id (fun n -> n.text <- text)
  | Set_tips (id, tips) ->
      on id (fun n ->
          n.note <- (match tips with [ (_, tip) ] -> tip | [] | _ :: _ -> ""))
  | Set_frame
      (id, least_width, most_width, least_height, most_height, across, down) ->
      on id (fun n ->
          n.frame <-
            String.concat ", "
              (length "width" least_width most_width
              @ length "height" least_height most_height
              @ aligned ("left", "center", "right") across
              @ aligned ("top", "middle", "bottom") down))
  | Set_spans _ | Text_command _ -> ()
  | Add_picture (id, picture, _, _, _) ->
      on id (fun n ->
          if List.exists (Int.equal picture) n.pictures then
            invalid_arg "a picture is given twice";
          n.pictures <- picture :: n.pictures)
  | Drop_picture (id, picture) ->
      on id (fun n ->
          n.pictures <-
            List.filter (fun kept -> not (Int.equal picture kept)) n.pictures)
  | Set_place _ | Set_pixels _ -> ()
  | Set_rows (id, rows) ->
      on id (fun n -> n.lines <- List.map (String.concat " | ") rows)

let roots t =
  let held =
    Ids.fold (fun _id n held -> List.rev_append n.children held) t.nodes []
  in
  Ids.filter
    (fun id n -> n.shown && not (List.exists (Int.equal id) held))
    t.nodes
  |> Ids.filter (fun _id n ->
      List.exists (String.equal n.kind)
        [
          "window";
          "skin window";
          "palette";
          "popover";
          "dropdown";
          "alert";
          "panel";
          "asked menu";
        ])

let visible_children n =
  if String.equal n.kind "pages" || String.equal n.kind "tabs" then
    Option.to_list (at n.selected (children n))
  else children n

let rec window_of t id =
  match Ids.find_opt id t.nodes with
  | Some n
    when String.equal n.kind "window" || String.equal n.kind "skin window" ->
      id
  | Some _ | None -> (
      let holds _ n = List.exists (Int.equal id) n.children in
      match Ids.choose_opt (Ids.filter holds t.nodes) with
      | Some (holder, _) -> window_of t holder
      | None -> Native.no_window)

let rec lines_of t ~indent id =
  match Ids.find_opt id t.nodes with
  | None -> []
  | Some n ->
      let deeper = indent ^ "  " in
      let held =
        List.concat_map (lines_of t ~indent:deeper) (visible_children n)
      in
      if is_group n && List.is_empty held then []
      else
        let list_line i line =
          deeper ^ (if i = n.selected then "> " else "- ") ^ line
        in
        let is = String.equal n.kind in
        let parts =
          [ n.kind ]
          @ (if String.equal n.note "" || not (List.is_empty n.lines) then []
             else [ "(" ^ n.note ^ ")" ])
          @ (if String.equal n.text "" && not (is "field" || is "query") then []
             else
               let text =
                 if n.hidden then
                   let letters =
                     String.fold_left
                       (fun count c ->
                         if Char.code c land 0xC0 = 0x80 then count
                         else count + 1)
                       0 n.text
                   in
                   String.concat "" (List.init letters (fun _ -> "\u{2022}"))
                 else n.text
               in
               [ "\"" ^ text ^ "\"" ])
          @ (if is "checkbox" then [ (if n.checked then "on" else "off") ]
             else [])
          @ (if n.enabled then [] else [ "disabled" ])
          @ (if Option.equal Int.equal t.front (Some id) then [ "in front" ]
             else [])
          @ (match Ids.find_opt (window_of t n.asked_in) t.nodes with
            | Some window -> [ "of \"" ^ window.text ^ "\"" ]
            | None -> [])
          @ List.filter_map
              (fun said ->
                if String.equal said "" then None else Some ("[" ^ said ^ "]"))
              [ n.margin; n.frame; n.look ]
        in
        ((indent ^ String.concat " " parts) :: List.mapi list_line n.lines)
        @ held

let screen t =
  String.concat "\n"
    (List.concat_map
       (fun (id, _) -> lines_of t ~indent:"" id)
       (Ids.bindings (roots t)))

let on_screen t =
  let rec all id =
    match Ids.find_opt id t.nodes with
    | None -> []
    | Some n -> (id, n) :: List.concat_map all (visible_children n)
  in
  let used, others =
    List.partition
      (fun (id, _) -> Option.equal Int.equal t.used (Some id))
      (Ids.bindings (roots t))
  in
  List.concat_map (fun (id, _) -> all id) (used @ others)

let turns = 8

let read_pictures t =
  let unread = t.unread in
  t.unread <- [];
  List.iter
    (fun (id, (file, kept)) ->
      let side = if Float.compare kept 0. > 0 then kept else 100. in
      Ui.dispatch t.ui (Canvas (id, Read (file, kept, side, side))))
    (List.rev unread)

let rec settle t =
  for _ = 1 to turns do
    Eio.Fiber.yield ()
  done;
  if not (Ui.is_idle t.ui) then (
    Ui.flush t.ui;
    Ui.dispatch t.ui Applied;
    let activated = t.activated in
    t.activated <- [];
    List.iter
      (fun id ->
        Option.iter
          (fun active -> Ui.dispatch t.ui (Click active))
          (Option.bind (Ids.find_opt id t.nodes) (fun n -> n.active)))
      (List.rev activated);
    let unsized = t.unsized in
    t.unsized <- [];
    List.iter
      (fun (id, width, height) ->
        Ui.dispatch t.ui (Canvas (id, Sized (width *. em, height *. em, em))))
      (List.rev unsized);
    let unseen = t.unseen in
    t.unseen <- [];
    List.iter
      (fun (id, (top, bottom)) ->
        Ui.dispatch t.ui (Canvas (id, Seen (top, bottom))))
      (List.rev unseen);
    let unviewed = t.unviewed in
    t.unviewed <- [];
    List.iter
      (fun (id, total) -> Ui.dispatch t.ui (In_view (id, [ (0, total) ])))
      (List.rev unviewed);
    if t.reads then read_pictures t;
    settle t)

let read_slowly t f =
  t.reads <- false;
  Fun.protect ~finally:(fun () -> t.reads <- true) f;
  read_pictures t;
  settle t

let absent t what =
  invalid_arg
    (Printf.sprintf "Guitype.Headless: no %s on the screen:\n%s" what (screen t))

let find t what f =
  match List.find_map f (on_screen t) with
  | Some found -> found
  | None -> absent t what

let send t (event : Native.event) =
  (match event with
  | Canvas (id, Pressed _) -> t.held <- Some id
  | Canvas (_, Let_go) ->
      t.held <- None;
      t.carried <- None
  | Canvas
      ( _,
        ( Sized _ | Moved _ | Key _ | Focused _ | Scrolled _ | Read _ | Seen _
        | Pressed_secondary _ | Carried _ | Taken _ | Put_down _ | Left_it
        | Carried_off ) )
  | Click _ | Change _ | Close _ | Toggle _ | Select _ | Answer _ | Chosen _
  | Placed _ | Pointer _ | Edited _ | Applied | Received _ | In_window _
  | Live _ | In_view _ ->
      ());
  Ui.dispatch t.ui (In_window (window_of t (Ui.id_of event)));
  Ui.dispatch t.ui event;
  settle t

let press t text =
  let rec says (_, n) =
    String.equal n.text text
    || List.exists
         (fun id ->
           match Ids.find_opt id t.nodes with
           | None | Some { kind = "button" | "checkbox"; _ } -> false
           | Some n -> says (id, n))
         (children n)
  in
  let pressed (id, n) =
    match n.kind with
    | ("button" | "item") when n.enabled && String.equal n.text text ->
        Some (Native.Click id)
    | "tile" when says (id, n) -> Some (Native.Click id)
    | "checkbox" when n.enabled && String.equal n.text text ->
        n.checked <- not n.checked;
        Some (Native.Toggle (id, n.checked))
    | "canvas" when n.enabled ->
        List.find_map
          (fun (drawn : Drawing.text) ->
            if String.equal drawn.text text then
              Some (Native.Canvas (id, Pressed (drawn.at.x, drawn.at.y, 1)))
            else None)
          n.drawn
    | "alert" | "asked menu" ->
        Option.map
          (fun i -> Native.Answer (id, i))
          (List.find_index (String.equal text) n.lines)
    | _ -> None
  in
  let tipped (_id, n) =
    String.equal n.kind "canvas" && n.enabled && String.equal n.note text
  in
  match List.find_opt tipped (on_screen t) with
  | Some (id, _) ->
      send t (Canvas (id, Pressed (0., 0., 1)));
      send t (Canvas (id, Let_go))
  | None -> (
      let asked (_id, n) =
        String.equal n.kind "alert" || String.equal n.kind "asked menu"
      in
      match
        List.find_map pressed (List.rev (List.filter asked (on_screen t)))
      with
      | Some event -> send t event
      | None -> send t (find t (Printf.sprintf "%S to press" text) pressed))

let escaped t =
  let query id =
    let rec within id =
      match Ids.find_opt id t.nodes with
      | None -> None
      | Some n when String.equal n.kind "query" -> Some (id, n)
      | Some n -> List.find_map within (children n)
    in
    Option.bind (within id) (fun (id, n) ->
        if String.equal n.text "" then None else Some (id, n))
  in
  Ids.fold
    (fun id n found ->
      match n.kind with
      | "palette" when n.shown -> (
          match query id with
          | Some (query, n) ->
              n.text <- "";
              Some (Native.Change (query, ""))
          | None -> Some (Native.Close id))
      | ("dropdown" | "popover") when n.shown -> Some (Native.Close id)
      | _ -> found)
    t.nodes None

let shortcut t name =
  let over = if String.equal name (Key.name Escape) then escaped t else None in
  let own (_, name', id) =
    if String.equal name name' then Some (Native.Click id) else None
  in
  match over with
  | Some event -> send t event
  | None -> (
      let used, others =
        List.partition
          (fun (window, _, _) -> Option.equal Int.equal t.used (Some window))
          t.shortcuts
      in
      match List.find_map own (used @ others) with
      | Some event -> send t event
      | None -> absent t ("shortcut " ^ name))

let key t (key : Key.t) =
  let hears kind =
    match key with
    | Escape -> false
    | Up | Down | Enter -> true
    | Left | Right | Page_up | Page_down | Home | End | Backspace | Delete
    | Char _ | Command _ ->
        String.equal kind "canvas" || String.equal kind "backdrop"
  in
  let takes kind (id, n) =
    if String.equal n.kind kind && n.enabled && n.hears_keys && hears kind then
      Some (Native.Canvas (id, Key key))
    else None
  in
  let takers =
    List.find_map (fun kind -> List.find_map (takes kind) (on_screen t))
  in
  match takers [ "canvas"; "field"; "query"; "backdrop" ] with
  | Some event -> send t event
  | None -> absent t ("canvas that takes " ^ Key.name key)

let point_at t (what : Components.Canvas.pointer) ~x ~y =
  let is_carrying = Option.is_some t.carried in
  let event : Native.canvas_event =
    match what with
    | Pressed -> Pressed (x, y, 1)
    | Double_pressed -> Pressed (x, y, 2)
    | Secondary_pressed -> Pressed_secondary (x, y)
    | Dragged -> Moved (x, y)
    | Released -> Let_go
    | Scrolled by -> Scrolled (x, y, by)
  in
  let pointed =
    find t "canvas" (fun (id, n) ->
        if
          (String.equal n.kind "canvas"
          || (String.equal n.kind "backdrop" && n.points))
          && n.enabled
        then Some (Native.Canvas (id, event))
        else None)
  in
  match what with
  | Dragged when is_carrying -> ()
  | Pressed | Double_pressed | Secondary_pressed | Dragged | Released
  | Scrolled _ ->
      send t pointed

let let_go t f =
  match t.carried with
  | None -> absent t "part carried"
  | Some id ->
      f id;
      send t (Canvas (id, Let_go))

let put_down t ~x ~y =
  let_go t (fun id -> send t (Canvas (id, Put_down (x, y))))

let carry t (what : Components.Canvas.carried) =
  let id =
    find t "canvas that takes what is carried" (fun (id, n) ->
        if n.takes then Some id else None)
  in
  match what with
  | Taken { x; y } ->
      let_go t ignore;
      send t (Canvas (id, Taken (x, y)))
  | (Over _ | Away) when Option.is_none t.carried -> absent t "part carried"
  | Over { x; y } -> send t (Canvas (id, Carried (x, y)))
  | Away -> send t (Canvas (id, Carried_off))

let press_at t ~x ~y =
  send t
    (find t "canvas" (fun (id, n) ->
         let width, height = n.size in
         if String.equal n.kind "canvas" && n.enabled then
           Some
             (Native.Canvas
                (id, Pressed (x *. width *. em, y *. height *. em, 1)))
         else None))

let scroll t ~top ~bottom =
  send t
    (find t "canvas" (fun (id, n) ->
         if String.equal n.kind "canvas" then (
           n.seen <- Some (top, bottom);
           Some (Native.Canvas (id, Seen (top, bottom))))
         else None))

let view t ~first ~upto =
  send t
    (find t "grid" (fun (id, n) ->
         if String.equal n.kind "grid" then
           Some (Native.In_view (id, [ (first, upto) ]))
         else None))

let resize t ~width =
  send t
    (find t "canvas" (fun (id, n) ->
         if String.equal n.kind "canvas" then (
           let height = snd n.size in
           n.across <- Some width;
           n.size <- (width, height);
           Some (Native.Canvas (id, Sized (width *. em, height *. em, em))))
         else None))

let fold t =
  let id =
    find t "sidebar" (fun (id, n) ->
        if String.equal n.kind "sidebar" then Some id else None)
  in
  Option.iter
    (fun n ->
      let children = n.children in
      n.children <- n.aside;
      n.aside <- children)
    (Ids.find_opt id t.nodes);
  settle t

let slide t value =
  send t
    (find t "slider" (fun (id, n) ->
         if String.equal n.kind "slider" && n.enabled then
           Some
             (Native.Select
                (id, Float.to_int (Float.round (value *. Native.slider_steps))))
         else None))

let edit t ?(label = "") text =
  let rec holds row id =
    Int.equal row id
    || List.exists
         (fun (parent, n) ->
           List.exists (Int.equal id) n.children && holds row parent)
         (Ids.bindings t.nodes)
  in
  let in_row id =
    List.exists
      (fun (field, row_label) ->
        Option.fold (Ids.find_opt row_label t.nodes) ~none:false ~some:(fun l ->
            String.equal l.text label)
        && holds field id)
      t.form_rows
  in
  let edited (id, n) =
    if
      String.equal n.kind "field"
      && n.enabled
      && (String.equal n.note label
         || ((not (String.equal label "")) && in_row id))
      || (String.equal n.kind "query" && String.equal label "")
    then Some (id, n)
    else None
  in
  let id, n = find t (Printf.sprintf "field %S" label) edited in
  n.text <- text;
  send t (Change (id, text))

let submit t =
  send t
    (find t "a text area that submits" (fun (_, n) ->
         if String.equal n.kind "text area" && n.keys >= 0 then
           Some (Native.Click n.keys)
         else None))

let write t ?from ?upto text =
  let id, n =
    find t "text area" (fun (id, n) ->
        if String.equal n.kind "text area" then Some (id, n) else None)
  in
  let size = String.length text in
  let upto = Option.value upto ~default:(Option.value from ~default:size) in
  let from = Option.value from ~default:upto in
  n.text <- text;
  send t (Edited (id, 0, text, from, upto))

let on_line t line what event =
  let found (id, n) =
    if String.equal n.kind "alert" then None
    else
      Option.bind
        (List.find_index (String.equal line) n.lines)
        (fun index -> event id n index)
  in
  send t (find t (Printf.sprintf "%S to %s" line what) found)

let select t line =
  on_line t line "select" (fun id n index ->
      match n.kind with
      | "asked menu" -> Some (Native.Answer (id, index))
      | "menu" ->
          gone t id;
          Some (Native.Select (id, index))
      | ("list" | "sidebar" | "choice" | "submenu" | "table" | "tabs")
        when n.enabled ->
          n.selected <- index;
          Some (Native.Select (id, index))
      | _ -> None)

let menu_on t line =
  on_line t line "open the menu of" (fun _id n index ->
      if n.keys >= 0 then Some (Native.Select (n.keys, index)) else None)

let double_press t text =
  let id, (at : Drawing.point) =
    find t (Printf.sprintf "%S to press" text) (fun (id, n) ->
        if not (String.equal n.kind "canvas" && n.enabled) then None
        else
          List.find_map
            (fun (drawn : Drawing.text) ->
              if String.equal drawn.text text then Some (id, drawn.at) else None)
            n.drawn)
  in
  List.iter
    (fun presses ->
      send t (Canvas (id, Pressed (at.x, at.y, presses)));
      send t (Canvas (id, Let_go)))
    [ 1; 2 ]

let close t title =
  send t
    (find t (Printf.sprintf "window %S" title) (fun (id, n) ->
         match n.kind with
         | ("window" | "skin window" | "palette" | "popover" | "dropdown")
           when String.equal n.text title ->
             Some (Native.Close id)
         | _ -> None))

let use t title =
  let id, active =
    find t (Printf.sprintf "window %S" title) (fun (id, n) ->
        match n.kind with
        | "window" when String.equal n.text title -> Some (id, n.active)
        | _ -> None)
  in
  t.used <- Some id;
  Option.iter (fun active -> send t (Click active)) active

let point t events =
  let id =
    find t "pixels" (fun (id, n) ->
        if String.equal n.kind "pixels" then Some id else None)
  in
  List.iter (fun (what, x, y) -> send t (Pointer (id, what, x, y))) events

let click t ~x ~y = point t [ (Native.Pressed, x, y); (Released, x, y) ]

let shift_click t ~x ~y =
  point t [ (Native.Pressed_with_shift, x, y); (Released, x, y) ]

let drop t files ~x ~y =
  point t [ (Native.Dropped, x, y) ];
  let id =
    find t "pixels" (fun (_id, n) ->
        if String.equal n.kind "pixels" && n.drops >= 0 then Some n.drops
        else None)
  in
  send t (Chosen (id, files))

let drag t ~from:(x, y) ~to_:(x', y') =
  point t [ (Native.Pressed, x, y); (Moved, x', y'); (Released, x', y') ]

let type_key t c =
  let id =
    find t "skin window" (fun (_id, n) ->
        if String.equal n.kind "skin window" then Some n.keys else None)
  in
  send t (Canvas (id, Key (Char c)))

let choose_files t files =
  send t
    (find t "file panel" (fun (id, n) ->
         if String.equal n.kind "panel" then Some (Native.Chosen (id, files))
         else None))

let receive t ~from ~name fields =
  send t
    (Received
       (Native.message_received, { sender = ""; program = from; name; fields }))

let kept () : System.settings =
  let flags = Hashtbl.create 8 and texts = Hashtbl.create 8 in
  let read kept name default =
    Option.value (Hashtbl.find_opt kept name) ~default
  in
  let write kept name value = Ok (Hashtbl.replace kept name value) in
  {
    flag = read flags;
    set_flag = write flags;
    text = read texts;
    set_text = write texts;
  }

let run app f =
  Eio.Switch.run @@ fun sw ->
  let applied = ref (fun (_ : Native.op) -> ()) in
  Ui.within ~sw ~apply:(List.iter (fun op -> !applied op)) ~settings:(kept ())
  @@ fun ui ->
  let t =
    {
      ui;
      nodes = Ids.empty;
      shortcuts = [];
      unsized = [];
      unseen = [];
      unviewed = [];
      unread = [];
      reads = true;
      form_rows = [];
      front = None;
      used = None;
      held = None;
      carried = None;
      activated = [];
    }
  in
  applied := apply t;
  let dispose =
    Reactive.create_root (fun dispose ->
        app ();
        dispose)
  in
  settle t;
  Fun.protect ~finally:dispose (fun () -> f t)

let live t event =
  send t
    (find t "live view" (fun (id, n) ->
         if String.equal n.kind "live view" then Some (Native.Live (id, event))
         else None))
