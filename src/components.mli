module View : sig
  type t

  val focus : t -> unit
end

type text = string Reactive.accessor list

type children = View.t Reactive.accessor list

type spacing =
  | Default
  | Small
  | Half_item
  | No_spacing
  | Window_spacing
  | Ems of float

module Frame : sig
  type length =
    | Exactly of float
    | At_least of float
    | At_most of float
    | Between of float * float
    | Fill

  type align = Left | Center | Right
  type valign = Top | Middle | Bottom

  val make :
    ?width:length Reactive.accessor ->
    ?height:length Reactive.accessor ->
    ?align:align Reactive.accessor ->
    ?valign:valign Reactive.accessor ->
    children:children ->
    unit ->
    View.t
end

module Menu : sig
  type t

  type entry

  type shortcut = Command of char | Shift_command of char

  val make : title:string Reactive.fixed -> children:entry Reactive.fixed list -> unit -> t

  module Item : sig
    val make :
      ?shortcut:shortcut Reactive.fixed ->
      ?enabled:bool Reactive.accessor ->
      ?checked:bool Reactive.accessor ->
      on_click:(unit -> unit) ->
      children:text ->
      unit ->
      entry
  end

  module Separator : sig
    val make : unit -> entry
  end
end

module Window : sig
  type key = Left_arrow | Right_arrow | Up_arrow | Down_arrow | Char of char

  type shortcut =
    | Escape
    | Command of key

  val make :
    ?size:(float * float) Reactive.fixed ->
    ?margin:spacing Reactive.fixed ->
    ?toolbar:View.t Reactive.fixed ->
    ?shortcuts:(shortcut * (unit -> unit)) list Reactive.fixed ->
    ?menus:Menu.t list Reactive.fixed ->
    ?program_menu:Menu.entry list Reactive.fixed ->
    ?resizable:bool Reactive.fixed ->
    ?full_screen:bool Reactive.accessor ->
    ?on_settings:(unit -> unit) ->
    ?on_drop:(string list -> unit) ->
    title:string Reactive.accessor ->
    on_close:(unit -> unit) ->
    children:children ->
    unit ->
    unit

  val while_ : bool Reactive.accessor -> (unit -> unit) -> unit
end

module Label : sig
  val make :
    ?truncate:bool Reactive.fixed ->
    ?fill:bool Reactive.fixed ->
    children:text ->
    unit ->
    View.t
end

module Heading : sig
  val make : children:text -> unit -> View.t
end

module Title : sig
  val make : children:text -> unit -> View.t
end

module Paragraph : sig
  val make : children:text -> unit -> View.t
end

module Icon : sig
  type source = Drawing.icon =
    | File of string
    | Type of string
    | Picture of string

  val make :
    size:float Reactive.fixed -> source:source Reactive.accessor -> unit -> View.t
end

module Pixel_canvas : sig
  type box = { x : int; y : int; width : int; height : int }

  type mark =
    | Piece of { picture : Picture.t; from : box; x : int; y : int }
    | Fill of Color.t * box
    | Write of { text : string; color : Color.t; x : int; y : int; width : int; right : bool }

  type held = Alone | Shift | Command

  type pointer = Pressed of held | Moved | Released | Scrolled | Double_clicked

  val make :
    width:int Reactive.accessor ->
    height:int Reactive.accessor ->
    ?scale:int Reactive.accessor ->
    ?drag:box Reactive.accessor ->
    ?menu:box Reactive.accessor ->
    ?minimize:box Reactive.accessor ->
    ?resize:box Reactive.accessor ->
    ?on_resize:(width:int -> height:int -> unit) ->
    ?on_drop:(string list -> x:int -> y:int -> unit) ->
    drawing:mark list Reactive.accessor ->
    on_pointer:(pointer -> x:int -> y:int -> unit) ->
    unit ->
    View.t
end

module Skin_window : sig
  val make :
    ?menus:Menu.t list Reactive.fixed ->
    ?shortcuts:(Window.shortcut * (unit -> unit)) list Reactive.fixed ->
    ?on_drop:(string list -> unit) ->
    ?on_key:(char -> unit) ->
    title:string Reactive.accessor ->
    on_close:(unit -> unit) ->
    children:children ->
    unit ->
    unit
end

module Details : sig
  type item

  val make : children:item Reactive.fixed list -> unit -> View.t

  module Item : sig
    val make : name:string Reactive.accessor -> children:text -> unit -> item
  end

  module Control : sig
    val make : name:string Reactive.accessor -> children:children -> unit -> item
  end
end

module Form : sig
  type field

  val make : children:field Reactive.fixed list -> unit -> View.t

  module Field : sig
    val make :
      label:string Reactive.accessor ->
      ?top:bool Reactive.fixed ->
      children:children ->
      unit ->
      field
  end
end

module Button : sig
  val make :
    ?enabled:bool Reactive.accessor ->
    ?default:bool Reactive.fixed ->
    on_click:(unit -> unit) ->
    children:text ->
    unit ->
    View.t
end

module Checkbox : sig
  val make :
    ?enabled:bool Reactive.accessor ->
    checked:bool Reactive.accessor ->
    on_toggle:(bool -> unit) ->
    ?children:text ->
    unit ->
    View.t
end

module Text_field : sig
  val make :
    ?label:string Reactive.fixed ->
    ?enabled:bool Reactive.accessor ->
    text:string Reactive.accessor ->
    on_change:(string -> unit) ->
    unit ->
    View.t
end

module Text_area : sig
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

  type value = {
    text : string;
    from : int;
    upto : int;
  }

  val make :
    value:value Reactive.accessor ->
    ?spans:span list Reactive.accessor ->
    ?field:bool Reactive.fixed ->
    on_change:(value -> unit) ->
    unit ->
    View.t

  val cut : View.t -> unit

  val copy : View.t -> unit
  val paste : View.t -> unit
  val select_all : View.t -> unit
end

module Time_field : sig
  type time = { hour : int; minute : int }

  val make :
    ?enabled:bool Reactive.accessor ->
    ?clock:Locale.clock Reactive.accessor ->
    time:time Reactive.accessor ->
    on_change:(time -> unit) ->
    unit ->
    View.t
end

module Choice : sig
  val make :
    choices:(string * 'a) list Reactive.accessor ->
    chosen:('a -> bool) Reactive.accessor ->
    on_choose:('a -> unit) ->
    unit ->
    View.t
end

module Progress : sig
  val make : value:float Reactive.accessor -> unit -> View.t
end

module Slider : sig
  type thumb = Block | Triangle

  val steps : float

  val make :
    ?thumb:thumb Reactive.fixed ->
    ?color:Color.t Reactive.fixed ->
    ?thickness:float Reactive.fixed ->
    ?enabled:bool Reactive.accessor ->
    value:float Reactive.accessor ->
    on_change:(float -> unit) ->
    unit ->
    View.t
end

module Media_buttons : sig
  type state = Playing | Paused | Stopped
  type button = Previous | Play_pause | Stop | Next

  val make :
    state:state Reactive.accessor ->
    ?previous:bool Reactive.accessor ->
    ?next:bool Reactive.accessor ->
    on_press:(button -> unit) ->
    unit ->
    View.t
end

module Palette : sig
  val make :
    ?margin:spacing Reactive.fixed ->
    ?top:float Reactive.fixed ->
    shown:bool Reactive.accessor ->
    on_dismiss:(unit -> unit) ->
    children:children ->
    unit ->
    unit
end

module Popover : sig
  val make :
    ?margin:spacing Reactive.fixed ->
    at:App.frame option Reactive.accessor ->
    on_dismiss:(unit -> unit) ->
    children:children ->
    unit ->
    unit
end

module Canvas : sig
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

  val make :
    width:float Reactive.accessor ->
    height:(Drawing.size -> float) Reactive.accessor ->
    ?grows:growth Reactive.fixed ->
    draw:(Drawing.size -> 'a Drawing.t list) Reactive.accessor ->
    ?enabled:bool Reactive.accessor ->
    ?visible:(Drawing.size -> Drawing.rect option) Reactive.accessor ->
    ?on_press:('a -> unit) ->
    ?on_release:(unit -> unit) ->
    ?on_double_press:('a -> unit) ->
    ?on_hover:('a option -> unit) ->
    ?on_pointer:(pointer -> Drawing.point -> unit) ->
    ?on_key:(key -> unit) ->
    ?on_focus:(bool -> unit) ->
    ?on_scroll:(float -> unit) ->
    ?tip:('a -> string) ->
    unit ->
    View.t

  val picture : width:float -> height:float -> 'a Drawing.t list -> Picture.t
end

module Search_field : sig
  val make :
    ?hint:string Reactive.fixed ->
    ?size:float Reactive.fixed ->
    ?border:bool Reactive.fixed ->
    text:string Reactive.accessor ->
    on_change:(string -> unit) ->
    ?on_key:(Canvas.key -> unit) ->
    ?on_press:(unit -> unit) ->
    unit ->
    View.t
end

module Tools : sig
  type 'a tool = { value : 'a; tip : string; draw : 'area. Drawing.rect -> 'area Drawing.t list }

  val make :
    tools:'a tool list list Reactive.fixed ->
    ?labelled:bool Reactive.fixed ->
    ?size:float Reactive.fixed ->
    ?picture:float Reactive.fixed ->
    ?apart:float Reactive.fixed ->
    lit:('a -> bool) Reactive.accessor ->
    on_press:('a -> unit) ->
    unit ->
    View.t
end

module Month : sig
  val make :
    today:Ptime.date Reactive.accessor ->
    selected:Ptime.date Reactive.accessor ->
    ?marks:(Ptime.date -> Color.t list) Reactive.accessor ->
    ?first_weekday:Ptime.weekday Reactive.accessor ->
    on_select:(Ptime.date -> unit) ->
    unit ->
    View.t

  val shift : Ptime.date -> int -> Ptime.date

  val same : Ptime.date -> Ptime.date -> bool

  val days : first_weekday:Ptime.weekday -> Ptime.date -> Ptime.date list
end

module Pages : sig
  val make : shown:int Reactive.accessor -> children:children -> unit -> View.t
end

module Tabs : sig
  type tab

  module Tab : sig
    val make :
      title:string Reactive.fixed ->
      ?margin:spacing Reactive.fixed ->
      children:children ->
      unit ->
      tab
  end

  val make :
    selected:int Reactive.accessor ->
    on_select:(int -> unit) ->
    children:tab Reactive.fixed list ->
    unit ->
    View.t
end

module Scroll : sig
  val make :
    ?document:bool Reactive.fixed ->
    ?margin:spacing Reactive.fixed ->
    ?border:bool Reactive.fixed ->
    ?fitted:bool Reactive.fixed ->
    children:children ->
    unit ->
    View.t
end

module Sidebar : sig
  type 'a line =
    | Heading of string
    | Entry of { icon : Icon.source; text : string; value : 'a }

  val make :
    lines:'a line list Reactive.accessor ->
    selected:('a -> bool) Reactive.accessor ->
    on_select:('a -> unit) ->
    unit ->
    View.t
end

module List_view : sig
  val make :
    lines:'a Sidebar.line list Reactive.accessor ->
    selected:('a -> bool) Reactive.accessor ->
    on_select:('a -> unit) ->
    unit ->
    View.t
end

module Separator : sig
  val make : ?label:string Reactive.fixed -> unit -> View.t
end

module Table : sig
  type column = { title : string; width : float }

  type 'a row = {
    cells : string list;
    value : 'a;
  }

  val make :
    columns:column list Reactive.fixed ->
    rows:'a row list Reactive.accessor ->
    selected:('a -> bool) Reactive.accessor ->
    on_select:('a option -> unit) ->
    unit ->
    View.t
end

module Glue : sig
  val make : unit -> View.t
end

module Row : sig
  val make :
    ?spacing:spacing Reactive.fixed ->
    ?margin:spacing Reactive.fixed ->
    ?margin_left:spacing Reactive.fixed ->
    ?margin_top:spacing Reactive.fixed ->
    ?margin_right:spacing Reactive.fixed ->
    ?margin_bottom:spacing Reactive.fixed ->
    children:children ->
    unit ->
    View.t
end

module Column : sig
  val make :
    ?spacing:spacing Reactive.fixed ->
    ?margin:spacing Reactive.fixed ->
    ?margin_left:spacing Reactive.fixed ->
    ?margin_top:spacing Reactive.fixed ->
    ?margin_right:spacing Reactive.fixed ->
    ?margin_bottom:spacing Reactive.fixed ->
    children:children ->
    unit ->
    View.t
end

module Backdrop : sig
  val make :
    draw:(Drawing.size -> 'a Drawing.t list) Reactive.accessor ->
    ?on_press:('a -> unit) ->
    ?on_pointer:(Canvas.pointer -> Drawing.point -> unit) ->
    ?on_key:(Canvas.key -> unit) ->
    children:children ->
    unit ->
    View.t
end

module Show : sig
  val make :
    when_:bool Reactive.accessor ->
    children:(unit -> View.t) Reactive.fixed list ->
    unit ->
    View.t
end

module Match : sig
  val make :
    value:'a Reactive.accessor ->
    children:('a -> View.t) Reactive.fixed list ->
    unit ->
    View.t
end

module For : sig
  type layout =
    | Vertical
    | Horizontal
    | Grid of float

  val make :
    ?layout:layout Reactive.fixed ->
    ?spacing:spacing Reactive.fixed ->
    key:('a -> string) Reactive.fixed ->
    each:'a list Reactive.accessor ->
    children:('a Reactive.accessor -> View.t) Reactive.fixed list ->
    unit ->
    View.t
end

module Tile : sig
  val make :
    ?icon:Icon.source Reactive.accessor ->
    on_click:(unit -> unit) ->
    children:children ->
    unit ->
    View.t

  module Name : sig
    val make : children:text -> unit -> View.t
  end

  module Text : sig
    val make : children:text -> unit -> View.t
  end
end

module Navigator : sig
  val make : children:children -> unit -> View.t

  module Back : sig
    val make : ?enabled:bool Reactive.accessor -> on_click:(unit -> unit) -> unit -> View.t
  end

  module Forward : sig
    val make : ?enabled:bool Reactive.accessor -> on_click:(unit -> unit) -> unit -> View.t
  end

  module Up : sig
    val make : ?enabled:bool Reactive.accessor -> on_click:(unit -> unit) -> unit -> View.t
  end

  module Place : sig
    val make : children:text -> unit -> View.t
  end
end
