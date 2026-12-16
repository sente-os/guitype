#include "../src/shrink.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

extern "C" value shrink_average(value from, value size, value to_size, value alpha) {
  CAMLparam4(from, size, to_size, alpha);
  CAMLlocal1(to);
  int width = Int_val(Field(size, 0)), height = Int_val(Field(size, 1));
  int to_width = Int_val(Field(to_size, 0)), to_height = Int_val(Field(to_size, 1));
  to = caml_alloc_string((mlsize_t)to_width * to_height * 4);
  shrink::average((const uint8_t*)String_val(from), width, height, width * 4, Bytes_val(to),
                  to_width, to_height, to_width * 4, Bool_val(alpha));
  CAMLreturn(to);
}
