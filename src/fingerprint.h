#pragma once

#include <caml/mlvalues.h>

#include <cstddef>
#include <cstdint>

inline uint64_t fingerprint(value v, uint64_t seed = 14695981039346656037u) {
  auto mix = [&seed](const void* bytes, size_t length) {
    for (size_t i = 0; i < length; i++)
      seed = (seed ^ static_cast<const uint8_t*>(bytes)[i]) * 1099511628211u;
  };
  while (Is_block(v)) {
    tag_t tag = Tag_val(v);
    mix(&tag, sizeof tag);
    if (tag == String_tag || tag == Double_tag || tag == Double_array_tag) {
      mix(String_val(v), Bosize_val(v));
      return seed;
    }
    mlsize_t size = Wosize_val(v);
    if (size == 0) return seed;
    for (mlsize_t i = 0; i + 1 < size; i++) seed = fingerprint(Field(v, i), seed);
    v = Field(v, size - 1);
  }
  mix(&v, sizeof v);
  return seed;
}
