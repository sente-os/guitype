# Changes

## 0.5.0 (2026-12-14)

guitype says each thing one way, and keeps what only Haiku has apart, so that a
second system can be added.

- `Window.to_front` brings the windows `Window.while_` made to the front, as a
  menu item that opens a window does when it is open already.
- `Sound`: a program's sounds as the system's sound events, which a person
  changes or silences in Sounds; `Sound.event` lists one with the program's
  file, and `Sound.play` plays it.
- Breaking: a key is a `Key.t` wherever one is heard, and a shortcut a
  `Key.shortcut`, for a window and a menu item alike: `Window.key`,
  `Window.shortcut`, `Menu.shortcut` and `Canvas.key` are gone, and
  `Canvas.Typed` is `Key.Char`. A `Skin_window` hears a `Key.t`.
- A window's shortcut may take Shift as well, as `Shift_command`.
- Breaking: `App.frame` is `Drawing.rect`, and `Frame.align` is
  `Drawing.align`.
- `Canvas` and `Backdrop` take `on_size`, told each new size once.
- Breaking: `Haiku.Folder`, `Haiku.Trash`, `Haiku.Tracker` and
  `Haiku.Notification` are `Files.folder`, `Files.trash`, `Files.reveal` and
  `Notification.show`, which every system has. `Files.folder` has `Home`.
- `Program.open_url` opens a page in the browser.
- `Menu.Choice`: a submenu of choices that follow the app, the chosen one
  marked, as MediaPlayer's Track and Subtitles menus are.
- Breaking: `Media_buttons` shows the `buttons` the app lists, in its
  order, and `enabled` says which can be pressed, in place of `previous`
  and `next`: a film player has no skip buttons, and a music player has
  them.
- `Setting.number`, `Setting.int` and `Setting.value` keep a value as text, so
  a number written by `Setting.text` is read as one.
- `Dialog.tell` says something answered with OK.
- `Color.of_hex`, `Color.black` and `Color.white`.
- Breaking: `Month` is Cally's, and `Slider.steps` is gone.
- `make lint` checks the layout ocamlformat writes.
- Breaking: a window is no larger than its content allows, as Haiku's own
  windows are. A `Frame` with an `At_most` width or height inside caps the
  window; a window whose content has nothing that grows no longer stretches.
  `Window`: `max_width` and `max_height`, in ems, the most its content
  may be, which bound the window.
- `Log.setup`, called first by a program, writes its log through `logs` to
  the system log, `/var/log/syslog`, one line each, under the program's name;
  an exception no one catches is logged with its backtrace, and a crash in
  native code with its thread and stack, then goes on to the system's
  debugger. guitype logs on its source, `guitype`.
- `Window`: `document`, for what is browsed or edited in it, with the
  system's resize knob at its bottom right corner; a scroll bar that reaches
  the corner stops short of it, as the system's own do.
  A `Backdrop` grows only where a `Frame` inside it aligns its content, as a
  map behind a panel placed at its corner does.
- `Text_field`: `hidden`, for a password, its typing shown as bullets, as
  the system's own password fields are.
- `Headless.edit ~label` finds a field by its `Form.Field`'s label too.
- Haiku: a picture read at a height keeps its transparency; its corners were
  black.
- A picture read at a height is read at the nearest whole pixel, so a height
  worked out to 296.99999 finds the picture read at 297.
- Haiku: a scroll bar beside the resize knob leaves it the room the control
  look gives a corner, at any font size; one on the window's edge lines up
  with the knob, and draws no second line beside the window's border or
  under what is above it, as Tracker's.
- Haiku: a search field's hint is whole when its window opens.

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
