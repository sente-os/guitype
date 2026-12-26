# Changes

## 0.11.0 (2026-12-26)

- `Sign` has the signs that programs still drew by themselves, 32 more: those of
  writing, as bold, a list or a link; a copy, a tick, a plus and a minus; a lock,
  a globe and a warning; reply, repeat and a bookmark; subtitles, full screen and
  what plays on another screen; and chevrons.
- `Sign` has pause, previous, next, rewind and fast forward too, and
  `Media_buttons` draws its buttons with these and Fluent's play and stop, in
  place of MediaPlayer's shapes. Previous and next are narrower for it, and the
  buttons are in the middle of a wider place.
- `Search_panel`'s cross and arrow, and the arrows of `Picture_viewer`, are these
  signs too. Breaking: a style's `cross_size` is the side of the sign's square,
  and it has no `cross_width` any more.
- A row of tabs, or a text field, drawn on a `Canvas` is whole again when a
  window or a notification that covered a part of it goes. At a display scale
  of 100%, that part stayed empty.
- `App.run` returns, and `Package_kit.change` ends when it is called off, only
  once its thread has ended, whatever signals the program is sent meanwhile, as
  when one that it started ends. The next `App.run` could find the last one
  still running, and a change called off could end the program.
- `Sidebar` takes a `folded_foot`, a button with a sign on it, shown in place of
  its `foot` while it is folded. Until now a folded sidebar showed nothing there.
  `Headless.fold` folds one in a test.
- A press outside an open menu closes it and does nothing else in the program's
  windows, and the wheel no longer scrolls what is under it.
- `View.focus` selects the text of a search field, though it has the keyboard
  already, so that what is typed replaces it, as in Haiku's own fields. It was
  added to the text there was.

## 0.10.0 (2026-12-26)

- A program may have several main windows, as a browser has: each `Window` given
  `program_menu`, `menus` or `on_settings` has the menu bar, not the first alone.
  They share one kept place and size, each opens a step from the one last used,
  or at the screen's edge again if there is no room for one, and what the
  program is given to open brings that one to the front.
- `Window.opener` opens a window from a menu item or a button, and brings it to
  the front if it is open already. With `Window.while_` each program had to
  remember to, and some did not.
- `Tinted` has a part of a window in colours of the program's own: what is drawn
  in it, and `Navigator`'s buttons. The system still draws it, and shades it for
  a light `panel`.
- `Window.make ~on_active` is called whenever the window becomes the one in use.
- `View.asking` has a question asked by the window a view is in, though another
  was used last.
- `Canvas.make ~carries` has the pointer carry a part of a canvas away, a picture
  of it over every window, to any canvas of the program given `on_carried`, or to
  `on_put_down` where there is none, as a browser's tab. `Headless.carry` and
  `Headless.put_down` are a test's.
- `Window.make ~at` opens a window at a place on the screen.
- `Headless.use` makes a window the one in use.
- `Files.installation` is the folder the program is installed in, the system's or
  the person's own, so that it finds the files its package brought in either.
- ppx_guitype: a tag passes on an optional argument that is fixed, as `?at`. It
  was refused as an accessor.
- `Dropdown.make ~background` is the colour its corners are filled with.
- `Search_bar` and `Search_panel` draw what they list on their style's `sheet`,
  corners included. It was on the system's document colour.
- Haiku: a window keeps its width, and can be widened, when all that a column or
  another group in it holds is hidden. It went to its narrowest, and stayed so.
- Breaking: a second window given `program_menu`, `menus` or `on_settings` has a
  menu bar, or its menu in `Navigator.Menu`. It had none, and the items were
  lost, though `Headless` showed them.
- Breaking, for tests: `Headless` looks for what is pressed or typed in the
  window in use first, the last opened or brought to the front. It looked in the
  order they were made.

## 0.9.1 (2026-12-24)

- `For.make ~as_seen`: a grid in a `Scroll` has views for the items in view, and
  for a screen of them each way, and gives them the next items as it scrolls. It
  looks and scrolls as with all of them, and thousands open as fast as a few.
- `Headless.view` scrolls such a grid.
- Haiku: the icon of a file type is read and drawn once for all the views that
  show it at one size. Each view read it again, so a window of thousands of
  cards spent most of its opening on a few icons.
- Haiku: a file type's icon changes in every window as soon as it is changed in
  the system. It stayed as it was first shown.

## 0.9.0 (2026-12-23)

- `Sidebar.make ~resizable`: a sidebar has the system's divider to drag, to
  16 ems or as far as its longest line needs, and folds to its icons when it
  is too narrow for names, with a button to unfold it. Its width is kept
  between runs.
- `Sidebar.make ~foot`: a resizable sidebar holds a view under its lines, as a
  button for what is done from any of its places. Folded, it hides it.
- `Dropdown.make ~keyboard`: what a button drops down can be typed in. It takes
  the keyboard as it opens, and closes when it loses it.
- `Search` is the box to search in, the same in every program: the system's
  text field with a magnifying glass in it, and a hint until something is
  typed.
- Haiku: a shape filled on a `Canvas` has no coloured edges where the system
  smooths text by the parts of a pixel.
- Haiku: a `Text_field` follows what is typed past its end. It was laid out again
  at each letter, and showed its beginning.
- `Sign` is the signs every program draws alike, as a bin, a star, a
  loudspeaker and an arrow up, from Fluent's icons.
- `More_button` is three dots that open a menu of what else can be done with a
  thing, and `Dialog.menu ~marked` ticks what is on.
- `Text_field.make ~on_key` hears the up and down arrows and Enter.
- A canvas stays as far down as it was while its window is resized. One given
  `visible` scrolled back to that part at each step.
- A picture whose size changes while it is read is shown once read, then read
  again at its new size. Each change began the reading again, so a picture not
  yet shown stayed missing for as long as its window was being resized.
- Haiku: what is typed in a `Text_area` just after a style changes is given its
  own. The letters after the first could keep the style from before, and so
  could all typed after them.
- Haiku: a paragraph in a `Tile` or an item takes the colours of the rest while
  it is pressed, and a click on one that cannot be selected is the tile's. It
  stayed white, and kept the click.
- A paragraph's spans each style their own part. Each was given to all of
  it, so it showed in the last span's style alone.
- `Headless.press` presses a button or a checkbox that is in a `Tile`, as a click
  does. It pressed the tile.
- `Headless.resize` makes a canvas wider or narrower, as its window does, and
  `Headless.read_slowly` holds back its pictures.
- `Picture_viewer` shows a picture large, on a dark ground over its whole
  window, as a `Gallery` does, for a program that draws its small ones itself.
  It shows a small copy until the large one is read, and a description under it,
  a long one folded to its first lines.
- `Choice.make ~fitted`: it is as wide as its widest choice, whichever is
  shown, rather than as there is room for, as a toolbar's is to be.
- `Palette.make ~covering`: it lies exactly over the window it was opened from,
  in a colour, rather than above every program's.
- `Empty` keeps the line breaks in its text, and breaks a word too long for a
  line.
- Haiku: a fitted `Scroll` as wide as its `Frame` says is as tall as its text
  once wrapped, and one that is no document shows its scroll bar when that is
  taller than it. It was as tall as the text on one line, and cut the rest.
- Breaking: a `Gallery`'s large picture covers the program's window, as
  `Picture_viewer` does, rather than opening in a window of its own.
- `Sidebar.make` refuses a `foot` that is not `resizable`: it showed none.
- `Locale.date` and `Locale.time` say the day and the minute it is until its
  end. Its last half second was written as the next.
- Haiku: a program that fails, or ends with windows open, ends. It could hang on
  a window not yet shown.
- Haiku: a window with menus of its own and a program menu closes safely: what
  the hidden bar held was used after it was gone.
- Haiku: a window comes back from the full screen with the look it had, a
  document's its resize corner, and one that fits its content stays as large as
  the screen while there.
- Haiku: a `Dialog.menu` whose fiber is cancelled closes. It stayed open until
  answered.
- Haiku: pictures still being read for a canvas that goes are freed, each once
  kept for as long as the program ran, and so is what an alert's answer is sent
  with.
- Haiku: a folded sidebar's name for a line goes when its lines change.
- Haiku: `Package_kit` asks the repositories what is new before it installs a
  package by name, as it did before an update.
- The licence of Fluent's icons, which `Sign` draws, is installed with guitype.
- A handler that sleeps, or works on a system thread, shows what it set before,
  and no longer holds back what others change until it ends.
- Breaking: an effect, a memo or a view that sleeps or waits for a system thread
  raises `Invalid_argument`, as one that waits for a promise did. It went on,
  and left what was made after it to the wrong owner. What `App.run` is given
  may wait.
- The licence of MediaPlayer's buttons, which `Media_buttons` draws on Haiku, is
  installed with guitype.
- Breaking: `Headless` does as Haiku does: a field hears the arrows and Enter
  alone, and nothing `Headless.key` types is Escape; Escape goes to a palette
  or a popover before the window; a window that closed takes its shortcuts
  with it; a menu that is disabled is not selected from, and one that was
  opened goes once it is; a second press comes after a first; an alert is
  pressed before what is under it; and a canvas ends at the last size it asked
  for.
- What the program refuses is not shown: a checkbox, a choice, a list, a table
  or a tab stayed as it was pressed when its handler changed nothing.
- A place that shows one of several views made once shows that one alone, in a
  layout, a `Frame`, a `Show`, a `Match` and a `For`. The last one stayed.
- A `Frame` round another keeps what the inner one gives, and so one round a
  `Search` keeps its width. The outer replaced it whole.
- The tip of a `Search_panel`'s or a `Search_bar`'s picture follows its accessor.
- A `Gallery` with the same picture twice is gone through to its end.
- `Setting.value` gives its default when nothing is kept, also for a type that
  reads an empty text.
- Breaking: `Clipboard.copy` outside `App.run` raises `Invalid_argument`. On
  Haiku it crashed the program.
- Haiku: a program ends safely while a `Dialog.menu` is open or a picture is
  read. It crashed, or left the menu's thread behind.
- Haiku: a window with a program menu and a `Navigator.Menu` closes safely, and
  the menu is there again when the `Navigator.Menu` is made again. Both crashed.
- Haiku: a `Choice`, or its window, goes safely as it is chosen from. The
  program could hang for good.
- Haiku: a `Choice` none of whose choices is chosen shows none. It showed the
  one before.
- Haiku: a `Dropdown` closes also when the view it is under has left the window.
  It stayed on the screen.
- Haiku: a second `App.run` in one process draws its canvases. They were blank.

## 0.8.2 (2026-12-22)

- `Gallery` shows screenshots as a store's page does: in frames that fill the
  width, placed before any picture is read, so that none moves as others
  arrive. One of another shape is cut to fill its frame; one that is pressed is
  shown whole and large, with arrows to those beside it.
- `Drawing.grid` places frames of one size in the columns that fill a width.

## 0.8.1 (2026-12-21)

- A program given a file or an address while it runs brings its main window to
  the front: it stayed behind the program that gave it, so a link followed
  seemed to do nothing.

## 0.8.0 (2026-12-21)

- `Haiku.Deskbar.add` keeps the item in the tray: Deskbar dropped it when an
  update replaced its add-on while the program ran on, and it came back only
  when the program started again.
- Breaking: `Files.folder` answers a `result`, its error why the system has no
  such folder, as where the person's home cannot be written; it answered `""`,
  and `guitype-web` then read the certificates it trusts from the folder the
  program ran in.
- Breaking: a `Search_panel`'s selected item ends with the Enter key's sign
  whether or not it is `numbered`, unless its `selected_end` says otherwise.
- Breaking: `Headless.screen` writes, in brackets beside a view, the sizes and
  colours a program sets on it, so a test that compares a screen sees them.
- `Search_bar` is a `Search_panel` that is part of a window, as a browser's
  address bar: what is found drops down from its field in the same outline.
- `Dropdown` shows views under another, over all else in the window, and leaves
  the keyboard where it was: what a button tells of, or with a `radius` what
  goes on from the view as one panel, round which it takes an `outline` and
  its `outline_width`, or none.
- `Search_panel` takes a `style`, `normal`, `compact`, or either with what a
  program has otherwise, which sets every size, line and colour it draws; all
  in it stays in line whatever the style, and its corners are concentric.
- `Search_panel`'s `picture` may be left out, inside the field, or a button, by
  `on_picture`; what the selected item ends with is `selected_end`; and it
  says what is selected, by `on_select`, what the pointer is over, by
  `on_hover`, and that Enter found nothing, by `on_enter`.
- `Search_field` takes a view `before` its text and one `after`, in its frame,
  its `background`, its text's `color` and its `hint_color`.
- What was one size or colour for every program is a program's to set:
  `Heading`'s and `Title`'s `size`, `Details`' `width` and `names`, the `column`
  of a `Text_area`, a `Tile`'s `icon_size`, an `Icon_button`'s `size`, a
  `Slider`'s `thumb_color` and the `color` of `Media_buttons`.
- `Drawing.font_height` measures the system's font: its ascent, its descent and
  its capitals; `Drawing.muted` is the colour of a text that matters less than
  another, the one guitype's own parts write theirs in.
- `Empty`'s text is in the middle of its room, its lines as far apart as their
  font asks; `Time_field` is as wide as the widest time its clock writes.
- `Headless.point_at` passes over a backdrop that hears no pointer, to what is
  in it, as the system does.
- Haiku: text is centred by the height its own font's capitals have, where it
  was by that of Noto Sans; a search's text is in the middle of a field of any
  height, and its hint on the text's line, where it was a pixel under it.
- Haiku: a `Search_field` with no border kept to its place only until it was
  typed in, and was then 3 pixels to the right.
- Haiku: the corners of a `Palette` leave what it holds alone, and those of a
  `Search_bar`'s list are whole.
- Haiku: a canvas no longer draws over the solid views it holds, however deep
  they are; and a scroll bar with no border rises a pixel, over the line above
  it, only where there is such a line.
- Haiku: a `Time_field`'s menu has the sizes of the system's menus, and a window
  opened beside one in a skin stands clear of it by the system's spacing.
- Haiku: the home folder and the trusted certificates are found where the system
  says, whichever folder that is.

## 0.7.0 (2026-12-19)

A program can show what another draws, live, and has a browser's tabs, menu
button and search; a dialog belongs to the window that asked for it.

- Breaking: `Program.id` answers `None` for a sender with no id, where it
  answered `""`.
- `Live_view` shows what a program draws in memory it shares, frame by frame,
  and hears all that the pointer and the keyboard do to it, as `Live.event`;
  `Headless.live` has it hear one in a test.
- `Drawing.tab_row` draws a row of tabs as the system does, for a program whose
  tabs hold more than `Tabs` gives them, such as a button to close each.
- `Navigator.Menu` is a button holding the program menu, for a window that has no
  menu bar.
- `Palette` takes a `radius`, which rounds its corners.
- `Search_panel` is a search with what it found under it, gone through by the
  keys, as a launcher has it: in a `Palette`, or over a drawing.
- A picture a `Canvas` asks for at another height stays at the one it has until
  it is read: it went, so a drawing that grows with its window flashed as it was
  resized.
- `App.on_open` is given the addresses another program asks for, where it heard
  of files alone.
- `Guitype_haiku.File_type.opener` and `set_opener` read and change the program
  that opens a type, as a browser asks to be the one that opens the web.
- Haiku: a window that is neither the main one nor a `document` has no zoom
  button, as the Human Interface Guidelines ask of a utility window.
- `Headless.key` goes past a canvas that takes no keys, as a window does.
- guitype no longer asks for `mtime` to be installed: only its tests name
  it. A program that names it declares it itself.
- Haiku: a window that a press on a `Canvas` opens takes the keys. The
  pressed window kept them until the pointer let go, so Escape went to it
  and not to the window just opened.
- Haiku: Escape held down counts once. It closed a palette or a popover and
  then, repeated, pressed the Escape of the window under it.
- Haiku: a `Frame` narrower than its room no longer cuts the text that wraps
  in it: a `Column`, `Row`, `Wrap`, `Grid` or `Backdrop` is as tall as it is at
  the frame's width, where it was measured at all the room there was.
- Haiku: a `Frame` with `align=Center` is in the middle, where one holding
  text that wraps was moved off to the right.
- Haiku: a value of `Details` longer than a line is whole where an empty one
  is hidden above it, which cut it to its first line.
- An alert and a file panel belong to the window they were asked from: the
  one whose button, menu or key the handler answers, also after it waited or
  forked a fiber. On Haiku they open over it, and on air/OS they are its
  sheets, as those of the system's own programs are; asked from no window,
  they open from the one last used. `Headless.screen` says which:
  `alert "Remove it?" of "Main"`.
- A window `Window.while_` made in one run is no longer brought to the front
  by `Window.to_front` in the next: a test that ran twice moved a window of
  the second run that had the first one's number.
- `Headless.run` disposes the views when its function raises too.
- Haiku: `Package_kit.change` cancelled after it is confirmed lets the other
  fibers go on while the transaction ends, where the whole program waited
  for it. With no file descriptor left it answers an error, where it raised.
- Haiku: `Keystore.add` keeps a `Certificate` as a certificate, and `keys`
  reads one: it was kept as `Data`, and a certificate another program had
  added made `keys` fail.
- guitype-web: a download that fails names its address without the name,
  the password and the query that were in it, which a program logs or
  shows.
- ppx_guitype: a tag in a module that starts with a small letter is refused
  with the name to write, `<Layout.Row>` for `<Layout.row>`, where the
  refusal repeated the tag.

## 0.6.1 (2026-12-16)

A program that draws long shapes no longer ends, and one that moves a picture
does so smoothly.

- Haiku: drawing a shape of thousands of points, as a coastline is, no longer
  ends the program.
- Haiku: a canvas that shows a `Picture` no longer reads the whole of it each
  time it is drawn again, which made dragging a large one slow.
- Haiku: it builds on Haiku R1/beta6.

## 0.6.0 (2026-12-15)

What Haiku alone has and what asks the web are libraries of their own, and a
program can speak to another, split its window, and manage packages.

- Breaking: `Guitype.Haiku` is a library of its own, `guitype.haiku`, its
  module `Guitype_haiku`, so that a program's `dune` file says whether it is
  Haiku's alone. A program that uses it adds `guitype.haiku` to its
  `libraries` and writes `Guitype_haiku.Attribute` for `Haiku.Attribute`.
- Breaking: `Download` is a package of its own, `guitype-web`, its module
  `Guitype_web`, over Spindle's HTTP client where it was libcurl, so that a
  program that asks nothing of the web carries no HTTPS. A program that
  downloads adds `guitype-web` to its `libraries`, makes one `Guitype_web.t`
  as it starts, with `Guitype_web.create ~sw ~net ~mono_clock ~about`, and
  writes `Guitype_web.download web ~url path` for `Download.file ~url path`.
  `~on_progress` is new, and hears the bytes fetched so far, every half
  second. A `file:` address is no longer read, and a download whose server
  says nothing for 30 seconds ends, whatever its `~timeout`.
  A server too busy that says when to ask again is asked again then.
- `Guitype_web.client`: Spindle's client itself, which trusts the authorities
  the system does, for answers read into memory, streams and WebSockets, and
  `Guitype_web.request`: an address as that client takes it.
- `Guitype_haiku.Package_kit`: the packages Haiku's repositories offer and
  those installed, and installing, updating and uninstalling them, with the
  plan answered before anything changes.
- `Extension`: what a library of one system's own, as `guitype.haiku` is,
  hears its system through.
- Haiku: a picture shown smaller than it is, as an icon, a cover or a file's
  thumbnail, is made of all its pixels, where one shrunk to less than half
  its size skipped most of them and looked jagged.
- Haiku: a `Canvas` drawn again shows whole at once, where it was cleared
  and drawn shape by shape on the screen, which flickered as it moved. One
  whose shapes only follow those it already shows paints those alone, so a
  trail may grow to thousands.
- Haiku: an icon is made at the screen's density, so it is sharp on a screen
  drawn at 200%, where it was made at half the size and enlarged.
- A handler given to `App.on_open` and the others is still heard once the
  owner of the one before it is disposed, which took it away too.
- Haiku: a window the person cannot resize fits what it shows as that
  changes, as a value that wraps onto another line or a row shown, not only
  as it opens.
- Haiku: settings written at once, as a window's place and a setting are,
  no longer leave a settings file that is no message, and one left so is
  begun again rather than failing every setting kept after it.
- `Program.send`, `Program.reply`, `Program.on_message`: programs send each
  other messages, each a name and its fields, a `Message.t`; one sent to a
  program not running starts it, and the one that hears it answers as many
  times as it has answers. `on_message ~from` hears one program's alone, as a
  library that asks a server does beside the program's own handler.
  `Headless.receive` has a program under test hear one. On Haiku a name of
  four characters is the message's code, so any of its programs can join in.
- `Message`: fields with a name and a value each, which
  `Guitype_haiku.Message` reads from a file and writes to one.
- `Program.installed`: whether a program is on the computer.
- `Paragraph`'s `selectable`: a paragraph on a backdrop, as a code block's
  is, can be selected and copied when the program asks.
- `Files.free_space`: the bytes free on the disk that holds a path, as a
  program asks before it writes a large file.
- Haiku: a download that cannot be written says why, as "No space left on
  device", before the address it came from, which follows it.
- Haiku: a `Sidebar` made wider or narrower draws its entries again, cut
  to the new width, leaving none of the old behind.
- `Label.make ~align`, `Heading.make ~align`, `Title.make ~align`: where
  the text keeps in the width it is given, as an empty page's words are
  centred.
- Haiku: `Pages` take the limits of every page, not of the shown one alone,
  so their window keeps its size whichever is shown, and the shown page
  fills it.
- Haiku: `Glue` takes only the room nothing beside it takes, so a label that
  may be cut short shows whole where there is room.
- Haiku: the main window's frame, and each skin window's place, is kept once
  it has stood still half a second, not only as it closes: a program
  stopped at shutdown, or killed, keeps them too.
- Haiku: every window's place, and its size where the person can change it,
  is kept between runs, not the main window's and a skin window's alone:
  each under the title it first shows with.
- `Wrap`: children side by side while they fit, and on as many lines as
  they need once they do not, each line from the left, as a page's heading
  and its buttons in a narrow window.
- Haiku: a `Scroll` with a `Grid` in it is at least as tall as a row of
  the grid's cards, so its window cannot be made too short to show one.
- `Empty`: what a page shows when it has nothing to, a bold title and a
  hint centred in its room, as a search that found nothing, each wrapped
  within a margin of an em.
- Haiku: an `Icon.Picture` of a file over a megabyte shows, as a large
  photograph does, where before it showed nothing.
- Haiku: a `Text_field` or `Search_field` keeps what is typed in it when
  the app sends the text back late, as typing over a selection did, when
  all but the last letter was lost.
- Haiku: a view that changes size twice while its page is hidden shows at
  its last size, not its first, as a library of covers after a search that
  found nothing, which came back one short row.
- `Split`: children side by side, or one above another, with a line between
  that the person drags; each takes its weight's share as the split grows.
- `Text_area.make ~on_submit`: Enter calls it in place of a new line, which
  Shift+Enter makes, as a chat's question box does. `Headless.submit` presses
  it in a test.
- `Sidebar.Text`: an entry with no icon, as a list of chats is.
- `Paragraph.make ~spans`: a paragraph styled as a `Text_area` is, whose
  span types are now `Paragraph`'s, the same.
- `Text_area.make ~border ~placeholder`: a field with no frame, and a faint
  word while it is empty.
- `Text_area.make ~lines`: how tall a field is, 4 lines unless given.
- `Icon_button`: a small round button of a sign the program draws, which
  shows how far its work is.
- `Sidebar.make ~on_menu`, `List_view.make ~on_menu`: an entry pressed with
  the secondary button, for its menu, which `Headless.menu_on` presses in a
  test.
- `Scroll.make ~follow`: it keeps its end in view as its content grows,
  while it was scrolled to the end, as a chat or a log does.
- Haiku: a sidebar's entry too long for its room ends in an ellipsis.
- Haiku: a `Text_area` field has no scroll bar: it scrolls to the cursor.
- `For`'s `Bounded_grid`: a grid of so many columns at most, no wider than
  they get, a point short of room for one more, and no narrower than one
  column as wide as each is then; so neither is its window.
- Haiku: a scrolled view is as wide as its content may be, and no wider.
- Haiku: a scroll bar above a document window's resize knob meets it with
  one line, as Tracker's does, at any font size.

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
