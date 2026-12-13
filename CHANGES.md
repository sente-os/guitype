# Changes

## 0.4.2 (2026-12-13)

- `Haiku.Keystore`: the system's key store, its keyrings, their keys and the
  programs each lets in; a password added and removed, a program taken off.

## 0.4.1 (2026-12-12)

- `Media_buttons`: previous, play or pause, stop and next, joined, as
  MediaPlayer's are, with the symbol for what is happening green.

## 0.4.0 (2026-12-11)

- `Backdrop` takes `on_press`, `on_pointer` and `on_key`, as `Canvas` does.
- `Search_field` takes `on_key`, for the arrow keys and Enter, and `on_press`.
- `Drawing.stroke` takes its `ends`, flat or round. Breaking: a
  `Drawing.Stroke` has them too.
- `Canvas` takes `on_pointer`, which says where it is pressed outside its areas,
  dragged and scrolled, with the keyboard elsewhere too.
- `Canvas.picture` draws shapes into a `Picture`, off screen.
- `Drawing.text` takes an `angle`, in radians clockwise. Breaking: a
  `Drawing.text` record has it too.
- `Canvas.on_pointer` tells a press of the other button, as
  `Secondary_pressed`.
- Haiku: a `Canvas` is sent a picture once, however often it draws it.
- Haiku: a `Download` names its program and version to the server.

## 0.3.2 (2026-12-11)

- Haiku: a `Sidebar`, and a `Scroll` with neither border nor document, shows
  its scroll bar only while something is out of sight.
- Haiku: a `For` in a `Grid` places its columns at whole points, where its last
  one could be cut at the edge, and a resize changed the gaps.

## 0.3.1 (2026-12-11)

- `Backdrop` draws behind its children, on which they lie.
- `Row` and `Column` take a margin of its own for any side, as `margin_left`.
- `Tools` takes the `size` of a button, of its `picture`, and how far `apart`
  its groups are.
- A `Frame` around a computed view sizes the view.
- Haiku: a length covers the points it asks for, where it covered one more. A
  program that made up for it takes that out.
- Haiku: a `Palette` gives its keys to the first canvas that takes them, is
  enabled and shows.

## 0.3.0 (2026-12-11)

Programs lay themselves out: guitype gives them parts, and no longer designs.

- `Frame` gives any view its width, height and alignment, over guitype's own.
- `List_view` is a list in a bordered field of its own.
- `Search_field` is a field to search in, bordered or bare, which a `Palette`
  gives the keyboard.
