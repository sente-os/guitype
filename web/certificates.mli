(** The authorities a system trusts, where ca-certs does not know the system. *)

val authenticator : unit -> X509.Authenticator.t option
(** Says whether a certificate is one to trust; [None] leaves it to ca-certs. *)
