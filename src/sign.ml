type t =
  | Arrow_up
  | Bin
  | Bold
  | Bookmark
  | Bookmark_full
  | Bulleted_list
  | Cast
  | Chevron_down
  | Chevron_left
  | Chevron_right
  | Code
  | Copy
  | Cross
  | Dots
  | Download
  | Enter
  | Fast_forward
  | Full_screen
  | Full_screen_leave
  | Globe
  | Italic
  | Link
  | Lock
  | Magnifier
  | Minus
  | Next
  | Numbered_list
  | Page
  | Pause
  | Pencil
  | Picture
  | Play
  | Plus
  | Previous
  | Quote
  | Refresh
  | Repeat
  | Reply
  | Rewind
  | Star
  | Star_full
  | Stop
  | Strikethrough
  | Subtitles
  | Table
  | Task_list
  | Tick
  | Volume
  | Volume_low
  | Volume_off
  | Warning

let path = function
  | Arrow_up -> Sign_path.arrow_up
  | Bin -> Sign_path.bin
  | Bold -> Sign_path.bold
  | Bookmark -> Sign_path.bookmark
  | Bookmark_full -> Sign_path.bookmark_full
  | Bulleted_list -> Sign_path.bulleted_list
  | Cast -> Sign_path.cast
  | Chevron_down -> Sign_path.chevron_down
  | Chevron_left -> Sign_path.chevron_left
  | Chevron_right -> Sign_path.chevron_right
  | Code -> Sign_path.code
  | Copy -> Sign_path.copy
  | Cross -> Sign_path.cross
  | Dots -> Sign_path.dots
  | Download -> Sign_path.download
  | Enter -> Sign_path.enter
  | Fast_forward -> Sign_path.fast_forward
  | Full_screen -> Sign_path.full_screen
  | Full_screen_leave -> Sign_path.full_screen_leave
  | Globe -> Sign_path.globe
  | Italic -> Sign_path.italic
  | Link -> Sign_path.link
  | Lock -> Sign_path.lock
  | Magnifier -> Sign_path.magnifier
  | Minus -> Sign_path.minus
  | Next -> Sign_path.next
  | Numbered_list -> Sign_path.numbered_list
  | Page -> Sign_path.page
  | Pause -> Sign_path.pause
  | Pencil -> Sign_path.pencil
  | Picture -> Sign_path.picture
  | Play -> Sign_path.play
  | Plus -> Sign_path.plus
  | Previous -> Sign_path.previous
  | Quote -> Sign_path.quote
  | Refresh -> Sign_path.refresh
  | Repeat -> Sign_path.repeat
  | Reply -> Sign_path.reply
  | Rewind -> Sign_path.rewind
  | Star -> Sign_path.star
  | Star_full -> Sign_path.star_full
  | Stop -> Sign_path.stop
  | Strikethrough -> Sign_path.strikethrough
  | Subtitles -> Sign_path.subtitles
  | Table -> Sign_path.table
  | Task_list -> Sign_path.task_list
  | Tick -> Sign_path.tick
  | Volume -> Sign_path.volume
  | Volume_low -> Sign_path.volume_low
  | Volume_off -> Sign_path.volume_off
  | Warning -> Sign_path.warning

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
