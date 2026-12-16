#pragma once

#include <string>
#include <vector>

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
}

inline value cons(value head, value tail) {
  CAMLparam2(head, tail);
  CAMLlocal1(cell);
  cell = caml_alloc_small(2, 0);
  Field(cell, 0) = head;
  Field(cell, 1) = tail;
  CAMLreturn(cell);
}

inline value string_list(const std::vector<std::string>& strings) {
  CAMLparam0();
  CAMLlocal2(list, s);
  list = Val_emptylist;
  for (auto it = strings.rbegin(); it != strings.rend(); ++it) {
    s = caml_copy_string(it->c_str());
    list = cons(s, list);
  }
  CAMLreturn(list);
}

inline std::vector<std::string> strings_of(value list) {
  std::vector<std::string> strings;
  for (value l = list; l != Val_emptylist; l = Field(l, 1))
    strings.push_back(String_val(Field(l, 0)));
  return strings;
}
