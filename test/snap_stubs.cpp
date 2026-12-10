#include "../src/snap.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

static snap::Box box_of(value v) {
  return {(float)Int_val(Field(v, 0)), (float)Int_val(Field(v, 1)), (float)Int_val(Field(v, 2)),
          (float)Int_val(Field(v, 3))};
}

static std::vector<snap::Box> boxes_of(value list) {
  std::vector<snap::Box> boxes;
  for (value l = list; l != Val_emptylist; l = Field(l, 1)) boxes.push_back(box_of(Field(l, 0)));
  return boxes;
}

extern "C" value snap_touching(value list) { return Val_int(snap::touching(boxes_of(list), 0).size()); }

extern "C" value snap_hanging(value list) { return Val_int(snap::hanging(boxes_of(list), 0).size()); }

static value pair_of(snap::Offset more) {
  value pair = caml_alloc_small(2, 0);
  Field(pair, 0) = Val_int((int)more.x);
  Field(pair, 1) = Val_int((int)more.y);
  return pair;
}

extern "C" value snap_nearest(value held, value others, value screen) {
  return pair_of(snap::nearest(boxes_of(held), boxes_of(others), box_of(screen)));
}

extern "C" value snap_stretched(value held, value others, value screen) {
  return pair_of(snap::stretched(box_of(held), boxes_of(others), box_of(screen)));
}
