  $ cat > view.mlx <<'MLX'
  > let literal = <Label>"Name"</Label>
  > let name = <Label bold>title</Label>
  > let expression = <Label bold=(R.get loud)>"Clicked " (Int.to_string (R.get n))</Label>
  > let handler = <Button on_click=(fun () -> R.update set_n succ)>"Add"</Button>
  > let constructor = <Label font=Bold align=(Fixed 2)>"x"</Label>
  > let elements = <Row><Icon size=64. /><Tile.Name>(title e)</Tile.Name></Row>
  > let record = <Covers empty={ title = "None"; hint } menus=[ file; edit ] />
  > let function_ = <For each=(R.get items)>(fun item -> <Label>item</Label>)</For>
  > MLX
  $ mlx-pp view.mlx > view.ast && ./print.exe -impl view.ast
  let literal =
    let guitype__child_1 = "Name" in
    Label.make ~children:[Guitype.Reactive.Const guitype__child_1] ()
  let name =
    let guitype__child_1 = title in
    Label.make ~children:[Guitype.Reactive.Const guitype__child_1]
      ~bold:(Guitype.Reactive.Const bold) ()
  let expression =
    let guitype__child_1 = "Clicked " in
    Label.make
      ~children:[Guitype.Reactive.Const guitype__child_1;
                Guitype.Reactive.Derived ((fun () -> Int.to_string (R.get n)))]
      ~bold:(Guitype.Reactive.Derived (fun () -> R.get loud)) ()
  let handler =
    let guitype__child_1 = "Add" in
    Button.make ~children:[Guitype.Reactive.Const guitype__child_1]
      ~on_click:(fun () -> R.update set_n succ) ()
  let constructor =
    let guitype__child_1 = "x" in
    Label.make ~children:[Guitype.Reactive.Const guitype__child_1]
      ~font:(Guitype.Reactive.Const Bold)
      ~align:(Guitype.Reactive.Const (Fixed 2)) ()
  let elements =
    let guitype__child_1 = Icon.make ~size:(Guitype.Reactive.Const 64.) () in
    let guitype__child_2 =
      Tile.Name.make ~children:[Guitype.Reactive.Derived ((fun () -> title e))]
        () in
    Row.make
      ~children:[Guitype.Reactive.Const guitype__child_1;
                Guitype.Reactive.Const guitype__child_2] ()
  let record =
    Covers.make ~empty:(Guitype.Reactive.Const { title = "None"; hint })
      ~menus:(Guitype.Reactive.Const [file; edit]) ()
  let function_ =
    let guitype__child_1 item =
      let guitype__child_1 = item in
      Label.make ~children:[Guitype.Reactive.Const guitype__child_1] () in
    For.make ~children:[Guitype.Reactive.Const guitype__child_1]
      ~each:(Guitype.Reactive.Derived (fun () -> R.get items)) ()

A tag names a component, a module:

  $ echo 'let row = <row />' > lower.mlx
  $ mlx-pp lower.mlx > lower.ast && ./print.exe -impl lower.ast
  File "lower.mlx", line 1, characters 10-17:
  1 | let row = <row />
                ^^^^^^^
  Error: <row> is not a component: a component is a module, so its tag starts with a capital, as <Row>
  [1]
