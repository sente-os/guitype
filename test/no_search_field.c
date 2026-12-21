#include <caml/mlvalues.h>

value test_search_field_uncovered_edges(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_is_active(value title) {
  (void)title;
  return Val_false;
}

value test_front_minimize(value title) {
  (void)title;
  return Val_unit;
}

value test_front_give(value address) {
  (void)address;
  return Val_unit;
}
