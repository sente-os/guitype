type id = int
type font = Plain | Bold | Fixed | Heading | Title
type alignment = Left | Center | Right

type spacing =
  | Default
  | Small
  | Half_item
  | No_spacing
  | Window_spacing
  | Ems of float

type align = Unaligned | Start | Middle | Finish
type alert = Info | Idea | Warning | Stop
type icon_kind = Icon_file | Icon_type | Icon_picture | Icon_none
type arrow = Back | Forward | Up
type place = Drag | Menu | Minimize | Resize

type side_line =
  | Side_heading of string
  | Side_entry of icon_kind * string * string

type canvas = {
  keys : bool;
  hovers : bool;
  scrolls : bool;
  wider : bool;
  taller : bool;
  points : bool;
  takes : bool;
}

type text_size = Body_size | Heading_size | Title_size
type tone = Text_tone | Muted_tone | Link_tone
type selection = Usual_selection | Always_selected | Never_selected

type span = {
  from : int;
  upto : int;
  size : text_size;
  bold : bool;
  italic : bool;
  fixed : bool;
  tone : tone;
}

type text_command = Cut | Copy | Paste | Select_all
type media_symbol = Skip_back | Play_pause | Stop_symbol | Skip_forward
type media_state = Media_playing | Media_paused | Media_stopped

type canvas_event =
  | Sized of float * float * float
  | Pressed of float * float * int
  | Moved of float * float
  | Key of Key.t
  | Focused of bool
  | Scrolled of float * float * float
  | Read of string * float * float * float
  | Seen of float * float
  | Pressed_secondary of float * float
  | Carried of float * float
  | Taken of float * float
  | Put_down of float * float
  | Left_it
  | Let_go
  | Carried_off

type mark =
  | Piece of int * int * int * int * int * int * int
  | Fill of int * int * int * int * int
  | Write of int * int * int * int * bool * string

type op =
  | Window_create of id * spacing * bool * bool * bool
  | Window_set_title of id * string
  | Window_show of id * float * float
  | Window_destroy of id
  | Label_create of id * font * alignment * bool * bool * float option
  | Button_create of id * string
  | Text_field_create of
      id * string * bool * bool * (string * Drawing.path) option
  | Group_create of id * bool * spacing
  | Set_text of id * string
  | Insert of id * int * id
  | Take_out of id * id
  | Remove of id
  | Checkbox_create of id * string
  | Set_checked of id * bool
  | Set_enabled of id * bool
  | Scroll_create of id * bool * spacing * bool * bool * bool
  | Item_create of id * bool
  | Pages_create of id
  | Set_page of id * int
  | Progress_create of id
  | Set_value of id * float
  | Paragraph_create of id * selection
  | Glue_create of id
  | Grid_create of id * float * spacing
  | Icon_create of id * float
  | Set_icon of id * icon_kind * string
  | Tabs_create of id
  | Add_tab of id * string * id * spacing
  | Toolbar_create of id
  | Tool_button_create of id * arrow
  | Menu_button_create of id
  | Set_toolbar of id * id
  | Add_shortcut of id * Key.shortcut * id
  | Focus of id
  | List_create of id * bool * id * bool
  | Set_items of id * side_line list
  | Set_selected of id * int
  | Separator_create of id * string
  | Menu_create of id * string
  | Menu_item_create of id * Key.shortcut option
  | Menu_separator_create of id
  | Add_menu_item of id * id
  | Add_menu of id * id
  | Add_settings of id * id
  | Add_program_item of id * id
  | Details_create of id * float * float
  | Details_add of id * id * id
  | Set_pictures of id * (string * float) list
  | Alert_show of id * id * alert * string * string list
  | Panel_show of id * id * bool * string * string
  | Accept_drops of id * id
  | Set_margin of id * spacing * spacing * spacing * spacing
  | Palette_create of id * spacing * float * float * Drawing.color option
  | Palette_show of id * bool
  | Popover_create of id * spacing
  | Popover_show of id * float * float * float * float
  | Popover_dismiss of id
  | Canvas_create of id * canvas
  | Set_canvas_size of id * float * float
  | Canvas_scroll of id * float * float
  | Menu_show of id * id * int * string list * int
  | Set_drawing of id * Drawing.shape list
  | Make_default of id
  | Form_create of id
  | Form_add of id * id * id * bool
  | Choice_create of id * bool
  | Set_choices of id * string list
  | Table_create of id * (string * float) list
  | Set_rows of id * string list list
  | Dialog_dismiss of id
  | Skin_window_create of id * id
  | Pixel_canvas_create of id
  | Set_pixel_canvas of id * int * int * int
  | Set_place of id * place * int * int * int * int
  | Add_picture of id * int * int * int * string
  | Drop_picture of id * int
  | Set_pixels of id * mark list
  | Slider_create of id * bool * int * float * int
  | Save_panel_show of id * id * string * string * string
  | Menu_ask of id * (string * bool) list
  | Window_full_screen of id * bool
  | Text_area_create of id * bool * id * bool * string * int * float
  | Set_text_area of id * int * string * int * int
  | Set_spans of id * int * span list
  | Text_command of id * text_command
  | Set_tips of id * (Drawing.rect * string) list
  | Set_frame of id * float * float * float * float * align * align
  | Search_field_create of
      id * string * float * bool * bool * id option * id option
  | Backdrop_create of id * canvas
  | Media_button_create of
      id * media_symbol * Drawing.path list * bool * bool * int
  | Set_media_state of id * media_state
  | Menu_choice_create of id * string
  | Window_front of id
  | Grid_columns of id * int
  | Split_create of id * bool * float list
  | Wrap_create of id * spacing
  | Live_create of id
  | Set_live of id * int * int * int * int
  | Clear_live of id
  | Set_cursor of id * Live.cursor
  | Dropdown_create of
      id * id * float * Drawing.color option * float * bool * Drawing.color
  | Dropdown_show of id * bool
  | Set_field_colors of id * Drawing.color * Drawing.color * Drawing.color
  | Grid_part of id * int * int option list * bool
  | Tell_active of id * id
  | Tinted_create of id * Color.t * Color.t * Color.t * Color.t
  | Carry of id * float * float * float * float
  | Window_at of id * float * float

let shortcut_name : Key.shortcut -> string = function
  | Escape -> Key.name Escape
  | Command key -> System.command (Key.name key)
  | Shift_command key -> System.command ("Shift+" ^ Key.name key)

let arrow_name = function Back -> "Back" | Forward -> "Forward" | Up -> "Up"

let describe = function
  | Window_create (id, _, _, _, _) -> Some (Printf.sprintf "%d window" id)
  | Window_set_title (id, title) -> Some (Printf.sprintf "%d title %S" id title)
  | Label_create (id, _, _, _, _, _) -> Some (Printf.sprintf "%d label" id)
  | Button_create (id, _) -> Some (Printf.sprintf "%d button" id)
  | Text_field_create (id, label, _, _, _) ->
      Some (Printf.sprintf "%d text field %S" id label)
  | Group_create (id, _, _) -> Some (Printf.sprintf "%d group" id)
  | Tinted_create (id, _, _, _, _) -> Some (Printf.sprintf "%d tinted" id)
  | Carry (id, _, _, _, _) -> Some (Printf.sprintf "%d carried" id)
  | Window_at (id, x, y) -> Some (Printf.sprintf "%d at %g, %g" id x y)
  | Checkbox_create (id, label) ->
      Some (Printf.sprintf "%d checkbox %S" id label)
  | Scroll_create (id, _, _, _, _, _) -> Some (Printf.sprintf "%d scroll" id)
  | Item_create (id, _) -> Some (Printf.sprintf "%d item" id)
  | Pages_create id -> Some (Printf.sprintf "%d pages" id)
  | Slider_create (id, _, _, _, _) -> Some (Printf.sprintf "%d slider" id)
  | Progress_create id -> Some (Printf.sprintf "%d progress" id)
  | Paragraph_create (id, _) -> Some (Printf.sprintf "%d paragraph" id)
  | Glue_create id -> Some (Printf.sprintf "%d glue" id)
  | Grid_create (id, _, _) -> Some (Printf.sprintf "%d grid" id)
  | Grid_columns (id, most) ->
      Some (Printf.sprintf "%d at most %d columns" id most)
  | Grid_part (id, total, places, _) ->
      Some
        (Printf.sprintf "%d of %d: %s" id total
           (String.concat " "
              (List.map (Option.fold ~none:"spare" ~some:Int.to_string) places)))
  | Icon_create (id, _) -> Some (Printf.sprintf "%d icon" id)
  | Set_icon (id, _, source) -> Some (Printf.sprintf "%d icon %S" id source)
  | Tabs_create id -> Some (Printf.sprintf "%d tabs" id)
  | Add_tab (id, label, child, _) ->
      Some (Printf.sprintf "%d tab %S %d" id label child)
  | Toolbar_create id -> Some (Printf.sprintf "%d toolbar" id)
  | Tool_button_create (id, arrow) ->
      Some (Printf.sprintf "%d tool button %s" id (arrow_name arrow))
  | Menu_button_create id -> Some (Printf.sprintf "%d menu button" id)
  | Add_shortcut (_, shortcut, id) ->
      Some (Printf.sprintf "%d shortcut %s" id (shortcut_name shortcut))
  | List_create (id, _, _, _) -> Some (Printf.sprintf "%d list" id)
  | Set_items (id, items) ->
      Some
        (Printf.sprintf "%d items %s" id
           (String.concat ", "
              (List.map
                 (function
                   | Side_heading text -> "[" ^ text ^ "]"
                   | Side_entry (_, _, text) -> text)
                 items)))
  | Separator_create (id, label) ->
      Some (Printf.sprintf "%d separator %S" id label)
  | Table_create (id, _) -> Some (Printf.sprintf "%d table" id)
  | Set_rows (id, rows) ->
      Some
        (Printf.sprintf "%d rows %s" id
           (String.concat ", "
              (List.map
                 (fun cells -> "[" ^ String.concat " | " cells ^ "]")
                 rows)))
  | Menu_create (id, title) -> Some (Printf.sprintf "%d menu %S" id title)
  | Menu_item_create (id, _) -> Some (Printf.sprintf "%d menu item" id)
  | Menu_separator_create id -> Some (Printf.sprintf "%d menu separator" id)
  | Add_settings (_, id) -> Some (Printf.sprintf "%d settings" id)
  | Details_create (id, _, _) -> Some (Printf.sprintf "%d details" id)
  | Details_add _ -> None
  | Set_pictures (id, files) ->
      Some (Printf.sprintf "%d pictures %d" id (List.length files))
  | Alert_show (id, _, _, text, buttons) ->
      Some
        (Printf.sprintf "%d alert %S %s" id text (String.concat ", " buttons))
  | Panel_show (id, _, _, title, _) ->
      Some (Printf.sprintf "%d panel %S" id title)
  | Save_panel_show (id, _, title, _, _) ->
      Some (Printf.sprintf "%d save panel %S" id title)
  | Menu_ask (id, items) ->
      Some
        (Printf.sprintf "%d menu %s" id
           (String.concat ", " (List.map fst items)))
  | Accept_drops (_, id) -> Some (Printf.sprintf "%d drops" id)
  | Palette_create (id, _, _, _, _) -> Some (Printf.sprintf "%d palette" id)
  | Search_field_create (id, _, _, _, _, _, _) ->
      Some (Printf.sprintf "%d query" id)
  | Palette_show (id, shown) ->
      Some
        (Printf.sprintf "%d palette %s" id
           (if shown then "shown" else "dismissed"))
  | Popover_create (id, _) -> Some (Printf.sprintf "%d popover" id)
  | Popover_show (id, left, top, _, _) ->
      Some (Printf.sprintf "%d popover shown at %g, %g" id left top)
  | Popover_dismiss id -> Some (Printf.sprintf "%d popover dismissed" id)
  | Dropdown_create (id, under, _, _, _, _, _) ->
      Some (Printf.sprintf "%d dropdown under %d" id under)
  | Dropdown_show (id, shown) ->
      Some
        (Printf.sprintf "%d dropdown %s" id
           (if shown then "shown" else "dismissed"))
  | Set_field_colors _ -> None
  | Form_create id -> Some (Printf.sprintf "%d form" id)
  | Form_add _ -> None
  | Choice_create (id, _) -> Some (Printf.sprintf "%d choice" id)
  | Set_choices (id, texts) ->
      Some (Printf.sprintf "%d choices %s" id (String.concat ", " texts))
  | Canvas_create (id, _) -> Some (Printf.sprintf "%d canvas" id)
  | Backdrop_create (id, _) -> Some (Printf.sprintf "%d backdrop" id)
  | Media_button_create (id, _, _, _, _, _) ->
      Some (Printf.sprintf "%d media button" id)
  | Set_media_state _ -> None
  | Menu_choice_create (id, title) ->
      Some (Printf.sprintf "%d menu choice %S" id title)
  | Set_canvas_size (id, width, height) ->
      Some (Printf.sprintf "%d canvas %g by %g ems" id width height)
  | Canvas_scroll (id, top, bottom) ->
      Some (Printf.sprintf "%d canvas shows %g to %g" id top bottom)
  | Menu_show (id, answer, _, _, _) ->
      Some (Printf.sprintf "%d menu, %d picked" id answer)
  | Set_drawing (id, shapes) ->
      let text : Drawing.shape -> string option = function
        | Text { text; _ } -> Some text
        | Fill _ | Stroke _ | Field _ | Button _ | Image _ | Icon _ | Gradient _
        | Pixels _ | Tab_row _ ->
            None
      in
      let moves : Drawing.shape -> bool = function
        | Pixels _ -> true
        | Text _ | Fill _ | Stroke _ | Field _ | Button _ | Image _ | Icon _
        | Gradient _ | Tab_row _ ->
            false
      in
      if List.exists moves shapes then None
      else
        Some
          (Printf.sprintf "%d drawing %S" id
             (String.concat " " (List.filter_map text shapes)))
  | Skin_window_create (id, keys) ->
      Some (Printf.sprintf "%d skin window, %d keys" id keys)
  | Pixel_canvas_create id -> Some (Printf.sprintf "%d pixels" id)
  | Set_pixel_canvas _ | Set_place _ | Add_picture _ | Drop_picture _
  | Set_pixels _ ->
      None
  | Add_menu_item _ | Add_menu _ | Add_program_item _ | Dialog_dismiss _ -> None
  | Text_area_create (id, _, _, _, _, _, _) ->
      Some (Printf.sprintf "%d text area" id)
  | Set_text_area (id, _, _, from, upto) ->
      Some (Printf.sprintf "%d text set, %d to %d selected" id from upto)
  | Set_spans _ | Text_command _ | Set_tips _ -> None
  | Split_create (id, _, _) -> Some (Printf.sprintf "%d split" id)
  | Wrap_create (id, _) -> Some (Printf.sprintf "%d wrap" id)
  | Live_create id -> Some (Printf.sprintf "%d live view" id)
  | Set_live _ | Clear_live _ | Set_cursor _ -> None
  | Window_full_screen _ | Window_front _ | Tell_active _ | Set_toolbar _
  | Focus _ | Make_default _ | Set_selected _ | Set_margin _ | Set_frame _ ->
      None
  | Set_text (id, text) -> Some (Printf.sprintf "%d text %S" id text)
  | Set_page (id, page) -> Some (Printf.sprintf "%d page %d" id page)
  | Set_value (id, value) -> Some (Printf.sprintf "%d value %.2f" id value)
  | Window_show _ | Window_destroy _ | Insert _ | Take_out _ | Remove _
  | Set_checked _ | Set_enabled _ ->
      None

let slider_steps = 1000.
let no_window : id = -1
let opened : id = 0
let reopened : id = -1
let settings_asked : id = -2
let quit_asked : id = -3
let tray_clicked : id = -4
let message_received : id = -5

type pointer =
  | Pressed
  | Moved
  | Released
  | Scrolled
  | Double_clicked
  | Resized
  | Pressed_with_shift
  | Pressed_with_command
  | Dropped

type received = {
  sender : string;
  program : string;
  name : string;
  fields : Message.t;
}

type event =
  | Click of id
  | Change of id * string
  | Close of id
  | Toggle of id * bool
  | Select of id * int
  | Answer of id * int
  | Chosen of id * string list
  | Placed of id * float * float * float * float
  | Canvas of id * canvas_event
  | Pointer of id * pointer * int * int
  | Edited of id * int * string * int * int
  | Applied
  | Received of id * received
  | In_window of id
  | Live of id * Live.event
  | In_view of id * (int * int) list

type about = {
  name : string;
  version : string;
  description : string;
  maker : string;
  since : int;
}

type started = Started | Already_running | Unavailable | Unsupported
