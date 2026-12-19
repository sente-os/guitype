(lang dune 3.19)

(name guitype)

(implicit_transitive_deps false)

(generate_opam_files true)

(maintainers "Sente")

(authors "Sente")

(license MIT)

(source
 (github sente-os/guitype))

(dialect
 (name mlx)
 (implementation
  (extension mlx)
  (merlin_reader mlx)
  (format
   (run ocamlformat-mlx --impl %{input-file}))
  (preprocess
   (run mlx-pp %{input-file}))))

(package
 (name guitype)
 (synopsis "Desktop programs in OCaml, on the system's own controls")
 (description
  "Native, reactive programs for Haiku.")
 (depends
  (ocaml
   (>= 5.5))
  (eio
   (>= 1.5))
  (mtime
   (and
    :with-test
    (>= 2.1.0)))
  (ptime
   (>= 1.2.0))
  (logs
   (>= 0.7.0))
  (eio_main
   (>= 1.5))
  (mlx
   (>= 0.12))
  (ppx_guitype
   (= :version))
  (alcotest
   (and
    :with-test
    (>= 1.9.1)))
  (qcheck-core
   (and
    :with-test
    (>= 0.91)))
  (qcheck-alcotest
   (and
    :with-test
    (>= 0.91)))
  (ocaml-lsp-server
   (and
    :with-dev-setup
    (>= 1.25.0)))
  (ocamlmerlin-mlx
   (and
    :with-dev-setup
    (>= 0.12)))
  (ocamlformat
   (and
    :with-dev-setup
    (= 0.29.0)))
  (ocamlformat-mlx
   (and
    :with-dev-setup
    (= 0.29.0.1)))
  (hypha-litany
   (and
    :with-dev-setup
    (>= 1.6.0)
    (< 2.0.0)))))

(package
 (name guitype-web)
 (synopsis "What a guitype program asks of the web")
 (description
  "Downloads, and an HTTP client that trusts what the system trusts.")
 (depends
  (ocaml
   (>= 5.5))
  (guitype
   (= :version))
  (eio
   (>= 1.5))
  (mtime
   (>= 2.1.0))
  (ptime
   (>= 1.2.0))
  (spindle-client
   (and
    (>= 0.18.1)
    (< 0.19.0)))
  (spindle-http
   (and
    (>= 0.18.1)
    (< 0.19.0)))
  (x509
   (>= 1.1.1))
  (uri
   (>= 4.4.0))
  (base64
   (>= 3.5.2))
  (alcotest
   (and
    :with-test
    (>= 1.9.1)))
  (eio_main
   (and
    :with-test
    (>= 1.5)))))

(package
 (name ppx_guitype)
 (synopsis "Views for guitype in mlx: tags as calls on its components")
 (description
  "Turns mlx tags into calls on guitype's components.")
 (depends
  (ocaml
   (>= 5.5))
  (ppxlib
   (>= 0.36.0))
  (mlx
   (and
    :with-test
    (>= 0.12)))))
