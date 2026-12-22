(** What a canvas draws, in pixels from its top left. *)

type point = { x : float; y : float }

type rect = { left : float; top : float; right : float; bottom : float }
(** A rectangle: [right] and [bottom] are just past its last pixel. *)

type picture = { file : string; kept : float; width : float; height : float }
(** A picture read from [file]: scaled to [kept] pixels high, or as it is if
    [kept] is 0, and so [width] by [height] pixels. *)

type size = {
  width : float;
  height : float;
  em : float;
  read : ?height:float -> string -> picture option;
  seen : unit -> rect;
}
(** A canvas as it is laid out: [width] by [height] pixels, with an em of [em]
    pixels. [read file] is the picture in [file], scaled to [height] pixels high
    if given, once it is read: asking has it read, and the canvas drawn again.
    Until then it is the one last read at another height, for a drawing that
    grows with its window to stretch, or [None] if there is none. [seen ()] is
    the part of the canvas on the screen, inside what scrolls it. *)

(** An icon: of a file, its thumbnail if it has one; of a file type, named as a
    MIME type; or a picture or icon file, fitted. *)
type icon = File of string | Type of string | Picture of string

(** A colour. [Panel] is the colour behind the canvas; the next seven are the
    system's, as the person set them, and follow them. [Mixed (a, b, part)] is
    [part] of the way from [a] to [b], 0 to 1. [Contrast c] is black or white,
    whichever reads on [c]. [Faded (c, opacity)] is [c] at [opacity], 0 clear to
    1 solid. *)
type color =
  | Panel
  | Panel_text
  | Document
  | Document_text
  | Link
  | Selected
  | Selected_text
  | Highlight
  | Rgb of Color.t
  | Mixed of color * color * float
  | Contrast of color
  | Faded of color * float

val muted : on:color -> color -> color
(** [muted ~on color] is the colour of a text that matters less than one in
    [color], both written on [on]: the details, the notes and the names that
    guitype writes so itself. *)

(** A step of a path. [Curve_to (a, b, to_)] is a Bézier curve to [to_], drawn
    towards [a] and [b]. *)
type step =
  | Move_to of point
  | Line_to of point
  | Curve_to of point * point * point
  | Close

type path = step list

val polygon : ?radius:float -> point list -> path
(** The closed path through the corners, each rounded by [radius], 0 unless
    given, and by at most half of either side. No corners make no path. *)

val rounded : ?radius:float -> rect -> path
(** The rectangle, as {!polygon} rounds it. *)

val circle : point -> radius:float -> path
(** The circle around the point. *)

(** Where a text too long for its room is cut, and an ellipsis put. *)
type cut = End | Middle

(** Where a text is from its point: starting there, centred on it, or ending
    there. *)
type align = Left | Center | Right

(** A typeface: the system's plain font, the plain font in italic, or its fixed
    font. *)
type face = Regular | Italic | Fixed

type text = {
  text : string;
  at : point;
  align : align;
  color : color;
  size : float;
  bold : bool;
  within : float option;
  cut : cut;
  face : face;
  angle : float;
}
(** A text: [at] is its point across and the middle of its capitals down; [size]
    in pixels; [within] the most pixels it takes across, cut at [cut]; [angle]
    in radians, clockwise around [at]. *)

(** How a stroke's ends and corners are: square, or round. *)
type ends = Flat | Round

(** What is drawn, in order. [Field] and [Button] are a text field's and a
    button's frames as the system draws them; a [Button] has a border on its
    [left] and [right] only where told. [Image (picture, part, frame)] draws
    [part] of the picture into [frame]. [Tab_row] is as {!tab_row} says. *)
type shape =
  | Fill of color * path
  | Stroke of color * float * ends * path
  | Text of text
  | Field of { fill : color; frame : rect; focused : bool; enabled : bool }
  | Button of { frame : rect; pressed : bool; left : bool; right : bool }
  | Image of picture * rect * rect
  | Icon of icon * rect
  | Gradient of rect * (point * color) * (point * color)
  | Pixels of Picture.t * rect
  | Tab_row of { frame : rect; tabs : rect list; front : int option }

(** A part of a drawing: a shape, or an area that answers with its value when
    pressed. Where areas overlap, the last one listed answers. *)
type 'a t = Shape of shape | Area of rect * 'a

val fill : color -> path -> 'a t
(** The path, filled. *)

val stroke : ?ends:ends -> color -> width:float -> path -> 'a t
(** The path's line, [width] pixels wide, its ends [Flat] unless given. *)

val field : ?focused:bool -> ?enabled:bool -> color -> rect -> 'a t
(** A text field's frame filled with the colour, enabled and not focused unless
    told. *)

(** Which sides of a button join another, so have no border of their own. *)
type joined = Apart | Left | Right | Both

val button : ?pressed:bool -> ?joined:joined -> rect -> 'a t
(** A button's frame, not pressed and [Apart] unless told. *)

val text :
  ?align:align ->
  ?bold:bool ->
  ?face:face ->
  ?within:float ->
  ?cut:cut ->
  ?angle:float ->
  color ->
  size:float ->
  point ->
  string ->
  'a t
(** The text at the point, as {!type-text} says: [Left], [Regular], not bold,
    uncut and level unless told; cut at its [End] if it is cut. *)

val font_size : unit -> float
(** The system's plain font size, in pixels: an em. *)

type font_height = { ascent : float; descent : float; capitals : float }
(** How far a font goes over its baseline and under it, and how tall its
    capitals are, in pixels. *)

val font_height : ?bold:bool -> ?face:face -> size:float -> unit -> font_height
(** Of the system's font at [size] pixels, [Regular] and not bold unless told:
    what a program measures a line by, whichever font the person has. *)

val text_width : ?bold:bool -> ?face:face -> size:float -> string -> float
(** How many pixels the text takes across at [size] pixels, [Regular] and not
    bold unless told. *)

val picture : picture -> rect -> 'a t
(** The picture filling the frame, its middle kept and its edges cut to fit its
    proportions. *)

val fitted : picture -> rect -> rect
(** The largest frame inside the given one, centred, that holds the whole
    picture in its proportions, in whole pixels. *)

val grid :
  width:float -> least:float -> gap:float -> shape:float -> int -> rect list
(** That many frames of one size, [gap] apart, row by row from the top left, for
    a canvas [width] pixels wide. Each is [shape] times as wide as it is high.
    There are as many columns as fit with a frame at least [least] wide, but no
    more than there are frames, and the frames grow until the columns fill the
    width: up to twice [least], so that one alone does not take the page. A
    canvas narrower than [least] has one column, as wide as it is. *)

val icon : icon -> rect -> 'a t
(** The icon, as wide and tall as the frame is wide, at its top left. *)

val gradient : rect -> point * color -> point * color -> 'a t
(** The frame filled from one colour at the first point to the other at the
    second, in a straight line. *)

val pixels : Picture.t -> rect -> 'a t
(** The picture, scaled to the frame. *)

val tab_row : ?front:int -> rect -> rect list -> 'a t
(** A row of tabs' frames as the system draws them, each where told, from the
    left, the one at [front], counting from 0, in front of the rest. The titles,
    and anything else on a tab, are drawn over it. *)

val area : rect -> 'a -> 'a t
(** An area answering with the value. *)

val same_rect : rect -> rect -> bool
(** Whether the rectangles have the same edges. *)

val contains : rect -> point -> bool
(** Whether the point is in the rectangle, its edges included. *)
