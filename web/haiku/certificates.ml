let file = "/boot/system/data/ssl/CARootCertificates.pem"

let trusted text =
  X509.Certificate.fold_decode_pem_multiple
    (fun trusted -> function
      | Ok certificate -> certificate :: trusted | Error (`Msg _) -> trusted)
    [] text

let authenticator () =
  match In_channel.with_open_bin file In_channel.input_all with
  | exception Sys_error _ -> None
  | text ->
      Some
        (X509.Authenticator.chain_of_trust
           ~time:(fun () ->
             Some
               ((Ptime_clock.now
                [@litany.allow
                  "restricted-dependency: it stands in for ca-certs, which \
                   reads the clock itself where it knows the system"])
                  ()))
           (trusted text))
