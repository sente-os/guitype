# AGENTS.md

guitype is an OCaml library: desktop programs for Haiku and air/OS.

## Commands

```sh
make setup                  # once
make test
make lint
make release VERSION=0.1.0
```

## Layout

```
src/       guitype, and its Haiku backend in C++; system.mli and toolkit.mli
           are what a system provides, from haiku/ or elsewhere/
ppx/       ppx_guitype
test/      tests; test_haiku runs on Haiku alone
examples/  never released
```

## Rules

- OCaml never runs on a toolkit's thread.
- A batch of ops is applied whole, every window locked.
- The C++ reads ops and events by their order in `native.ml`.
- A component and its `COVERAGE.md` row land together.
- guitype takes capabilities, native defaults and fixes. A measurement or a
  design stays in its app.
- Every default size yields to the app's `Frame`.
- A window is no larger than its content: `size` is only where it opens,
  and `max_width` and `max_height` the most it grows.
- Use the system's controls; draw what it lacks with `Canvas`, in OCaml.
- No comments in an `.ml`; an `.mli` says each value's contract in odoc,
  and its `@raise`. Prose short.

## Refused names allowed

- `src/ui.ml`: `GUI_TRACE` is read, and the trace written to stderr, because
  a script that drives any of our programs sets it, and no program passes it
  on.
- `src/app.ml`: `App.main` prints the error and exits, because it is a whole
  program's, as its `.mli` says.
- `src/log.ml`: `Log.setup` sets the log's reporter and level, because it is
  what a program calls to configure its log, as Spindle's `Log.setup` is.
