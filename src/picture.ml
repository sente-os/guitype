type t = { id : int; width : int; height : int; pixels : string }

let ids = Atomic.make 0

let make ~width ~height pixels =
  if width <= 0 || height <= 0 || String.length pixels <> width * height * 4 then
    invalid_arg "Guitype.Picture.make: not its size in pixels";
  { id = Atomic.fetch_and_add ids 1; width; height; pixels }

let width t = t.width
let height t = t.height
