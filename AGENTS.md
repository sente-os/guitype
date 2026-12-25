# AGENTS.md

guitype is an OCaml library of Hypha Stack, for desktop programs. An app says
once, in guitype's words, what its windows show and do, and a backend turns
that into a system's own controls. Haiku's is the first backend; guitype is
not a Haiku library.

It is three packages: `guitype`, which has what Haiku alone has as its second
library, `guitype.haiku`; `guitype-web`, what a program asks of the web; and
`ppx_guitype`, which turns mlx tags into calls on the components.

## What is shared, and what is a system's

- A backend knows guitype; guitype knows no backend.
- Ask of everything shared, the public API, `native.ml`, `ui.ml`,
  `headless.ml`: would it be said so, and make sense, on a system that is not
  Haiku? A neutral name over one system's mechanism is still a leak.
- What any system could do is guitype's: say it in guitype's words, put it in
  `system.mli` or `toolkit.mli`, and let each backend do it its own way, as
  `Key.t` and `Program.send` are. Haiku's codes, signatures and messengers
  stay in its backend.
- What one system alone has is a library of its own beside guitype, in the
  same package: Haiku's is `guitype.haiku`, in `haiku/`, and macOS's would be
  `guitype.macos`, made with its backend and not before. It has no op, event
  or handler of its own in what is shared: it hears its system through
  `Extension`, as `Guitype_haiku.Query` does.
- What every system does alike but not every program needs, at a cost to
  those that do not, is a package of its own: `guitype-web` carries the web's
  7 MB of HTTPS, and is in OCaml alone.
- Where other systems have the same idea, it is guitype's, under a neutral
  name: a tray item is, Package Kit is not.
- A leak is fixed, never written down as an exception. `guitype` cannot name
  `Guitype_haiku`, which is built on it.

## Commands

```sh
make setup                  # once
make test
make lint
make release VERSION=x.y.z
```

Off Haiku, `src/haiku/`, `haiku/system/`, `web/haiku/`, `test_haiku` and the
backends' C++ are not compiled, and so not linted: build and test a change
of any on Haiku. The headers the tests' own stubs include are compiled
everywhere.

## Layout

```
src/       guitype, and its Haiku backend in C++
  system.mli, toolkit.mli   what every system provides
  haiku/, elsewhere/        the two on Haiku, and stand-ins for tests
  native.ml                 the ops and events between OCaml and a backend
  signs/                    Fluent's icons as it draws them, and their
                            licence; bin/ writes `sign_path.ml` of them, so a
                            new sign is its file and a case of `Sign.t`
haiku/     guitype.haiku: what Haiku alone has, and its C++, but a live
           query's, which is in src/ as it reports through the backend's events
  native.mli, package_kit_native.mli   what it asks of Haiku
  system/, elsewhere/       the two on Haiku, and stand-ins for tests
web/       guitype-web: downloads, and Spindle's HTTP client
  certificates.mli          the authorities trusted, where ca-certs knows none
  haiku/, elsewhere/        the two on Haiku, and ca-certs' own elsewhere
ppx/       ppx_guitype
test/      tests; test_haiku runs on Haiku alone
examples/  never released
```

## Rules

- OCaml never runs on a toolkit's thread.
- A batch of ops is applied whole, every window locked.
- The C++ reads ops, events and keys by their order in `native.ml` and
  `key.ml`; `test_protocol` holds it.
- No type of a private module shows in a public `.mli`, and how a backend does
  its work, as where it writes, stays in the backend.
- A component and its `COVERAGE.md` row land together.
- `Package_kit` changes packages through `BPackageManager`, a private header,
  as pkgman does: on a thread of its own, the plan answered before anything
  changes, and each package at its newest version, whatever its repository's
  priority. Bento and Games share it.
- A carried part lands once, by the system's drop alone: pointer moves are lost
  when the system is busy, and each window hears a release by itself. The
  source waits for the drop to be sent, by a change of its event mask, and
  every window then says it has heard what it was sent. That question goes
  round `kRoundsPastPort` times, as what a program posts to its own window goes
  ahead of what waits in the window's port.
- `kDenseDrag`, in the Haiku backend, is air/OS's private flag that a dragged
  picture is drawn at the screen's density, as its Tracker sets it: without it
  the picture is the wrong size. It is set on a scaled screen alone, which
  Haiku has none of.
- guitype takes capabilities, native defaults and fixes. A measurement or a
  design stays in its app, until several apps share it: it is then one
  component, as `Search_panel` is, and what is one app's own is an argument.
- Every default size yields to the app's `Frame`.
- A window is no larger than its content: `size` is only where it opens,
  and `max_width` and `max_height` the most it grows.
- Use the system's controls; draw what it lacks with `Canvas`, in OCaml.
- Others' work compiled into a package installs its licence with it, and the
  README credits it, as Fluent's icons are.
- No comments in an `.ml`, a `dune` file or the C++, but a licence's notice
  and the root `dune`'s reason for each warning it turns off; an `.mli` says
  each value's contract in odoc, and its `@raise`. Prose short.

## Differences kept

- No package installs a catalogue, `llms.txt`, or pages for agents, and no
  `.mli` names one: guitype has no documentation site to write them from. The
  README links to the interfaces, which are its documents. A site ends this.

- `(lang dune 3.19)`, above Hypha's 3.18: the first to build one
  `foreign_library` per system, as `src/dune` does, and `make lint` refuses
  less. It ends when Hypha's baseline reaches 3.19.

- guitype asks for `eio_main`, `mlx` and `ppx_guitype`, which its own code
  does not name: every program on it runs in Eio's loop and writes its views
  in tags, so `opam install guitype` gives all the README's first program
  needs.

## Refused names allowed

- `src/ui.ml`: `GUI_TRACE` is read, and the trace written to stderr, because
  a script that drives any of our programs sets it, and no program passes it
  on.
- `src/app.ml`: `App.main` prints the error and exits, because it is a whole
  program's, as its `.mli` says.
- `web/haiku/certificates.ml`: the clock is read to tell whether a
  certificate has run out, because it stands in for ca-certs, which reads
  it itself on a system it knows; a time given by the program would be an
  argument Haiku alone used.
- `src/log.ml`: `Log.setup` sets the log's reporter and level, because it is
  what a program calls to configure its log, as Spindle's `Log.setup` is.
- `src/components.ml`: `Search_panel.same_under` compares two views' makers
  with `==`, because a function has no other equality.
- `examples/`, `test_components.mlx` and `test_time_field.mlx` open `Guitype`,
  because its tags name the components.
