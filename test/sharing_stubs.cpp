#include "../src/sharing.h"

#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

#include <vector>

static int made, alive;

struct Thing {
  Thing() { made++, alive++; }
  ~Thing() { alive--; }
};

static sharing::Shared<int, Thing> things;
static std::vector<std::shared_ptr<Thing>> holders;

extern "C" value sharing_hold(value key, value there) {
  bool is_there = Bool_val(there);
  std::shared_ptr<Thing> thing = things.Get(
      Int_val(key), [&] { return is_there ? std::make_shared<Thing>() : nullptr; });
  if (thing != nullptr) holders.push_back(thing);
  return Val_bool(thing != nullptr);
}

extern "C" value sharing_seen(value key) {
  int seen = 0;
  things.Each([&](int held, Thing&) { seen += held == Int_val(key); });
  return Val_int(seen);
}

extern "C" value sharing_let_go(value) {
  holders.clear();
  return Val_unit;
}

extern "C" value sharing_made(value) { return Val_int(made); }
extern "C" value sharing_alive(value) { return Val_int(alive); }
