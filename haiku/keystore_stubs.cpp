#include <Key.h>
#include <KeyStore.h>
#include <String.h>

#include <string.h>

#include <string>
#include <vector>

#include "answer.h"

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

namespace {

enum Kind { kPassword, kData, kCertificate };

struct Key {
  int kind;
  int purpose;
  std::string identifier;
  std::string secondary;
  std::string data;
};

class CertificateKey : public BKey {
 public:
  using BKey::BKey;
  BKeyType Type() const override { return B_KEY_TYPE_CERTIFICATE; }
};

const BKeyType kTypes[] = {B_KEY_TYPE_PASSWORD, B_KEY_TYPE_GENERIC, B_KEY_TYPE_CERTIFICATE};

int kind_of(BKeyType type) {
  return type == B_KEY_TYPE_PASSWORD ? kPassword : type == B_KEY_TYPE_GENERIC ? kData : kCertificate;
}

value failure(status_t status) {
  CAMLparam0();
  CAMLlocal3(r, reason, text);
  if (status == B_NOT_ALLOWED) {
    reason = Val_int(0);
  } else {
    text = caml_copy_string(strerror(status));
    reason = caml_alloc_small(1, 0);
    Field(reason, 0) = text;
  }
  r = caml_alloc_small(1, 1);
  Field(r, 0) = reason;
  CAMLreturn(r);
}

value result(status_t status) { return status == B_OK ? ok(Val_unit) : failure(status); }

value strings(const std::vector<std::string>& all) {
  CAMLparam0();
  CAMLlocal3(list, cell, text);
  list = Val_emptylist;
  for (auto it = all.rbegin(); it != all.rend(); ++it) {
    text = caml_copy_string(it->c_str());
    cell = caml_alloc(2, 0);
    Store_field(cell, 0, text);
    Store_field(cell, 1, list);
    list = cell;
  }
  CAMLreturn(list);
}

value data_string(const std::string& data) {
  value v = caml_alloc_string(data.size());
  memcpy(Bytes_val(v), data.data(), data.size());
  return v;
}

Key key_of_ocaml(value v) {
  return {Int_val(Field(v, 0)), Int_val(Field(v, 1)), String_val(Field(v, 2)),
          String_val(Field(v, 3)),
          std::string(String_val(Field(v, 4)), caml_string_length(Field(v, 4)))};
}

status_t change(const std::string& keyring, const Key& k, bool adding) {
  BKeyStore store;
  BKeyPurpose purpose = (BKeyPurpose)(k.purpose + 1);
  const char* secondary = k.secondary.empty() ? NULL : k.secondary.c_str();
  if (k.kind == kPassword) {
    BPasswordKey key(k.data.c_str(), purpose, k.identifier.c_str(), secondary);
    return adding ? store.AddKey(keyring.c_str(), key) : store.RemoveKey(keyring.c_str(), key);
  }
  const uint8* data = (const uint8*)k.data.data();
  if (k.kind == kCertificate) {
    CertificateKey key(purpose, k.identifier.c_str(), secondary, data, k.data.size());
    return adding ? store.AddKey(keyring.c_str(), key) : store.RemoveKey(keyring.c_str(), key);
  }
  BKey key(purpose, k.identifier.c_str(), secondary, data, k.data.size());
  return adding ? store.AddKey(keyring.c_str(), key) : store.RemoveKey(keyring.c_str(), key);
}

value change_stub(value keyring, value key, bool adding) {
  CAMLparam2(keyring, key);
  std::string name = String_val(keyring);
  Key k = key_of_ocaml(key);
  caml_release_runtime_system();
  status_t status = change(name, k, adding);
  caml_acquire_runtime_system();
  CAMLreturn(result(status));
}

}

extern "C" value gui_keystore_keyrings(value unit) {
  CAMLparam1(unit);
  std::vector<std::string> found;
  caml_release_runtime_system();
  BKeyStore store;
  uint32 cookie = 0;
  BString keyring;
  status_t status;
  while ((status = store.GetNextKeyring(cookie, keyring)) == B_OK) found.push_back(keyring.String());
  caml_acquire_runtime_system();
  if (status != B_ENTRY_NOT_FOUND) CAMLreturn(failure(status));
  CAMLreturn(ok(strings(found)));
}

extern "C" value gui_keystore_keys(value keyring) {
  CAMLparam1(keyring);
  CAMLlocal5(list, cell, record, identifier, secondary);
  CAMLlocal1(data);
  std::string name = String_val(keyring);
  std::vector<Key> found;
  status_t status = B_ENTRY_NOT_FOUND;
  caml_release_runtime_system();
  BKeyStore store;
  for (BKeyType type : kTypes) {
    uint32 cookie = 0;
    for (;;) {
      BPasswordKey password;
      CertificateKey certificate;
      BKey other;
      BKey& key = type == B_KEY_TYPE_PASSWORD      ? (BKey&)password
                  : type == B_KEY_TYPE_CERTIFICATE ? (BKey&)certificate
                                                   : other;
      status = store.GetNextKey(name.c_str(), type, B_KEY_PURPOSE_ANY, cookie, key);
      if (status != B_OK) break;
      std::string bytes = type == B_KEY_TYPE_PASSWORD
                              ? std::string(password.Password())
                              : std::string((const char*)key.Data(), key.DataLength());
      found.push_back({kind_of(type), (int)key.Purpose() - 1, key.Identifier(),
                       key.SecondaryIdentifier(), bytes});
    }
    if (status != B_ENTRY_NOT_FOUND) break;
  }
  caml_acquire_runtime_system();
  if (status != B_ENTRY_NOT_FOUND) CAMLreturn(failure(status));
  list = Val_emptylist;
  for (auto it = found.rbegin(); it != found.rend(); ++it) {
    identifier = caml_copy_string(it->identifier.c_str());
    secondary = caml_copy_string(it->secondary.c_str());
    data = data_string(it->data);
    record = caml_alloc(5, 0);
    Store_field(record, 0, Val_int(it->kind));
    Store_field(record, 1, Val_int(it->purpose < 0 ? 0 : it->purpose));
    Store_field(record, 2, identifier);
    Store_field(record, 3, secondary);
    Store_field(record, 4, data);
    cell = caml_alloc(2, 0);
    Store_field(cell, 0, record);
    Store_field(cell, 1, list);
    list = cell;
  }
  CAMLreturn(ok(list));
}

extern "C" value gui_keystore_add(value keyring, value key) {
  return change_stub(keyring, key, true);
}

extern "C" value gui_keystore_remove(value keyring, value key) {
  return change_stub(keyring, key, false);
}

extern "C" value gui_keystore_applications(value keyring) {
  CAMLparam1(keyring);
  std::string name = String_val(keyring);
  std::vector<std::string> found;
  caml_release_runtime_system();
  BKeyStore store;
  uint32 cookie = 0;
  BString signature;
  status_t status;
  while ((status = store.GetNextApplication(name.c_str(), cookie, signature)) == B_OK)
    found.push_back(signature.String());
  caml_acquire_runtime_system();
  if (status != B_ENTRY_NOT_FOUND) CAMLreturn(failure(status));
  CAMLreturn(ok(strings(found)));
}

extern "C" value gui_keystore_remove_application(value keyring, value signature) {
  CAMLparam2(keyring, signature);
  std::string name = String_val(keyring), app = String_val(signature);
  caml_release_runtime_system();
  status_t status = BKeyStore().RemoveApplication(name.c_str(), app.c_str());
  caml_acquire_runtime_system();
  CAMLreturn(result(status));
}
