(** The views a program is made of, and its windows. Each [make] makes its view
    at once, inside {!App.run} or {!Headless.run}: elsewhere it raises
    [Invalid_argument]. A view lasts until its owner, as {!Reactive} says, is
    disposed. A [Derived] accessor is followed, so the view changes with it; a
    fixed value is read once. Sizes are in ems unless said otherwise. *)

(** A view. *)
module View : sig
  type t

  val focus : t -> unit
  (** Gives the view the keyboard, or the field of one made around a field. A
      {!Search_field}'s text is selected, so that what is typed replaces it.

      @raise Invalid_argument outside {!App.run}. *)

  val asking : t -> (unit -> 'a) -> 'a
  (** Runs [f], and what it asks by {!Dialog}, in it or in the fibers it forks,
      is asked by the window the view is in. A question no window's button, menu
      or key led to is otherwise asked by the window last used, though it is of
      another. *)
end

type text = string Reactive.accessor list
(** A text, in pieces written one after another. *)

type children = View.t Reactive.accessor list
(** Views; where one view is wanted, several are stacked in a column. *)

(** Room between views or around them: the system's default, small or half an
    item's spacing, none, a window's margin, or so many ems. *)
type spacing =
  | Default
  | Small
  | Half_item
  | No_spacing
  | Window_spacing
  | Ems of float

(** How big a view may be, and where it sits in the room it is given. *)
module Frame : sig
  (** A length in ems: exactly, at least, at most, between, or all the room
      there is. *)
  type length =
    | Exactly of float
    | At_least of float
    | At_most of float
    | Between of float * float
    | Fill

  type align = Drawing.align = Left | Center | Right
  type valign = Top | Middle | Bottom

  val make :
    ?width:length Reactive.accessor ->
    ?height:length Reactive.accessor ->
    ?align:align Reactive.accessor ->
    ?valign:valign Reactive.accessor ->
    children:children ->
    unit ->
    View.t
  (** The children, held to [width] and [height] and placed by [align] and
      [valign] in what room is left; what is not given is the view's own. A
      frame in a frame is one: what the outer gives, and the rest of the
      inner's.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A menu of a window's menu bar. *)
module Menu : sig
  type t

  type entry
  (** An item of a menu. *)

  val make :
    title:string Reactive.fixed ->
    children:entry Reactive.fixed list ->
    unit ->
    t
  (** A menu of that title holding the entries.

      @raise Invalid_argument outside {!App.run}. *)

  module Item : sig
    val make :
      ?shortcut:Key.shortcut Reactive.fixed ->
      ?enabled:bool Reactive.accessor ->
      ?checked:bool Reactive.accessor ->
      on_click:(unit -> unit) ->
      children:text ->
      unit ->
      entry
    (** An item saying the text, which calls [on_click] when chosen or its
        shortcut is pressed. It is marked while [checked].

        @raise Invalid_argument
          if the shortcut is [Escape], which is a window's, or outside
          {!App.run}. *)
  end

  module Separator : sig
    val make : unit -> entry
    (** A line between items.

        @raise Invalid_argument outside {!App.run}. *)
  end

  module Choice : sig
    val make :
      ?enabled:bool Reactive.accessor ->
      title:string Reactive.fixed ->
      choices:(string * 'a) list Reactive.accessor ->
      chosen:('a -> bool) Reactive.accessor ->
      on_choose:('a -> unit) ->
      unit ->
      entry
    (** A submenu of that title, its items the choices' texts, as they change,
        the first that is [chosen] marked. [on_choose] is given the choice
        chosen. It is enabled while [enabled], always unless given.

        @raise Invalid_argument outside {!App.run}. *)
  end
end

(** A window. *)
module Window : sig
  val make :
    ?size:(float * float) Reactive.fixed ->
    ?at:Drawing.point Reactive.fixed ->
    ?margin:spacing Reactive.fixed ->
    ?toolbar:View.t Reactive.fixed ->
    ?shortcuts:(Key.shortcut * (unit -> unit)) list Reactive.fixed ->
    ?menus:Menu.t list Reactive.fixed ->
    ?program_menu:Menu.entry list Reactive.fixed ->
    ?resizable:bool Reactive.fixed ->
    ?document:bool Reactive.fixed ->
    ?max_width:float Reactive.fixed ->
    ?max_height:float Reactive.fixed ->
    ?full_screen:bool Reactive.accessor ->
    ?on_settings:(unit -> unit) ->
    ?on_drop:(string list -> unit) ->
    ?on_active:(unit -> unit) ->
    title:string Reactive.accessor ->
    on_close:(unit -> unit) ->
    children:children ->
    unit ->
    unit
  (** A window, shown at [size] in ems. It is no larger than its content allows,
      and its content no wider than [max_width] and no taller than [max_height]
      ems, its margin aside: the window grows no further. One the person cannot
      resize is as large as its content, and follows it as it changes.

      The first window of a run is a main one, and so is each given
      [program_menu], [menus] or [on_settings], as a browser's windows are: it
      has the menu bar, with the program menu (About, Quit) and [menus]. Every
      window's place, and its size if the person can change it, is kept between
      runs: the main ones' as one, each opened a step from the one last used,
      and another's under the title it first shows with. Given [at], a place on
      the screen, its content's top left corner is there instead, or as near as
      it is wholly on the screen. [program_menu]'s items go in the program menu,
      which {!Navigator.Menu} moves into a button, and [on_settings] adds its
      Settings… item, Command+comma. [on_active] is called whenever the window
      becomes the one in use, as it does when it opens. A [shortcuts] key calls
      its function. [toolbar] sits under the menu bar, and [on_drop] is given
      the files dropped on the window. It has a window's margin, is resizable,
      and fills the screen while [full_screen], unless told otherwise. A
      [document] window, for what is browsed or edited in it, has a resize knob
      at its bottom right corner, and a scroll bar that reaches the corner stops
      short of it. Only it and a main one have a zoom button. [on_close] is
      called when the person closes it, or the program is asked to quit; the
      window stays until it is disposed.

      @raise Invalid_argument outside {!App.run}. *)

  val opener : (close:(unit -> unit) -> unit) -> unit -> unit
  (** [opener make] is what opens a window from a menu item or a button, as a
      program's settings: call it once, where the program's windows are made,
      and what it gives whenever the window is asked for. It calls [make] to
      make the window, which [close] disposes of, or, while it is open, brings
      it to the front and makes it active, from behind others or minimised.

      @raise Invalid_argument outside {!App.run}. *)

  val while_ : bool Reactive.accessor -> (unit -> unit) -> unit
  (** For a window that is open because of what the program is doing, as one
      that fills the screen; one the person asks for is {!opener}'s. Calls
      [make] whenever [shown] turns true, to make windows, and disposes them
      when it turns false.

      @raise Invalid_argument outside {!App.run}. *)

  val to_front : bool Reactive.accessor -> unit
  (** Brings the windows {!while_} made for [shown] to the front and makes them
      active, as {!opener} does by itself: setting [shown] to true again changes
      nothing. [shown] is the accessor {!while_} was given, itself: another that
      answers alike brings none.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A line of text. *)
module Label : sig
  val make :
    ?truncate:bool Reactive.fixed ->
    ?fill:bool Reactive.fixed ->
    ?align:Drawing.align Reactive.fixed ->
    children:text ->
    unit ->
    View.t
  (** The text in the plain font. If [truncate], it may be narrower than its
      text, which is then cut with an ellipsis. Unless [fill] is false, it takes
      the width it is given, in which the text keeps to [align], left unless
      given.

      @raise Invalid_argument outside {!App.run}. *)
end

module Heading : sig
  val make :
    ?align:Drawing.align Reactive.fixed ->
    ?size:float Reactive.fixed ->
    children:text ->
    unit ->
    View.t
  (** The text in the system's bold font, [size] times as large as the person
      has it, 1.2 unless given, kept to [align] in the width it is given, left
      unless given.

      @raise Invalid_argument outside {!App.run}. *)
end

module Title : sig
  val make :
    ?align:Drawing.align Reactive.fixed ->
    ?size:float Reactive.fixed ->
    children:text ->
    unit ->
    View.t
  (** The text as a {!Heading}, 1.8 times as large unless [size] is given, cut
      with an ellipsis if it is too long.

      @raise Invalid_argument outside {!App.run}. *)
end

module Paragraph : sig
  type size = Body | Heading | Title

  (** The text's own colour, a fainter one, or a link's. *)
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
  (** How the bytes [from] to [upto] are written. *)

  val make :
    ?spans:span list Reactive.accessor ->
    ?selectable:bool Reactive.fixed ->
    children:text ->
    unit ->
    View.t
  (** The text, wrapped to the width it is given, styled by [spans], which
      follow each other from its start, styling all of it. [selectable] is
      whether it can be selected and copied: unless given, it can, except on a
      {!Backdrop}.

      @raise Invalid_argument outside {!App.run}. *)
end

module Icon : sig
  type source = Drawing.icon =
    | File of string
    | Type of string
    | Picture of string

  val make :
    size:float Reactive.fixed ->
    source:source Reactive.accessor ->
    unit ->
    View.t
  (** The icon, [size] pixels square at a 12-pixel font, scaled with the
      system's.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A view drawn pixel by pixel, each shown as a square of the screen's, as a
    skinned program draws. *)
module Pixel_canvas : sig
  type box = { x : int; y : int; width : int; height : int }
  (** A rectangle of the canvas, in its pixels. *)

  (** A mark on the canvas, in its pixels: the [from] part of a picture with its
      top left at [x], [y]; a box filled; or a text, its baseline left at [x],
      [y] or ending there if [right], cut to [width]. *)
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

  (** What was held while the pointer was pressed. *)
  type held = Alone | Shift | Command

  (** What the pointer did. [Scrolled]'s [y] is how far, and which way. *)
  type pointer =
    | Pressed of held
    | Moved
    | Released
    | Scrolled
    | Double_clicked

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
  (** A canvas [width] by [height] pixels, each [scale] of the screen's square,
      1 unless given, showing the marks in order on black. [on_pointer] hears
      the pointer, at a pixel of the canvas; moves are heard while it is
      pressed, from pixel to pixel. In a {!Skin_window}, pressing [drag] moves
      the window, and the windows held to the main one with it, and pressing it
      twice is [Double_clicked]; pressing [menu], or the secondary button
      anywhere, opens the window's menu; [minimize] minimises every skin window;
      and dragging [resize] calls [on_resize] with the size asked for, in
      pixels. [on_drop] is given the files dropped, and where.

      @raise Invalid_argument outside {!App.run}. *)
end

(** What a program draws elsewhere, shown as it changes, as a web page is from
    its engine. *)
module Live_view : sig
  val make :
    frame:Live.frame option Reactive.accessor ->
    ?cursor:Live.cursor Reactive.accessor ->
    on_event:(Live.event -> unit) ->
    unit ->
    View.t
  (** A view that takes all the room it is given and shows [frame] from its top
      left, a pixel of it to a pixel of the screen, on the document's colour.
      Each frame given is shown, the same memory drawn in again too, if the
      record is a new one; a frame its memory has no room for is not. [on_event]
      hears all that the pointer and the keyboard do to it, which it takes when
      it is pressed or given the focus, Tab among the keys. A key with the
      Command key held is the window's, if one of its shortcuts or menus has it,
      and else the view's, cut, copy, paste and select all too.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A window with no border, drawn by the program, as Winamp's are. *)
module Skin_window : sig
  val make :
    ?menus:Menu.t list Reactive.fixed ->
    ?shortcuts:(Key.shortcut * (unit -> unit)) list Reactive.fixed ->
    ?on_drop:(string list -> unit) ->
    ?on_key:(Key.t -> unit) ->
    title:string Reactive.accessor ->
    on_close:(unit -> unit) ->
    children:children ->
    unit ->
    unit
  (** A window as large as its content, which moves the skin windows hanging
      below it as it grows taller. Its menu, opened from a {!Pixel_canvas},
      holds [menus] above About and Quit. [on_key] hears each key pressed with
      no modifier. Each skin window but the main one is put back where it was,
      by its title. [shortcuts], [on_drop], [title] and [on_close] are as
      {!Window.make} says.

      @raise Invalid_argument outside {!App.run}. *)
end

(** Names beside their values, a row each. *)
module Details : sig
  type item

  val make :
    ?width:float Reactive.fixed ->
    ?names:float Reactive.fixed ->
    children:item Reactive.fixed list ->
    unit ->
    View.t
  (** The items, their names in a column and their values beside them: [width]
      ems across, 17 unless given, and the names' column [names] at the least,
      5.5 unless given, or as wide as the longest.

      @raise Invalid_argument outside {!App.run}. *)

  module Item : sig
    val make : name:string Reactive.accessor -> children:text -> unit -> item
    (** A name and its value, a text that wraps.

        @raise Invalid_argument outside {!App.run}. *)
  end

  module Control : sig
    val make :
      name:string Reactive.accessor -> children:children -> unit -> item
    (** A name and a view beside it.

        @raise Invalid_argument outside {!App.run}. *)
  end
end

(** Fields, each with its label on its left. *)
module Form : sig
  type field

  val make : children:field Reactive.fixed list -> unit -> View.t
  (** The fields, their labels right-aligned in a column.

      @raise Invalid_argument outside {!App.run}. *)

  module Field : sig
    val make :
      label:string Reactive.accessor ->
      ?top:bool Reactive.fixed ->
      children:children ->
      unit ->
      field
    (** The view with its label, level with its middle, or with its top if
        [top].

        @raise Invalid_argument outside {!App.run}. *)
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
  (** A button saying the text, which calls [on_click] when pressed. The
      [default] button is pressed by Enter, too.

      @raise Invalid_argument outside {!App.run}. *)
end

module Checkbox : sig
  val make :
    ?enabled:bool Reactive.accessor ->
    checked:bool Reactive.accessor ->
    on_toggle:(bool -> unit) ->
    ?children:text ->
    unit ->
    View.t
  (** A checkbox showing [checked], labelled by the text. [on_toggle] is given
      the state the person sets it to.

      @raise Invalid_argument outside {!App.run}. *)
end

module Text_field : sig
  val make :
    ?label:string Reactive.fixed ->
    ?hidden:bool Reactive.fixed ->
    ?enabled:bool Reactive.accessor ->
    text:string Reactive.accessor ->
    on_change:(string -> unit) ->
    ?on_key:(Key.t -> unit) ->
    unit ->
    View.t
  (** A one-line field showing [text], with [label] on its left. [on_change] is
      given the text after each edit. If [hidden], what is typed is shown as
      dots, as a password is. Given [on_key], the up and down arrows and Enter
      go to it rather than the field.

      @raise Invalid_argument outside {!App.run}. *)
end

(** Text to read and edit, styled in parts. Places in it are bytes. *)
module Text_area : sig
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
  (** A text, and the bytes [from] to [upto] selected; the cursor is where they
      meet. *)

  val make :
    value:value Reactive.accessor ->
    ?spans:span list Reactive.accessor ->
    ?field:bool Reactive.fixed ->
    on_change:(value -> unit) ->
    ?on_submit:(unit -> unit) ->
    ?border:bool Reactive.fixed ->
    ?placeholder:string Reactive.fixed ->
    ?lines:int Reactive.fixed ->
    ?column:float Reactive.fixed ->
    unit ->
    View.t
  (** An editable text showing [value], styled by [spans], which follow each
      other from its start, styling all of it. [on_change] is given the value
      whenever the text or the selection changes; a value given while the
      person's edit is unheard is passed over. It is a page with the text in a
      column in its middle, [column] ems wide, 38 unless given, or, if [field],
      a framed field [lines] tall, 4 unless given, as wide as it is let be, with
      no scroll bar, scrolled to the cursor. Given [on_submit], Enter calls it,
      after [on_change] has the text, in place of a new line, which Shift+Enter
      makes. A field is framed unless [border] is false. [placeholder] is
      written, faint, while it is empty.

      @raise Invalid_argument outside {!App.run}. *)

  val cut : View.t -> unit
  (** Cuts the selection to the clipboard.

      @raise Invalid_argument outside {!App.run}. *)

  val copy : View.t -> unit
  (** Copies the selection to the clipboard.

      @raise Invalid_argument outside {!App.run}. *)

  val paste : View.t -> unit
  (** Puts the clipboard's text in place of the selection.

      @raise Invalid_argument outside {!App.run}. *)

  val select_all : View.t -> unit
  (** Selects the whole text.

      @raise Invalid_argument outside {!App.run}. *)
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
  (** A field showing [time] as [clock] writes it, [System] unless given. The
      person types each part, steps it with the arrow keys or the wheel, or
      picks a half hour from its menu; [on_change] is given each time that
      differs.

      @raise Invalid_argument outside {!App.run}. *)
end

module Choice : sig
  val make :
    ?fitted:bool Reactive.fixed ->
    choices:(string * 'a) list Reactive.accessor ->
    chosen:('a -> bool) Reactive.accessor ->
    on_choose:('a -> unit) ->
    unit ->
    View.t
  (** A pop-up menu of the choices' texts, showing the first that is [chosen].
      [on_choose] is given the value of the one the person picks. It takes what
      width there is, or, if [fitted], as in a toolbar, what the widest choice
      needs, whichever is shown.

      @raise Invalid_argument outside {!App.run}. *)
end

module Progress : sig
  val make : value:float Reactive.accessor -> unit -> View.t
  (** A bar filled to the value, 0 to 1.

      @raise Invalid_argument outside {!App.run}. *)
end

module Slider : sig
  type thumb = Block | Triangle

  val make :
    ?thumb:thumb Reactive.fixed ->
    ?thumb_color:Color.t Reactive.fixed ->
    ?color:Color.t Reactive.fixed ->
    ?thickness:float Reactive.fixed ->
    ?enabled:bool Reactive.accessor ->
    value:float Reactive.accessor ->
    on_change:(float -> unit) ->
    unit ->
    View.t
  (** A slider at the value, 0 to 1, unless the person is dragging it. Its bar
      is [thickness] ems, 0.65 unless given, filled with [color] up to its
      [thumb], a [Block] unless given; a [Triangle] is in [thumb_color],
      MediaPlayer's red unless given. [on_change] is given each value as it is
      dragged, in thousandths.

      @raise Invalid_argument outside {!App.run}. *)
end

(** Previous, play or pause, stop and next, joined, as MediaPlayer's, each with
    its {!Sign}, and in the middle of what room is left. *)
module Media_buttons : sig
  type state = Playing | Paused | Stopped
  type button = Previous | Play_pause | Stop | Next

  val make :
    state:state Reactive.accessor ->
    buttons:button list Reactive.fixed ->
    ?color:Color.t Reactive.fixed ->
    ?enabled:(button -> bool) Reactive.accessor ->
    on_press:(button -> unit) ->
    unit ->
    View.t
  (** The [buttons], in their order, joined, as MediaPlayer's are: play shows
      pause while [Playing] and play otherwise, the one that holds lit in
      [color], MediaPlayer's green unless given. A button is enabled while
      [enabled] says so, every one unless given. [on_press] is given the button
      pressed.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A window above all others, as a launcher's, centred across the screen. *)
module Palette : sig
  val make :
    ?margin:spacing Reactive.fixed ->
    ?top:float Reactive.fixed ->
    ?radius:float Reactive.fixed ->
    ?covering:Drawing.color Reactive.fixed ->
    shown:bool Reactive.accessor ->
    on_dismiss:(unit -> unit) ->
    children:children ->
    unit ->
    unit
  (** The children, shown while [shown], [top] of the way down the screen, 0.2
      unless given. Its search field has the keyboard, its text selected; the up
      and down arrows, Enter, and Command with Enter or 1 to 9, go to its canvas
      that takes keys. [on_dismiss] is called when it loses the focus, or on
      Escape once its search field is empty; Escape empties it first.

      Its corners are rounded by [radius] points, square unless given. Where the
      system cannot show through a window, they show what was behind them when
      it opened, and [on_dismiss] is called when another workspace is shown.
      Nothing of the children is to be nearer a corner than [radius].

      One [covering] lies exactly over the window it was opened from, in that
      colour, its children as large, and above that window alone.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A window above all others, under a place on the screen, as a tray item's. *)
module Popover : sig
  val make :
    ?margin:spacing Reactive.fixed ->
    at:Drawing.rect option Reactive.accessor ->
    on_dismiss:(unit -> unit) ->
    children:children ->
    unit ->
    unit
  (** The children, shown while [at] is a frame on the screen: centred under it,
      or above it if there is no room below. [on_dismiss] is called on Escape,
      or when it loses the focus other than to a press on [at]. Command+comma
      asks for the settings, as {!App.on_settings} hears.

      @raise Invalid_argument outside {!App.run}. *)
end

(** What drops down from a view, as what a field suggests or what a button tells
    of, over all else in the window. *)
module Dropdown : sig
  val make :
    under:View.t Reactive.fixed ->
    ?radius:float Reactive.fixed ->
    ?outline:Drawing.color option Reactive.fixed ->
    ?outline_width:float Reactive.fixed ->
    ?background:Drawing.color Reactive.fixed ->
    ?keyboard:bool Reactive.fixed ->
    shown:bool Reactive.accessor ->
    on_dismiss:(unit -> unit) ->
    children:children ->
    unit ->
    unit
  (** The children, while [shown], under the view, their left sides in line, or
      above it if there is no room below. The keyboard stays where it was, so
      what picks one of them by a key is the view's to say. [on_dismiss] is
      called on Escape, before any shortcut of the window's, on a press in the
      window other than on the view, and when the window is no longer the active
      one.

      Given a [radius], in points, they go on from the view as one panel: as
      wide as it, right under it whatever the room, their lower corners rounded
      by as much, and round them a line in [outline], of [outline_width] points,
      the panel's own grey and 1 unless given, or none if it is [None]. The
      corners are filled with [background], the panel's colour unless given.
      [on_dismiss] is then called when the view moves too.

      With [keyboard], [false] unless given, it takes the keyboard as it opens,
      as what a button drops down to be typed in does; {!View.focus} says which
      of the children has it. [on_dismiss] is then called when the dropdown
      loses the keyboard, other than to a press on the view.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A view the program draws. *)
module Canvas : sig
  (** Whether it is its width, or may grow wider, or wider and taller. *)
  type growth = Fixed | Wide | Both

  (** What the pointer did: pressed, pressed twice, moved while pressed or let
      go where no area is; pressed with the secondary button or the wheel turned
      so far, wherever it is. *)
  type pointer =
    | Pressed
    | Double_pressed
    | Secondary_pressed
    | Dragged
    | Released
    | Scrolled of float

  (** What the pointer does with a part it carries: it is over this canvas,
      leaves it, or lets go of the part on it. *)
  type carried = Over of Drawing.point | Away | Taken of Drawing.point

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
    ?on_key:(Key.t -> unit) ->
    ?on_focus:(bool -> unit) ->
    ?on_scroll:(float -> unit) ->
    ?on_size:(Drawing.size -> unit) ->
    ?tip:('a -> string) ->
    ?carries:Drawing.rect option Reactive.accessor ->
    ?on_put_down:(Drawing.point -> unit) ->
    ?on_carried:(carried -> unit) ->
    unit ->
    View.t
  (** A canvas [width] ems wide and [height] of its size ems tall, growing as
      [grows] says, [Wide] unless given. It shows what [draw] gives for its
      size, drawn again when that size or what [draw] read changes.

      Pressing an area calls [on_press] with its value, or [on_double_press] if
      it is pressed twice and given; elsewhere the pointer goes to [on_pointer],
      which hears the secondary button and the wheel over an area too.
      [on_release] hears the pointer let go, [on_hover] the area it is over, and
      [tip] gives an area's tool tip. Given [on_key], the canvas takes the
      keyboard when pressed; [on_focus] hears it come and go. [on_scroll] hears
      the wheel while it has the keyboard, or always given [on_pointer].
      [on_size] hears each size it is laid out at. [visible] gives the part to
      scroll into view, when what it read changes and not for a new size: a
      canvas that grows or shrinks with its width stays as far down as it was.
      While it is not [enabled], it is not pressed and takes no keys.

      Once [carries] is a part of the canvas while the pointer is pressed, a
      picture of that part, on a card with round corners, goes with the pointer,
      over every window, until it lets go, and [on_pointer] hears no more
      [Dragged]. Each canvas of the program given [on_carried], this one too,
      hears it while the pointer is over it, whichever canvas it is from. Let go
      over none of them, [on_put_down] is given the place on the screen of the
      part's top left corner. [Released] comes before [Taken], and after
      [on_put_down].

      @raise Invalid_argument outside {!App.run}. *)

  val picture : width:float -> height:float -> 'a Drawing.t list -> Picture.t
  (** The shapes drawn on the panel's colour in a picture [width] by [height]
      pixels, at the screen's density. It draws on a thread of its own, so it is
      called in a fiber.

      @raise Invalid_argument if [width] or [height] is not positive. *)
end

module Empty : sig
  val make :
    ?document:bool Reactive.fixed ->
    title:string Reactive.accessor ->
    hint:string Reactive.accessor ->
    unit ->
    View.t
  (** What a page shows when it has nothing to: [title] in bold and [hint] under
      it, each wrapped and centred in all the room it is given, in a muted text
      colour, on the document's colour if [document], else the panel's, as a
      search that found nothing.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A field to type a search in. *)
module Search_field : sig
  val make :
    ?hint:string Reactive.fixed ->
    ?size:float Reactive.fixed ->
    ?border:bool Reactive.fixed ->
    ?background:Drawing.color Reactive.fixed ->
    ?color:Drawing.color Reactive.fixed ->
    ?hint_color:Drawing.color Reactive.fixed ->
    ?before:View.t Reactive.fixed ->
    ?after:View.t Reactive.fixed ->
    text:string Reactive.accessor ->
    on_change:(string -> unit) ->
    ?on_key:(Key.t -> unit) ->
    ?on_press:(unit -> unit) ->
    unit ->
    View.t
  (** A one-line field showing [text], or [hint] while it is empty, its font
      [size] times the plain one, 1 unless given, framed unless [border] is
      false. It is written in [color] on [background], the document's unless
      given, and its hint in [hint_color], between the two. [before] and [after]
      are in the frame with it, right at its two ends. [on_change] is given the
      text after each edit. Given [on_key], the up and down arrows and Enter go
      to it rather than the field. [on_press] is called when it is pressed.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A row of tool buttons the program draws, in groups. *)
module Tools : sig
  type 'a tool = {
    value : 'a;
    tip : string;
    draw : 'area. Drawing.rect -> 'area Drawing.t list;
  }
  (** A tool: its value, its tip, and how its picture is drawn in a frame. *)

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
  (** The tools, each [size] ems square, 2.1 unless given, its picture [picture]
      ems, at most [size], the groups [apart] ems apart with a line between, 0.9
      unless given. A tool that is [lit] looks pressed. If [labelled], each tip
      is written beside its tool rather than shown as a tool tip. [on_press] is
      given the value of the tool pressed.

      @raise Invalid_argument outside {!App.run}. *)
end

module Pages : sig
  val make : shown:int Reactive.accessor -> children:children -> unit -> View.t
  (** The child at [shown], counting from 0, alone; the others are kept.

      @raise Invalid_argument outside {!App.run}. *)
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
    (** A tab of that title, holding the children within [margin], [Default]
        unless given.

        @raise Invalid_argument outside {!App.run}. *)
  end

  val make :
    selected:int Reactive.accessor ->
    on_select:(int -> unit) ->
    children:tab Reactive.fixed list ->
    unit ->
    View.t
  (** The tabs, showing the one at [selected], counting from 0. [on_select] is
      given the tab the person picks.

      @raise Invalid_argument outside {!App.run}. *)
end

module Scroll : sig
  val make :
    ?document:bool Reactive.fixed ->
    ?margin:spacing Reactive.fixed ->
    ?border:bool Reactive.fixed ->
    ?fitted:bool Reactive.fixed ->
    ?follow:bool Reactive.fixed ->
    children:children ->
    unit ->
    View.t
  (** The children, scrolled up and down, within [margin]. If [follow], it keeps
      their end in view as they grow, while it was scrolled to the end. A
      [document], the default, has a document's colours and no margin unless
      given; otherwise it has the panel's and a window's margin. It is framed
      unless [border] is false; one neither framed nor a document shows its
      scroll bar only when the children are taller than it. If [fitted], it is
      as tall as its children, up to the most its {!Frame} allows or 55
      hundredths of the screen's height.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A list on a window's side, of places with their icons, under headings. *)
module Sidebar : sig
  type 'a line =
    | Heading of string
    | Entry of { icon : Icon.source; text : string; value : 'a }
    | Text of { text : string; value : 'a }  (** An entry with no icon. *)

  type short = { sign : Sign.t; tip : string; on_click : unit -> unit }
  (** A button with a sign on it, for where there is no room for its text. *)

  val make :
    ?resizable:bool Reactive.fixed ->
    lines:'a line list Reactive.accessor ->
    selected:('a -> bool) Reactive.accessor ->
    on_select:('a -> unit) ->
    ?on_menu:('a -> unit) ->
    ?foot:View.t Reactive.fixed ->
    ?folded_foot:short Reactive.fixed ->
    unit ->
    View.t
  (** The lines, with no frame, the first entry that is [selected] selected. An
      entry's text too long for the room ends in an ellipsis. [on_select] is
      given the value of the entry the person selects, and [on_menu] that of an
      entry pressed with the secondary button, which leaves the selection as it
      is: for a menu of what can be done to it, as {!Dialog.menu} shows.

      It is as wide as its longest line, unless [resizable]: then a divider on
      its right is dragged, as {!Split}'s, to 16 ems, or as far as that line
      needs up to 28, and too narrow for names it folds to its icons alone, each
      with its name as a tool tip and each heading a line. Pressing the divider
      twice folds and unfolds it, and folded it has a button to unfold it in
      place of the first line, where that is a [Heading]. What the person makes
      of it is kept between runs, one for the whole program. The divider is the
      line beside the page, so no {!Separator} is put there.

      A [resizable] one holds [foot] under its lines, within a window's margin
      and no wider than they are; a {!Frame} of [Fill] makes it as wide. It is
      for what is done from any of the places, as writing a new message is.
      Folded, the sidebar shows [folded_foot] in its place, or nothing if it is
      not given, and what [foot] does is then in a menu too.

      @raise Invalid_argument
        outside {!App.run}, given a [foot] and not [resizable], or a
        [folded_foot] and no [foot]. *)
end

module List_view : sig
  val make :
    lines:'a Sidebar.line list Reactive.accessor ->
    selected:('a -> bool) Reactive.accessor ->
    on_select:('a -> unit) ->
    ?on_menu:('a -> unit) ->
    unit ->
    View.t
  (** A {!Sidebar}, framed and with a scroll bar, as a list in a window's body.

      @raise Invalid_argument outside {!App.run}. *)
end

module Split : sig
  val make :
    ?vertical:bool Reactive.fixed ->
    ?weights:float list Reactive.fixed ->
    children:children ->
    unit ->
    View.t
  (** The children side by side, or one above another if [vertical], with a line
      between each two that the person drags to share the room. When the split
      grows or shrinks, each child takes the share of the change its weight
      gives it, 1 unless [weights] says otherwise; a child of weight 0 keeps its
      size.

      @raise Invalid_argument outside {!App.run}. *)
end

module Separator : sig
  val make : ?label:string Reactive.fixed -> unit -> View.t
  (** A line across a column, or down a row, with the label if given.

      @raise Invalid_argument outside {!App.run}. *)
end

(** Rows of text in columns, sorted by the first until the person sorts them by
    another. *)
module Table : sig
  type column = { title : string; width : float }
  (** A column: its title, and its width in ems, which the person may change. *)

  type 'a row = { cells : string list; value : 'a }
  (** A row: its cells' texts, a column each, and its value. *)

  val make :
    columns:column list Reactive.fixed ->
    rows:'a row list Reactive.accessor ->
    selected:('a -> bool) Reactive.accessor ->
    on_select:('a option -> unit) ->
    unit ->
    View.t
  (** The rows, the first that is [selected] selected. [on_select] is given the
      value of the row the person selects, or [None] when they select none.

      @raise Invalid_argument outside {!App.run}. *)
end

module Glue : sig
  val make : unit -> View.t
  (** Room that takes what space its row or column has left.

      @raise Invalid_argument outside {!App.run}. *)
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
  (** The children side by side, [spacing] apart, [Default] unless given, within
      [margin], none unless given; [margin_left] and the others, if given, are
      their side's instead.

      @raise Invalid_argument outside {!App.run}. *)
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
  (** The children one under another, as {!Row.make} spaces them.

      @raise Invalid_argument outside {!App.run}. *)
end

module Wrap : sig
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
  (** The children side by side while they fit in its width, and on as many
      lines as they need once they do not, each line from the left: a page's
      heading and its buttons, which a narrow window puts under it. A line's
      room goes first to whichever child needs least to show whole, so the
      buttons stay on one line and the heading is cut short. It is as narrow as
      its widest child, and spaced as {!Row.make} is, between lines too.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A drawing behind views. *)
module Backdrop : sig
  val make :
    draw:(Drawing.size -> 'a Drawing.t list) Reactive.accessor ->
    ?on_press:('a -> unit) ->
    ?on_pointer:(Canvas.pointer -> Drawing.point -> unit) ->
    ?on_key:(Key.t -> unit) ->
    ?on_size:(Drawing.size -> unit) ->
    children:children ->
    unit ->
    View.t
  (** The children over what [draw] gives, which is as large as they are, and
      grows only around what is placed in it by a {!Frame}'s [align] or
      [valign]. It hears the pointer, the keyboard and its size as
      {!Canvas.make} says; pressed without [on_press] or [on_pointer], it passes
      the press on.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A column in colours of the program's own, as a private window's toolbar. *)
module Tinted : sig
  val make :
    panel:Color.t Reactive.fixed ->
    panel_text:Color.t Reactive.fixed ->
    document:Color.t Reactive.fixed ->
    document_text:Color.t Reactive.fixed ->
    children:children ->
    unit ->
    View.t
  (** The children, one under another with no room between, on [panel]. In them
      {!Drawing.color}'s [Panel], [Panel_text], [Document] and [Document_text]
      are these and not the system's, for what is drawn, the tabs and buttons
      among it, and for {!Navigator}'s buttons. The system shades them for a
      light [panel]: on a dark one they shine. The system's own controls, and
      what opens in another window, as a menu does, keep the system's.

      @raise Invalid_argument outside {!App.run}. *)
end

(** The box to search in, the same in every program. *)
module Search : sig
  val make :
    ?hint:string Reactive.fixed ->
    text:string Reactive.accessor ->
    on_change:(string -> unit) ->
    ?on_key:(Key.t -> unit) ->
    unit ->
    View.t
  (** The system's text field, 16 ems wide unless its {!Frame} says otherwise,
      with a magnifying glass in it at the left and, until something is typed,
      its [hint], [Search] unless given. [on_change] and [on_key] are as
      {!Text_field}'s. What is found shows as it is typed; {!Search_panel} is
      the one with what it finds under it.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A search, and under it, in the same outline, what it found, as a launcher
    has it: for a {!Palette}, or [framed] over a drawing. *)
module Search_panel : sig
  (** What stands for an item or the search: an icon, or what [draw] gives in a
      square frame. *)
  type picture =
    | Icon of Icon.source
    | Drawn of { draw : 'area. Drawing.rect -> 'area Drawing.t list }

  type 'a item

  val item :
    ?detail:string ->
    ?note:string ->
    ?group:string ->
    picture:picture ->
    name:string ->
    'a ->
    'a item
  (** An item that stands for the value: [name] over [detail], and [note] at the
      end of the name's line. [group] is written over the first of the items one
      after another that have the same one. What is not given is left out. *)

  (** What is under the search: the items found, or a view of the program's, in
      their place. A [Body] is made anew only when its function is another one
      in memory. *)
  type 'a content = Items of 'a item list | Body of (unit -> View.t)

  (** Where the search's picture is: in a notch beside the field, or inside the
      field, over the items' pictures. The notch is a frame less tall open than
      the panel is shut, and the picture stays between the middles of the two,
      so that it does not move. A shape that looks off the middle of its square
      is moved in it by the program, which draws it. *)
  type place = Notch | Inside

  type style = {
    query_size : float;
    name_size : float;
    detail_size : float;  (** Of the notes, the keys and the footer too. *)
    heading_size : float;
    query_picture : float;  (** The side of the search's picture. *)
    item_picture : float;
    end_picture : float;  (** The side of what the selected item ends with. *)
    field_height : float;
    item_height : float;  (** Of an item with a detail. *)
    plain_height : float;  (** Of an item with none. *)
    heading_height : float;
    footer_height : float;
    padding : float;
        (** The room before a picture, between it and the text, and at the end
            of the line. *)
    gap : float;  (** The room around the selected item's ring. *)
    apart : float;  (** The least room between a text and what ends its line. *)
    frame : float;  (** How wide the panel is around the field and the items. *)
    corner : float;  (** The radius of the field's corners. *)
    leading : float;  (** The room between a name and its detail. *)
    ring_width : float;  (** None is drawn if it is 0. *)
    ring_corner : float;
    ring : Drawing.color;
    selected_fill : Drawing.color option;
    selected_text : Drawing.color;
    selected_muted : Drawing.color;  (** As [muted], of the selected item. *)
    selected_bold : bool;  (** Whether the selected item's name is bold. *)
    item_text : Drawing.color;  (** Of the other items' names. *)
    muted : Drawing.color;  (** Of the details, the notes and the keys. *)
    heading : Drawing.color;
    heading_bold : bool;
    footer : Drawing.color;
    sheet : Drawing.color;  (** Behind the field and the items. *)
    around : Drawing.color;  (** Of the panel round them. *)
    typed : Drawing.color;  (** Of the query. *)
    hint : Drawing.color;  (** Of the hint, while the query is empty. *)
    outline : Drawing.color option;
        (** Of the line round the field and the items; none if [None]. *)
    outline_width : float;
    panel_outline : Drawing.color option;
        (** Of the line round the panel; none if [None]. *)
    panel_outline_width : float;
    divider : Drawing.color option;
        (** Of a line under the field, on from the notch's lower edge. *)
    divider_width : float;
    under_picture : Drawing.color;
        (** Behind a search's picture that is a button, while the pointer is on
            it. *)
    under_picture_size : float;  (** Its side, at the most. *)
    under_picture_corner : float;
    cross : Drawing.color;  (** Of the cross that clears the query. *)
    cross_over : Drawing.color;  (** Of the cross while the pointer is on it. *)
    cross_size : float;  (** The side of its sign's square. *)
    under_cross : Drawing.color;
        (** Behind the cross while the pointer is on it. *)
    under_cross_size : float;
    under_cross_corner : float;
    picture_at : place;
  }
  (** How a search looks, its lengths in ems: a program gives one of the two
      below, or either [with] what it has otherwise, as
      [{ Search_panel.compact with padding = 1. }].

      Where things are follows from it, so that they stay in line whatever it
      says. The query is over the items' names, and the cross, the notes and the
      keys end in one line. The field begins one [padding] before the query, and
      the notch is what that leaves. The panel's corners go round the field's.
      The query is in the middle of its field, and nothing moves as the items
      come and go. Lengths are whole pixels, and texts are placed by what the
      system's font measures. A height too small for what it holds is as large
      as that, and a search's picture too large for its notch widens the items'
      column. A line that is drawn is a pixel wide at the least. *)

  val normal : style
  (** For a search that is what the window is for, as a launcher's. *)

  val compact : style
  (** For a search beside a window's content: the query is of the system's font
      size, and all else is smaller. *)

  (** What the selected item ends with: the sign of the Enter key, or a picture
      of the program's. *)
  type selected_end = Nothing | Arrow | Picture of picture

  val radius : ?style:style -> unit -> float
  (** The radius of its corners in pixels, for the {!Palette} it is in. The
      [style], here and below, is {!normal} unless given. *)

  val picture_left : ?style:style -> float -> float
  (** Where the pictures of the items begin at an em of so many pixels, from the
      left of the list or the [Body], for a [Body] to be in line with them. *)

  val picture_size : ?style:style -> float -> float
  (** How large they are. *)

  val text_left : ?style:style -> float -> float
  (** Where the items' names begin, which is where the query does. *)

  val text_right : ?style:style -> float -> float
  (** How far from the right of the list or the [Body] the items' lines end. *)

  val make :
    ?width:float Reactive.fixed ->
    ?framed:bool Reactive.fixed ->
    ?style:style Reactive.fixed ->
    ?picture:picture Reactive.accessor ->
    ?on_picture:(unit -> unit) ->
    ?picture_tip:string Reactive.accessor ->
    ?hint:string Reactive.fixed ->
    ?before:View.t Reactive.fixed ->
    ?after:View.t Reactive.fixed ->
    query:string Reactive.accessor ->
    on_query:(string -> unit) ->
    content:'a content Reactive.accessor ->
    same:('a -> 'a -> bool) Reactive.fixed ->
    ?note:string Reactive.accessor ->
    ?detail_cut:Drawing.cut Reactive.fixed ->
    ?selected_end:selected_end Reactive.fixed ->
    ?list_height:float Reactive.accessor ->
    ?numbered:bool Reactive.fixed ->
    ?footer:(string * Key.t option) list Reactive.accessor ->
    on_open:('a -> unit) ->
    ?on_alternate:('a -> unit) ->
    ?on_enter:(unit -> unit) ->
    ?on_select:('a option -> unit) ->
    ?on_hover:('a option -> unit) ->
    ?on_unfold:(unit -> unit) ->
    ?on_press:(unit -> unit) ->
    ?on_clear:(unit -> unit) ->
    unit ->
    View.t
  (** A {!Search_field} showing [query], or [hint], with [before] and [after] in
      it at its two ends, and the [content] under it: the field alone while
      there are no items and no [note], which is a line under the items, as
      ["No results"]. It is [width] ems wide, 40 unless given, and looks as
      [style] says, {!normal} unless given. Unless [framed], it is drawn on the
      panel's colour around it; [framed], it has a panel of its own, and hears
      the presses on it. {!View.focus} gives the keyboard to its field.

      [picture] is the search's, where the style's [picture_at] says; with none,
      the field is the whole width, and the query over the items' pictures.
      Given [on_picture], it is a button that calls it, [picture_tip] its tool
      tip.

      The first item is selected until the arrow keys select another, which
      stays so while there is an item the [same] and the query does not change.
      It ends with [selected_end], an [Arrow] unless given. [on_select] is told
      of the item selected, or of none, each time that changes, and [on_hover]
      of the one the pointer is over. [on_open] is given an item pressed, or the
      selected one on Enter. In a {!Palette}, [on_alternate] is given the
      selected one on Command with Enter, and if [numbered], Command with 1 to 9
      opens the first nine, which say so at their end. While there are no items,
      [on_enter] is called on Enter, and [on_unfold] on the down arrow or when
      the field is pressed. [on_press] is called whenever it is pressed. Given
      [on_clear], a query has a cross after it, which calls it.

      [list_height] is the most ems the list takes before it scrolls, all the
      room there is unless given. A detail too long is cut at [detail_cut], its
      [End] unless given. [footer] is said under the items or the [Body], each
      with the key that does it: the first at the right, the rest at the left.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A {!Search_panel} that is part of a window, as a browser's address bar: its
    picture and field stay in a toolbar, and what is found drops down from them
    in the same outline, over the rest of the window. *)
module Search_bar : sig
  val make :
    ?height:float Reactive.fixed ->
    ?style:Search_panel.style Reactive.fixed ->
    ?picture:Search_panel.picture Reactive.accessor ->
    ?on_picture:(unit -> unit) ->
    ?picture_tip:string Reactive.accessor ->
    ?hint:string Reactive.fixed ->
    ?before:View.t Reactive.fixed ->
    ?after:View.t Reactive.fixed ->
    query:string Reactive.accessor ->
    on_query:(string -> unit) ->
    items:'a Search_panel.item list Reactive.accessor ->
    same:('a -> 'a -> bool) Reactive.fixed ->
    ?note:string Reactive.accessor ->
    ?detail_cut:Drawing.cut Reactive.fixed ->
    ?selected_end:Search_panel.selected_end Reactive.fixed ->
    ?list_height:float Reactive.accessor ->
    on_open:('a -> unit) ->
    ?on_enter:(unit -> unit) ->
    ?on_select:('a option -> unit) ->
    ?on_hover:('a option -> unit) ->
    ?on_unfold:(unit -> unit) ->
    ?on_press:(unit -> unit) ->
    ?on_clear:(unit -> unit) ->
    on_dismiss:(unit -> unit) ->
    unit ->
    View.t
  (** What {!Search_panel.make} says of each argument holds here, but that the
      [style] is {!Search_panel.compact} unless given, and that [on_unfold] is
      called on the down arrow alone.

      It is [height] ems tall, which is to be all of its toolbar's, and the
      field as tall as that and the style's [frame] over and under it leave,
      whatever its [field_height]; not given, it is as tall as the style makes
      it. The items begin at its lower edge. [on_dismiss] is called as
      {!Dropdown} says, for the program to take the items away.

      @raise Invalid_argument outside {!App.run}. *)
end

module Show : sig
  val make :
    when_:bool Reactive.accessor ->
    children:(unit -> View.t) Reactive.fixed list ->
    unit ->
    View.t
  (** Makes the children whenever [when_] turns true, and disposes them when it
      turns false.

      @raise Invalid_argument outside {!App.run}. *)
end

module Match : sig
  val make :
    value:'a Reactive.accessor ->
    children:('a -> View.t) Reactive.fixed list ->
    unit ->
    View.t
  (** Makes the children for the value, anew whenever it changes, disposing the
      last ones.

      @raise Invalid_argument outside {!App.run}. *)
end

(** A view for each item of a list, kept by its key. *)
module For : sig
  (** The items one under another, side by side, or in a grid whose columns are
      at least so many ems wide, as many to a row as fit. A [Bounded_grid] has
      [most_columns] at most, and is no wider than they get, a point short of
      room for one more, and no narrower than one column as wide as each is
      then, and so neither is the window it is in. *)
  type layout =
    | Vertical
    | Horizontal
    | Grid of float
    | Bounded_grid of { width : float; most_columns : int }

  val make :
    ?layout:layout Reactive.fixed ->
    ?spacing:spacing Reactive.fixed ->
    ?as_seen:bool Reactive.fixed ->
    key:('a -> string) Reactive.fixed ->
    each:'a list Reactive.accessor ->
    children:('a Reactive.accessor -> View.t) Reactive.fixed list ->
    unit ->
    View.t
  (** The children of each item in [each], laid out by [layout], [Vertical]
      unless given, [spacing] apart. An item whose key was there before keeps
      its views, given the new item, and moves with it; a key gone is disposed.

      A grid in a {!Scroll}, given [as_seen], has views for the items in view,
      and for a screen of them each way, and no more: as it scrolls, those of
      the items left behind are given the items ahead, so that thousands cost no
      more than a few. It looks and scrolls as with all of them. A view is then
      not one item's: what the children show is to come from the item they are
      given, not from a signal of their own. No other layout heeds it.

      @raise Invalid_argument
        if two items have the same key: here, or later where [each] is set so.
        It is raised outside {!App.run} too. *)
end

(** An item to click, as a card: its text, under one another, beside its icon.
*)
module Tile : sig
  val make :
    ?icon:Icon.source Reactive.accessor ->
    ?icon_size:float Reactive.fixed ->
    on_click:(unit -> unit) ->
    children:children ->
    unit ->
    View.t
  (** The children, beside the icon, if given, [icon_size] as {!Icon.make} takes
      its size, 48 unless given. [on_click] is called when it is clicked.

      @raise Invalid_argument outside {!App.run}. *)

  module Name : sig
    val make : children:text -> unit -> View.t
    (** The tile's name, bold, cut with an ellipsis if it is too long.

        @raise Invalid_argument outside {!App.run}. *)
  end

  module Text : sig
    val make : children:text -> unit -> View.t
    (** A line of the tile's text, cut with an ellipsis if it is too long.

        @raise Invalid_argument outside {!App.run}. *)
  end
end

(** A bar to go back, forward and up through places, as Tracker's. *)
module Navigator : sig
  val make : children:children -> unit -> View.t
  (** The bar, holding the children in a row.

      @raise Invalid_argument outside {!App.run}. *)

  module Back : sig
    val make :
      ?enabled:bool Reactive.accessor ->
      on_click:(unit -> unit) ->
      unit ->
      View.t
    (** The back button.

        @raise Invalid_argument outside {!App.run}. *)
  end

  module Forward : sig
    val make :
      ?enabled:bool Reactive.accessor ->
      on_click:(unit -> unit) ->
      unit ->
      View.t
    (** The forward button.

        @raise Invalid_argument outside {!App.run}. *)
  end

  module Up : sig
    val make :
      ?enabled:bool Reactive.accessor ->
      on_click:(unit -> unit) ->
      unit ->
      View.t
    (** The button up to the place holding this one.

        @raise Invalid_argument outside {!App.run}. *)
  end

  module Menu : sig
    val make : unit -> View.t
    (** The button that opens its window's program menu under it. The window has
        no menu bar then, unless it has [menus]; the menu's shortcuts work as
        they do in the bar. It is shown as long as its window is.

        @raise Invalid_argument outside {!App.run}. *)
  end

  module Place : sig
    val make : children:text -> unit -> View.t
    (** The place's name, bold, cut with an ellipsis if it is too long.

        @raise Invalid_argument outside {!App.run}. *)
  end
end

(** A small round button of a sign the program draws, which shows how far its
    work is. *)
module Icon_button : sig
  (** How far its work is: none, under way for a time unknown, its ring turning,
      or so far done, 0 to 1. *)
  type progress = Ready | Turning of float | Filled of float

  val make :
    sign:(hovered:bool -> Drawing.size -> unit Drawing.t list) Reactive.accessor ->
    tip:string Reactive.accessor ->
    ?size:float Reactive.fixed ->
    ?progress:progress Reactive.accessor ->
    on_click:(unit -> unit) ->
    unit ->
    View.t
  (** The [sign] in a square of [size] ems, 1.6 unless given, on a faint disc
      while the pointer is over it, [hovered]; or, while its work goes on, a
      ring that fills. What [sign] reads is followed. [on_click] is called when
      it is pressed and let go over it while it is [Ready].

      @raise Invalid_argument outside {!App.run}. *)
end

(** What else can be done with a thing, behind three dots. *)
module More_button : sig
  val make :
    ?tip:string Reactive.accessor ->
    ?marked:('a -> bool) Reactive.accessor ->
    items:(string * 'a) list list Reactive.accessor ->
    on_choose:('a -> unit) ->
    unit ->
    View.t
  (** Three dots, with the tip [More] unless given, that open {!Dialog.menu} of
      the [items] as they are then, those [marked] with a tick. [on_choose] is
      given the value of the one chosen.

      @raise Invalid_argument outside {!App.run}. *)
end

(** Pictures zoomed, one at a time, over the program's window. *)
module Picture_viewer : sig
  type picture = {
    files : string list;
        (** Where it is, best first: the first that is read is shown, as a small
            one until the large one comes. Empty while none is here. *)
    shape : float option;
        (** How many times as wide as it is high, where it is known. *)
    width : float option;
        (** How many pixels wide the best of [files] is, where it is known: it
            is shown no larger, and a small one at that size too. *)
    description : string;  (** What it shows, written under it, or [""]. *)
  }

  val make :
    pictures:picture list Reactive.accessor ->
    at:int Reactive.accessor ->
    on_turn:(int -> unit) ->
    on_dismiss:(unit -> unit) ->
    unit ->
    unit
  (** The picture at [at] of [pictures], counted from 0, on a dark ground over
      the whole window: whole, as large as there is room for but no larger than
      its [width]. Where there are others, arrows at the sides and on the
      keyboard ask [on_turn] for the one beside it. A long description shows its
      first lines and a button for the rest, which scrolls if it is longer than
      there is room for. [on_dismiss] is called by the button to close it, on
      Escape, and on a press beside the picture or outside the window.

      @raise Invalid_argument outside {!App.run}. *)
end

(** Screenshots, as a store's page shows them. *)
module Gallery : sig
  val make : files:string option list Reactive.accessor -> unit -> View.t
  (** The pictures in [files], in a {!Drawing.grid} that fills the width, its
      frames 16 by 10. A picture of another shape fills its frame too, its
      middle kept and its edges cut, as {!Drawing.picture} draws it. [None] is a
      picture still to come: its frame is empty, and no other moves when it
      does.

      One that is pressed and let go is shown in a {!Picture_viewer}, with those
      beside it. It closes too when its picture is no longer in [files].

      @raise Invalid_argument outside {!App.run}. *)
end
