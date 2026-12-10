type t = int

let rgb ~red ~green ~blue =
  if List.exists (fun part -> part < 0 || part > 255) [ red; green; blue ] then
    invalid_arg "Color.rgb: a part outside 0 to 255";
  (red lsl 16) lor (green lsl 8) lor blue

let packed t = t
