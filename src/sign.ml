type t =
  | Arrow_up
  | Bin
  | Cross
  | Dots
  | Download
  | Magnifier
  | Play
  | Refresh
  | Star
  | Star_full
  | Stop
  | Volume
  | Volume_low
  | Volume_off

let path = function
  | Arrow_up -> Sign_path.arrow_up
  | Bin -> Sign_path.bin
  | Cross -> Sign_path.cross
  | Dots -> Sign_path.dots
  | Download -> Sign_path.download
  | Magnifier -> Sign_path.magnifier
  | Play -> Sign_path.play
  | Refresh -> Sign_path.refresh
  | Star -> Sign_path.star
  | Star_full -> Sign_path.star_full
  | Stop -> Sign_path.stop
  | Volume -> Sign_path.volume
  | Volume_low -> Sign_path.volume_low
  | Volume_off -> Sign_path.volume_off

let loudspeaker volume =
  if Float.compare volume 0. <= 0 then Volume_off
  else if Float.compare volume 0.5 < 0 then Volume_low
  else Volume

let grid = 16.

let draw sign color ({ left; top; right; bottom } : Drawing.rect) =
  let width = right -. left and height = bottom -. top in
  let unit = Float.min width height /. grid in
  let margin room = (room -. (unit *. grid)) /. 2. in
  let at ({ x; y } : Drawing.point) : Drawing.point =
    {
      x = left +. margin width +. (x *. unit);
      y = top +. margin height +. (y *. unit);
    }
  in
  Drawing.fill color
    (List.map
       (function
         | Drawing.Move_to p -> Drawing.Move_to (at p)
         | Line_to p -> Line_to (at p)
         | Curve_to (a, b, p) -> Curve_to (at a, at b, at p)
         | Close -> Close)
       (path sign))

let ems = 1.2

let centred sign color ({ width; height; em; _ } : Drawing.size) =
  let side = Float.round (em *. ems) in
  let left = Float.round ((width -. side) /. 2.) in
  let top = Float.round ((height -. side) /. 2.) in
  draw sign color { left; top; right = left +. side; bottom = top +. side }
