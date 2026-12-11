type point = { x : float; y : float }
type rect = { left : float; top : float; right : float; bottom : float }

type picture = { file : string; kept : float; width : float; height : float }

type size = {
  width : float;
  height : float;
  em : float;
  read : ?height:float -> string -> picture option;
  seen : unit -> rect;
}

type icon =
  | File of string
  | Type of string
  | Picture of string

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

type step =
  | Move_to of point
  | Line_to of point
  | Curve_to of point * point * point
  | Close

type path = step list

val polygon : ?radius:float -> point list -> path

val rounded : ?radius:float -> rect -> path

val circle : point -> radius:float -> path

type cut = End | Middle

type align = Left | Center | Right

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

type ends = Flat | Round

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

type 'a t = Shape of shape | Area of rect * 'a

val fill : color -> path -> 'a t
val stroke : ?ends:ends -> color -> width:float -> path -> 'a t

val field : ?focused:bool -> ?enabled:bool -> color -> rect -> 'a t

type joined = Apart | Left | Right | Both

val button : ?pressed:bool -> ?joined:joined -> rect -> 'a t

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

val font_size : unit -> float

val text_width : ?bold:bool -> ?face:face -> size:float -> string -> float

val picture : picture -> rect -> 'a t

val fitted : picture -> rect -> rect

val icon : icon -> rect -> 'a t

val gradient : rect -> point * color -> point * color -> 'a t

val pixels : Picture.t -> rect -> 'a t

val area : rect -> 'a -> 'a t

val same_rect : rect -> rect -> bool

val contains : rect -> point -> bool
