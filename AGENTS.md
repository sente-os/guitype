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
- Use the system's controls; draw what it lacks with `Canvas`, in OCaml.
- No comments; prose short.
