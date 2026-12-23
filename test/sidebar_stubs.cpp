#include "../src/sidebar.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

extern "C" value sidebar_opens(value natural, value em) {
  CAMLparam2(natural, em);
  CAMLreturn(caml_copy_double(sidebar::opens(Double_val(natural), Double_val(em))));
}

extern "C" value sidebar_held(value width, value natural, value em) {
  CAMLparam3(width, natural, em);
  CAMLreturn(caml_copy_double(
      sidebar::held(Double_val(width), Double_val(natural), Double_val(em))));
}

extern "C" value sidebar_dragged(value to, value folded, value natural, value room, value em) {
  CAMLparam5(to, folded, natural, room, em);
  CAMLlocal1(result);
  sidebar::Width width = sidebar::dragged(Double_val(to), Double_val(folded),
                                          Double_val(natural), Double_val(room), Double_val(em));
  result = caml_alloc_tuple(2);
  Store_field(result, 0, caml_copy_double(width.width));
  Store_field(result, 1, Val_bool(width.folded));
  CAMLreturn(result);
}
