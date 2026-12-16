#include "../src/fingerprint.h"

#include <caml/alloc.h>

extern "C" value fingerprint_of(value v) { return caml_copy_int64(fingerprint(v)); }
