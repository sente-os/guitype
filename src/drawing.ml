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

type icon = File of string | Type of string | Picture of string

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

let muted ~on color = Mixed (color, on, 0.4)

type step =
  | Move_to of point
  | Line_to of point
  | Curve_to of point * point * point
  | Close

type path = step list
type cut = End | Middle
type align = Left | Center | Right
type face = System.face = Regular | Italic | Fixed

type font_height = System.font_height = {
  ascent : float;
  descent : float;
  capitals : float;
}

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
  | Tab_row of { frame : rect; tabs : rect list; front : int option }

type 'a t = Shape of shape | Area of rect * 'a

let between a b part =
  { x = a.x +. ((b.x -. a.x) *. part); y = a.y +. ((b.y -. a.y) *. part) }

let arc = 0.5523

let polygon ?(radius = 0.) corners =
  let corners = Array.of_list corners in
  let count = Array.length corners in
  let towards from to_ =
    let length = Float.hypot (to_.x -. from.x) (to_.y -. from.y) in
    if Float.compare length 0. > 0 then
      between from to_ (Float.min radius (length /. 2.) /. length)
    else from
  in
  let corner i =
    let here = corners.(i) in
    let start : point -> step =
     fun p -> if i = 0 then Move_to p else Line_to p
    in
    if Float.compare radius 0. > 0 then
      let before = towards here corners.((i + count - 1) mod count) in
      let after = towards here corners.((i + 1) mod count) in
      [
        start before;
        Curve_to (between before here arc, between after here arc, after);
      ]
    else [ start here ]
  in
  if count = 0 then [] else List.concat (List.init count corner) @ [ Close ]

let rounded ?radius { left; top; right; bottom } =
  polygon ?radius
    [
      { x = left; y = top };
      { x = right; y = top };
      { x = right; y = bottom };
      { x = left; y = bottom };
    ]

let circle { x; y } ~radius =
  rounded ~radius
    {
      left = x -. radius;
      top = y -. radius;
      right = x +. radius;
      bottom = y +. radius;
    }

let fill color path = Shape (Fill (color, path))

let stroke ?(ends = Flat) color ~width path =
  Shape (Stroke (color, width, ends, path))

let field ?(focused = false) ?(enabled = true) fill frame =
  Shape (Field { fill; frame; focused; enabled })

type joined = Apart | Left | Right | Both

let button ?(pressed = false) ?(joined = Apart) frame =
  let left, right =
    match joined with
    | Apart -> (true, true)
    | Left -> (false, true)
    | Right -> (true, false)
    | Both -> (false, false)
  in
  Shape (Button { frame; pressed; left; right })

let text ?(align : align = Left) ?(bold = false) ?(face = Regular) ?within
    ?(cut = End) ?(angle = 0.) color ~size at text =
  Shape (Text { text; at; align; color; size; bold; within; cut; face; angle })

let font_size = System.font_size

let font_height ?(bold = false) ?(face = Regular) ~size () =
  System.font_height size bold face

let text_width ?(bold = false) ?(face = Regular) ~size text =
  System.text_width text size bold face

let centered { left; top; right; bottom } ~width ~height =
  let left = left +. ((right -. left -. width) /. 2.) in
  let top = top +. ((bottom -. top -. height) /. 2.) in
  { left; top; right = left +. width; bottom = top +. height }

let picture (picture : picture) frame =
  let width = frame.right -. frame.left
  and height = frame.bottom -. frame.top in
  let scale = Float.max (width /. picture.width) (height /. picture.height) in
  let whole =
    { left = 0.; top = 0.; right = picture.width; bottom = picture.height }
  in
  let part = centered whole ~width:(width /. scale) ~height:(height /. scale) in
  Shape (Image (picture, part, frame))

let fitted (picture : picture) frame =
  let scale =
    Float.min
      ((frame.right -. frame.left) /. picture.width)
      ((frame.bottom -. frame.top) /. picture.height)
  in
  centered frame
    ~width:(Float.round (picture.width *. scale))
    ~height:(Float.round (picture.height *. scale))

let grid ~width ~least ~gap ~shape count =
  let fit = Float.to_int ((width +. gap) /. (least +. gap)) in
  let columns = Int.max 1 (Int.min fit count) in
  let gaps = gap *. Float.of_int (columns - 1) in
  let wide =
    Float.min (2. *. least) ((width -. gaps) /. Float.of_int columns)
  in
  let high = Float.round (wide /. shape) in
  List.init count (fun i ->
      let left = Float.of_int (i mod columns) *. (wide +. gap) in
      let top = Float.of_int (i / columns) *. (high +. gap) in
      {
        left = Float.round left;
        top;
        right = Float.round (left +. wide);
        bottom = top +. high;
      })

let icon icon frame = Shape (Icon (icon, frame))
let gradient frame from to_ = Shape (Gradient (frame, from, to_))
let pixels picture frame = Shape (Pixels (picture, frame))
let tab_row ?front frame tabs = Shape (Tab_row { frame; tabs; front })
let area rect value = Area (rect, value)

let contains { left; top; right; bottom } { x; y } =
  let within low high v =
    Float.compare v low >= 0 && Float.compare v high <= 0
  in
  within left right x && within top bottom y

let same_rect a b =
  Float.equal a.left b.left && Float.equal a.top b.top
  && Float.equal a.right b.right
  && Float.equal a.bottom b.bottom
