#include "../src/columns.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

extern "C" value columns_widest(value count, value least, value spacing) {
  CAMLparam3(count, least, spacing);
  CAMLreturn(caml_copy_double(
      columns::widest(Int_val(count), Double_val(least), Double_val(spacing))));
}

extern "C" value columns_narrowest(value count, value least, value spacing) {
  CAMLparam3(count, least, spacing);
  CAMLreturn(caml_copy_double(
      columns::narrowest(Int_val(count), Double_val(least), Double_val(spacing))));
}

extern "C" value columns_fit(value room, value least, value spacing) {
  CAMLparam3(room, least, spacing);
  CAMLlocal2(frames, frame);
  columns::Columns fitted =
      columns::fit(Double_val(room), Double_val(least), Double_val(spacing));
  frames = caml_alloc(fitted.count, 0);
  for (int i = 0; i < fitted.count; i++) {
    frame = caml_alloc(2, 0);
    Store_field(frame, 0, caml_copy_double(fitted.Left(i)));
    Store_field(frame, 1, caml_copy_double(fitted.Width(i)));
    Store_field(frames, i, frame);
  }
  CAMLreturn(frames);
}
