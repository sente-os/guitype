#include "../src/rows.h"
#include "../src/scrolling.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

#include <algorithm>
#include <set>
#include <vector>

struct Page {
  float top = 0, bar = 0, last = 1000;
  std::set<float> ready;
  std::vector<float> shown, asked;
  scrolling::Hold<Page> hold{*this};

  float Top() const { return top; }
  float Bar(float) const { return bar; }
  float SetBar(float where) {
    where = std::max(0.0f, std::min(last, where));
    if (where != bar) {
      bar = where;
      if (top != where) hold.To(where);
    }
    return bar;
  }
  bool Ready() const { return ready.count(hold.Goal()) != 0; }
  void Move(float where) {
    top = where;
    shown.push_back(where);
    SetBar(where);
  }
  void Look() { asked.push_back(hold.Goal()); }
};

static Page page;

extern "C" value page_open(value) {
  page.~Page();
  new (&page) Page();
  return Val_unit;
}

extern "C" value page_drag(value where) {
  page.SetBar(Int_val(where));
  return Val_unit;
}

extern "C" value page_make(value where) {
  page.ready.insert(Int_val(where));
  page.hold.Arrive();
  return Val_unit;
}

extern "C" value page_shift(value by) {
  page.hold.Shift(Int_val(by));
  return Val_unit;
}

extern "C" value page_top(value) { return Val_int(static_cast<int>(page.top)); }

extern "C" value page_bar(value) { return Val_int(static_cast<int>(page.bar)); }

extern "C" value page_waits(value) { return Val_bool(page.hold.Waits()); }

extern "C" value page_shown(value) {
  CAMLparam0();
  CAMLlocal2(list, cell);
  list = Val_emptylist;
  for (auto it = page.shown.rbegin(); it != page.shown.rend(); ++it) {
    cell = caml_alloc_small(2, 0);
    Field(cell, 0) = Val_int(static_cast<int>(*it));
    Field(cell, 1) = list;
    list = cell;
  }
  CAMLreturn(list);
}

extern "C" value places_show(value places, value laid_out, value drawn, value range) {
  std::vector<std::optional<int>> given;
  for (mlsize_t i = 0; i < Wosize_val(places); i++)
    given.push_back(Is_block(Field(places, i))
                        ? std::optional<int>(Int_val(Field(Field(places, i), 0)))
                        : std::nullopt);
  rows::Places held;
  held.Set(given);
  if (Bool_val(laid_out)) held.LaidOut();
  rows::Range seen{Int_val(Field(range, 0)), Int_val(Field(range, 1))};
  return Val_bool(held.Shows(seen, [&](int child) { return Bool_val(Field(drawn, child)); }));
}

extern "C" value ranges_together(value a, value b) {
  CAMLparam2(a, b);
  CAMLlocal3(list, cell, pair);
  std::vector<rows::Range> found = rows::Together({Int_val(Field(a, 0)), Int_val(Field(a, 1))},
                                                  {Int_val(Field(b, 0)), Int_val(Field(b, 1))});
  list = Val_emptylist;
  for (auto it = found.rbegin(); it != found.rend(); ++it) {
    pair = caml_alloc_small(2, 0);
    Field(pair, 0) = Val_int(it->first);
    Field(pair, 1) = Val_int(it->upto);
    cell = caml_alloc_small(2, 0);
    Field(cell, 0) = pair;
    Field(cell, 1) = list;
    list = cell;
  }
  CAMLreturn(list);
}
