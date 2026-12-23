let copy text =
  let _ : Ui.t = Ui.current () in
  System.copy text
