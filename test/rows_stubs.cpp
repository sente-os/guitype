#include "../src/rows.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

static rows::Rows known(value tall) {
  rows::Rows found;
  for (mlsize_t i = 0; i < Wosize_val(tall); i++)
    if (Is_block(Field(tall, i))) found.Learn(i, Double_val(Field(Field(tall, i), 0)));
  return found;
}

extern "C" value rows_height(value tall, value spacing) {
  CAMLparam2(tall, spacing);
  CAMLreturn(caml_copy_double(known(tall).Height(Wosize_val(tall), Double_val(spacing))));
}

extern "C" value rows_top(value tall, value row, value spacing) {
  CAMLparam3(tall, row, spacing);
  CAMLreturn(caml_copy_double(known(tall).Top(Int_val(row), Double_val(spacing))));
}

extern "C" value rows_between(value tall, value top, value bottom, value spacing) {
  CAMLparam4(tall, top, bottom, spacing);
  CAMLlocal1(answer);
  rows::Range range = known(tall).Between(Double_val(top), Double_val(bottom), Wosize_val(tall),
                                          Double_val(spacing));
  answer = caml_alloc_tuple(2);
  Store_field(answer, 0, Val_int(range.first));
  Store_field(answer, 1, Val_int(range.upto));
  CAMLreturn(answer);
}

extern "C" value rows_forgotten(value tall, value count, value spacing) {
  CAMLparam3(tall, count, spacing);
  rows::Rows rows = known(tall);
  rows.Forget();
  CAMLreturn(caml_copy_double(rows.Height(Int_val(count), Double_val(spacing))));
}

extern "C" value rows_learnt_again(value before, value after, value count, value spacing) {
  CAMLparam4(before, after, count, spacing);
  rows::Rows rows = known(before);
  rows.Forget();
  for (mlsize_t i = 0; i < Wosize_val(after); i++)
    if (Is_block(Field(after, i))) rows.Learn(i, Double_val(Field(Field(after, i), 0)));
  CAMLreturn(caml_copy_double(rows.Height(Int_val(count), Double_val(spacing))));
}
