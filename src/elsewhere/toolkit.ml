let start _wake _signature (_ : Native.about) = Native.Unsupported
let stop () = ()
let poll () = []
let apply (_ : Native.op list) = ()

let picture width height (_ : Drawing.shape list) =
  let width = Float.to_int (Float.ceil width)
  and height = Float.to_int (Float.ceil height) in
  (width, height, String.make (width * height * 4) '\255')
