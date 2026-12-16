#pragma once

#include <Message.h>
#include <Rect.h>

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
}

enum Field_kind { kFieldString, kFieldInt32, kFieldInt64, kFieldBool, kFieldFloat, kFieldRect,
                  kFieldMessage };

inline value message_to_ocaml(const BMessage& message) {
  CAMLparam0();
  CAMLlocal5(list, cell, pair, field, payload);
  CAMLlocal1(name_value);
  list = Val_emptylist;
  int32 count = message.CountNames(B_ANY_TYPE);
  for (int32 i = count - 1; i >= 0; i--) {
    char* name;
    type_code type;
    int32 values;
    if (message.GetInfo(B_ANY_TYPE, i, &name, &type, &values) != B_OK) continue;
    for (int32 j = values - 1; j >= 0; j--) {
      int tag;
      switch (type) {
        case B_STRING_TYPE: {
          const char* text;
          if (message.FindString(name, j, &text) != B_OK) continue;
          payload = caml_copy_string(text);
          tag = kFieldString;
          break;
        }
        case B_INT32_TYPE: {
          int32 n;
          if (message.FindInt32(name, j, &n) != B_OK) continue;
          payload = caml_copy_int32(n);
          tag = kFieldInt32;
          break;
        }
        case B_INT64_TYPE: {
          int64 n;
          if (message.FindInt64(name, j, &n) != B_OK) continue;
          payload = caml_copy_int64(n);
          tag = kFieldInt64;
          break;
        }
        case B_BOOL_TYPE: {
          bool b;
          if (message.FindBool(name, j, &b) != B_OK) continue;
          payload = Val_bool(b);
          tag = kFieldBool;
          break;
        }
        case B_FLOAT_TYPE: {
          float f;
          if (message.FindFloat(name, j, &f) != B_OK) continue;
          payload = caml_copy_double(f);
          tag = kFieldFloat;
          break;
        }
        case B_RECT_TYPE: {
          BRect r;
          if (message.FindRect(name, j, &r) != B_OK) continue;
          field = caml_alloc(4, kFieldRect);
          Store_field(field, 0, caml_copy_double(r.left));
          Store_field(field, 1, caml_copy_double(r.top));
          Store_field(field, 2, caml_copy_double(r.right));
          Store_field(field, 3, caml_copy_double(r.bottom));
          tag = -1;
          break;
        }
        case B_MESSAGE_TYPE: {
          BMessage inner;
          if (message.FindMessage(name, j, &inner) != B_OK) continue;
          payload = message_to_ocaml(inner);
          tag = kFieldMessage;
          break;
        }
        default:
          continue;
      }
      if (tag >= 0) {
        field = caml_alloc(1, tag);
        Store_field(field, 0, payload);
      }
      name_value = caml_copy_string(name);
      pair = caml_alloc_tuple(2);
      Store_field(pair, 0, name_value);
      Store_field(pair, 1, field);
      cell = caml_alloc(2, 0);
      Store_field(cell, 0, pair);
      Store_field(cell, 1, list);
      list = cell;
    }
  }
  CAMLreturn(list);
}

inline void message_of_ocaml(value list, BMessage& message) {
  for (value l = list; l != Val_emptylist; l = Field(l, 1)) {
    value pair = Field(l, 0);
    const char* name = String_val(Field(pair, 0));
    value field = Field(pair, 1);
    switch (Tag_val(field)) {
      case kFieldString:
        message.AddString(name, String_val(Field(field, 0)));
        break;
      case kFieldInt32:
        message.AddInt32(name, Int32_val(Field(field, 0)));
        break;
      case kFieldInt64:
        message.AddInt64(name, Int64_val(Field(field, 0)));
        break;
      case kFieldBool:
        message.AddBool(name, Bool_val(Field(field, 0)));
        break;
      case kFieldFloat:
        message.AddFloat(name, Double_val(Field(field, 0)));
        break;
      case kFieldRect:
        message.AddRect(name, BRect(Double_val(Field(field, 0)), Double_val(Field(field, 1)),
                                    Double_val(Field(field, 2)), Double_val(Field(field, 3))));
        break;
      default: {
        BMessage inner;
        message_of_ocaml(Field(field, 0), inner);
        message.AddMessage(name, &inner);
        break;
      }
    }
  }
}
