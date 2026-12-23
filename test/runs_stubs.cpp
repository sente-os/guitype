#include "../src/runs.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

static void read(value runs, std::vector<int>& starts, std::vector<int>& styles) {
  for (mlsize_t i = 0; i < Wosize_val(runs); i++) {
    starts.push_back(Int_val(Field(Field(runs, i), 0)));
    styles.push_back(Int_val(Field(Field(runs, i), 1)));
  }
}

extern "C" value runs_differing(value had, value wanted, value size) {
  CAMLparam3(had, wanted, size);
  CAMLlocal1(answer);
  std::vector<int> had_starts, had_styles, wanted_starts, wanted_styles;
  read(had, had_starts, had_styles);
  read(wanted, wanted_starts, wanted_styles);
  std::vector<int> found =
      runs::differing(had_starts, wanted_starts, Int_val(size),
                      [&](int i, int j) { return had_styles[i] == wanted_styles[j]; });
  answer = caml_alloc(found.size(), 0);
  for (size_t i = 0; i < found.size(); i++) Store_field(answer, i, Val_int(found[i]));
  CAMLreturn(answer);
}
