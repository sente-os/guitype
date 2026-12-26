type point = { x : float; y : float }
type step = Line of point | Curve of point * point * point
type outline = { from : point; steps : step list }

exception Unreadable of string

let ( ++ ) a b = { x = a.x +. b.x; y = a.y +. b.y }

let mirrored ~around p =
  { x = (2. *. around.x) -. p.x; y = (2. *. around.y) -. p.y }

let arc ~from ~rx ~ry ~tilt ~large ~clockwise until =
  let phi = tilt *. Float.pi /. 180. in
  let cos_phi = Float.cos phi and sin_phi = Float.sin phi in
  let dx = (from.x -. until.x) /. 2. and dy = (from.y -. until.y) /. 2. in
  let x = (cos_phi *. dx) +. (sin_phi *. dy) in
  let y = (cos_phi *. dy) -. (sin_phi *. dx) in
  let short = ((x /. rx) ** 2.) +. ((y /. ry) ** 2.) in
  let grown = Float.sqrt (Float.max 1. short) in
  let rx = rx *. grown and ry = ry *. grown in
  let across = ((rx *. y) ** 2.) +. ((ry *. x) ** 2.) in
  let away =
    Float.sqrt (Float.max 0. ((((rx *. ry) ** 2.) -. across) /. across))
    *. if Bool.equal large clockwise then -1. else 1.
  in
  let cx = away *. rx *. y /. ry and cy = -.away *. ry *. x /. rx in
  let start = Float.atan2 ((y -. cy) /. ry) ((x -. cx) /. rx) in
  let stop = Float.atan2 ((-.y -. cy) /. ry) ((-.x -. cx) /. rx) in
  let turn = 2. *. Float.pi in
  let sweep =
    match (clockwise, Float.compare stop start) with
    | true, order when order < 0 -> stop -. start +. turn
    | false, order when order > 0 -> stop -. start -. turn
    | (true | false), _ -> stop -. start
  in
  let count = Float.to_int (Float.ceil (Float.abs sweep /. (Float.pi /. 2.))) in
  let part = sweep /. Float.of_int count in
  let reach = 4. /. 3. *. Float.tan (part /. 4.) in
  let place x y =
    {
      x =
        (cos_phi *. (cx +. (rx *. x)))
        -. (sin_phi *. (cy +. (ry *. y)))
        +. ((from.x +. until.x) /. 2.);
      y =
        (sin_phi *. (cx +. (rx *. x)))
        +. (cos_phi *. (cy +. (ry *. y)))
        +. ((from.y +. until.y) /. 2.);
    }
  in
  List.init count (fun i ->
      let a = start +. (part *. Float.of_int i) in
      let b = a +. part in
      let cos_a = Float.cos a and sin_a = Float.sin a in
      let cos_b = Float.cos b and sin_b = Float.sin b in
      Curve
        ( place (cos_a -. (reach *. sin_a)) (sin_a +. (reach *. cos_a)),
          place (cos_b +. (reach *. sin_b)) (sin_b -. (reach *. cos_b)),
          if i = count - 1 then until else place cos_b sin_b ))

type reader = { text : string; mutable at : int }

let peek r = if r.at < String.length r.text then Some r.text.[r.at] else None

let rec skip r =
  match peek r with
  | Some (' ' | ',' | '\n' | '\t') ->
      r.at <- r.at + 1;
      skip r
  | Some _ | None -> ()

let number r =
  skip r;
  let start = r.at in
  let rec digits () =
    match peek r with
    | Some '0' .. '9' ->
        r.at <- r.at + 1;
        digits ()
    | Some _ | None -> ()
  in
  (match peek r with
  | Some ('-' | '+') -> r.at <- r.at + 1
  | Some _ | None -> ());
  digits ();
  (match peek r with
  | Some '.' ->
      r.at <- r.at + 1;
      digits ()
  | Some _ | None -> ());
  let read = String.sub r.text start (r.at - start) in
  match Float.of_string_opt read with
  | Some n -> n
  | None -> raise (Unreadable ("not a number at " ^ string_of_int start))

let flag r =
  skip r;
  match peek r with
  | Some (('0' | '1') as c) ->
      r.at <- r.at + 1;
      Char.equal c '1'
  | Some _ | None -> raise (Unreadable "an arc's flag is neither 0 nor 1")

let point r =
  let x = number r in
  let y = number r in
  { x; y }

type pen = {
  start : point;
  now : point;
  pull : point option;
  drawn : step list;
  outlines : outline list;
}

let closed pen =
  match pen.drawn with
  | [] -> pen.outlines
  | _ :: _ -> { from = pen.start; steps = List.rev pen.drawn } :: pen.outlines

let step r pen command =
  let lower = Char.lowercase_ascii command in
  let base = if Char.equal lower command then pen.now else { x = 0.; y = 0. } in
  let line now = { pen with now; pull = None; drawn = Line now :: pen.drawn } in
  let curve a b now =
    { pen with now; pull = Some b; drawn = Curve (a, b, now) :: pen.drawn }
  in
  match lower with
  | 'm' ->
      let now = base ++ point r in
      { start = now; now; pull = None; drawn = []; outlines = closed pen }
  | 'l' -> line (base ++ point r)
  | 'h' -> line { pen.now with x = base.x +. number r }
  | 'v' -> line { pen.now with y = base.y +. number r }
  | 'c' ->
      let a = base ++ point r in
      let b = base ++ point r in
      curve a b (base ++ point r)
  | 's' ->
      let a =
        match pen.pull with
        | Some b -> mirrored ~around:pen.now b
        | None -> pen.now
      in
      let b = base ++ point r in
      curve a b (base ++ point r)
  | 'a' ->
      let rx = number r in
      let ry = number r in
      let tilt = number r in
      let large = flag r in
      let clockwise = flag r in
      let now = base ++ point r in
      let arcs = arc ~from:pen.now ~rx ~ry ~tilt ~large ~clockwise now in
      { pen with now; pull = None; drawn = List.rev_append arcs pen.drawn }
  | 'z' ->
      {
        start = pen.start;
        now = pen.start;
        pull = None;
        drawn = [];
        outlines = closed pen;
      }
  | _ -> raise (Unreadable (Printf.sprintf "the command %c" command))

let outlines text =
  let r = { text; at = 0 } in
  let origin = { x = 0.; y = 0. } in
  let rec go pen last =
    skip r;
    match (peek r, last) with
    | None, _ -> List.rev (closed pen)
    | Some (('a' .. 'z' | 'A' .. 'Z') as command), _ ->
        r.at <- r.at + 1;
        next pen command
    | Some _, Some command -> next pen command
    | Some _, None -> raise (Unreadable "a path that starts with no command")
  and next pen command =
    let pen = step r pen command in
    go pen
      (match command with
      | 'm' -> Some 'l'
      | 'M' -> Some 'L'
      | 'z' | 'Z' -> None
      | other -> Some other)
  in
  go
    { start = origin; now = origin; pull = None; drawn = []; outlines = [] }
    None

let corners { from; steps } =
  let along a b c d t =
    let u = 1. -. t in
    (u *. u *. u *. a)
    +. (3. *. u *. u *. t *. b)
    +. (3. *. u *. t *. t *. c)
    +. (t *. t *. t *. d)
  in
  let _, points =
    List.fold_left
      (fun (from, points) -> function
        | Line p -> (p, p :: points)
        | Curve (a, b, p) ->
            ( p,
              List.fold_left
                (fun points t ->
                  {
                    x = along from.x a.x b.x p.x t;
                    y = along from.y a.y b.y p.y t;
                  }
                  :: points)
                points [ 0.25; 0.5; 0.75; 1. ] ))
      (from, [ from ]) steps
  in
  points

let sides points =
  match points with
  | [] -> []
  | first :: rest -> List.combine points (rest @ [ first ])

let area outline =
  List.fold_left
    (fun sum (a, b) -> sum +. ((a.x *. b.y) -. (b.x *. a.y)))
    0.
    (sides (corners outline))

let is_inside p outline =
  List.fold_left
    (fun inside (a, b) ->
      let is_under q = Float.compare q.y p.y > 0 in
      if Bool.equal (is_under a) (is_under b) then inside
      else
        let x = a.x +. ((p.y -. a.y) /. (b.y -. a.y) *. (b.x -. a.x)) in
        if Float.compare p.x x < 0 then not inside else inside)
    false
    (sides (corners outline))

let turned { from; steps } =
  let from, steps =
    List.fold_left
      (fun (from, steps) -> function
        | Line p -> (p, Line from :: steps)
        | Curve (a, b, p) -> (p, Curve (b, a, from) :: steps))
      (from, []) steps
  in
  { from; steps }

let with_holes_reversed outlines =
  List.map
    (fun outline ->
      let depth =
        List.length
          (List.filter
             (fun other -> other != outline && is_inside outline.from other)
             outlines)
      in
      let is_hole = depth mod 2 = 1 in
      if Bool.equal is_hole (Float.compare (area outline) 0. < 0) then outline
      else turned outline)
    outlines

let cut_at sub text =
  let n = String.length sub in
  let rec find i =
    if i + n > String.length text then None
    else if String.equal (String.sub text i n) sub then
      Some
        ( String.sub text 0 i,
          String.sub text (i + n) (String.length text - i - n) )
    else find (i + 1)
  in
  find 0

let rec paths svg =
  match cut_at " d=\"" svg with
  | None -> []
  | Some (_, rest) -> (
      match cut_at "\"" rest with
      | None -> raise (Unreadable "a path with no end")
      | Some (path, rest) -> path :: paths rest)

(* Some of Fluent's signs are on a larger square alone: all are written on one
   of 16 by 16. *)
let scale svg =
  match cut_at " viewBox=\"0 0 " svg with
  | None -> raise (Unreadable "no square it is drawn on")
  | Some (_, rest) ->
      16. /. Scanf.sscanf rest "%f %f\"" (fun width _height -> width)

let written ~scale outline =
  let point { x; y } =
    let round n = Float.round (n *. scale *. 1000.) /. 1000. in
    Printf.sprintf "{ x = %F; y = %F }" (round x) (round y)
  in
  Printf.sprintf "Move_to %s" (point outline.from)
  :: List.map
       (function
         | Line p -> Printf.sprintf "Line_to %s" (point p)
         | Curve (a, b, p) ->
             Printf.sprintf "Curve_to (%s, %s, %s)" (point a) (point b)
               (point p))
       outline.steps
  @ [ "Close" ]

let convert file =
  let svg = In_channel.with_open_text file In_channel.input_all in
  let shown =
    match cut_at "<defs>" svg with Some (shown, _) -> shown | None -> svg
  in
  let outlines = List.concat_map outlines (paths shown) in
  Printf.printf "let %s : Drawing.path = [\n  %s ]\n"
    Filename.(remove_extension (basename file))
    (String.concat ";\n  "
       (List.concat_map
          (written ~scale:(scale svg))
          (with_holes_reversed outlines)))

let () =
  print_endline "(* Written by src/signs/bin/convert.ml of src/signs/*.svg. *)";
  Array.iteri (fun i file -> if i > 0 then convert file) Sys.argv
