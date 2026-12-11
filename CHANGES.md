# Changes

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
