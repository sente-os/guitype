let trusted text =
  X509.Certificate.fold_decode_pem_multiple
    (fun trusted -> function
      | Ok certificate -> certificate :: trusted | Error (`Msg _) -> trusted)
    [] text

let chain text =
  X509.Authenticator.chain_of_trust
    ~time:(fun () ->
      Some
        ((Ptime_clock.now
         [@litany.allow
           "restricted-dependency: it stands in for ca-certs, which reads the \
            clock itself where it knows the system"])
           ()))
    (trusted text)

let authenticator () =
  match Guitype.Files.folder System_data with
  | Error (`Storage _) -> None
  | Ok data -> (
      let file = Filename.concat data "ssl/CARootCertificates.pem" in
      match In_channel.with_open_bin file In_channel.input_all with
      | exception Sys_error _ -> None
      | text -> Some (chain text))
