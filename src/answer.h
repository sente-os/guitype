#pragma once

#include <SupportDefs.h>
#include <string.h>

#include <string>

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
}

inline value ok_unit() {
  value r = caml_alloc_small(1, 0);
  Field(r, 0) = Val_unit;
  return r;
}

inline value ok(value v) {
  CAMLparam1(v);
  CAMLlocal1(r);
  r = caml_alloc_small(1, 0);
  Field(r, 0) = v;
  CAMLreturn(r);
}

inline value refused(const std::string& message) {
  CAMLparam0();
  CAMLlocal2(r, text);
  text = caml_copy_string(message.c_str());
  r = caml_alloc_small(1, 1);
  Field(r, 0) = text;
  CAMLreturn(r);
}

inline std::string reason(const std::string& what, status_t status) {
  return what + ": " + strerror(status);
}

inline value failure(const std::string& what, status_t status) {
  return refused(reason(what, status));
}
