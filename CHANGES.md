# Changes

## 0.2.1 (2026-12-11)

- `Palette` takes its `margin` and `query_height`, in ems.
- Haiku: a press on a `Sidebar`'s selected entry is reported too, so a program
  can return from a page opened under it.
- Haiku: a `Text_area` in a `Form` is a bordered field of four lines, its label
  at its top.
- Haiku: a `Palette`'s lines are as thick on every side at any scale of the
  screen, and its hint is where what is typed will be.

## 0.2.0 (2026-12-10)

- **Breaking:** `App.about` takes `description`, `maker` and `since` in place
  of `copyright`. Haiku's About is now its own About window, with the program's
  icon.
- Haiku: a setting that cannot be saved leaves those already saved as they
  were, and settings that cannot be read are no longer replaced.

## 0.1.0 (2026-12-10)

First release.
