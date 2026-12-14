# guitype

Desktop programs in OCaml, for [Haiku](https://www.haiku-os.org) and
[air/OS](https://airos.works).

- **Native**: the system's own controls.
- **Reactive**: only what changed is updated.
- **Tags**: views are written in [mlx](https://github.com/ocaml-mlx/mlx).
- **Concurrent**: handlers are [Eio](https://github.com/ocaml-multicore/eio) fibers.
- **Testable**: views run as text in tests.

## Install

```sh
opam repo add open-opam https://github.com/open-opam/opam-repository.git
opam install guitype
```

`dune-project`:

```lisp
(dialect
 (name mlx)
 (implementation
  (extension mlx)
  (preprocess (run mlx-pp %{input-file}))))
```

`dune`:

```lisp
(executable
 (name counter)
 (libraries guitype eio_main)
 (preprocess (pps ppx_guitype)))
```

## Example

`counter.mlx`:

```ocaml
open Guitype
module R = Reactive

let counter () =
  let count, set_count = R.create_signal 0 in
  <Window title="Counter" on_close=App.quit>
    <Label>(Int.to_string (R.get count))</Label>
    <Button on_click=(fun () -> R.update set_count succ)>"Add"</Button>
  </Window>

let () =
  Log.setup ();
  Eio_main.run @@ fun _env ->
  App.main ~id:"application/x-vnd.example-counter"
    ~about:{
      name = "Counter";
      version = "0.1";
      description = "A button that counts its clicks.";
      maker = "Me";
      since = 2026;
    }
    counter
```

See [examples](examples/), [components](src/components.mli) and
[coverage](COVERAGE.md).
