#include <caml/mlvalues.h>

value test_search_field_uncovered_edges(value title) {
  (void)title;
  return Val_int(-1);
}

value test_search_field_selected(value title) {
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

value test_front_look(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_width(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_menu_is_open(value unit) {
  (void)unit;
  return Val_false;
}

value test_front_ask(value asked) {
  (void)asked;
  return Val_unit;
}

value test_front_no_debugger(value title) {
  (void)title;
  return Val_unit;
}

value test_front_press_box(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_box(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_invoke_choice(value title, value other) {
  (void)title;
  (void)other;
  return Val_int(-1);
}

value test_front_choice(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_choice_width(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_open_choice(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_type_in_choice(value title, value typed) {
  (void)title;
  (void)typed;
  return Val_false;
}

value test_front_select_line(value title, value other) {
  (void)title;
  (void)other;
  return Val_int(-1);
}

value test_front_line(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_select_tab(value title, value other) {
  (void)title;
  (void)other;
  return Val_int(-1);
}

value test_front_tab(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_press_text(value title, value other) {
  (void)title;
  (void)other;
  return Val_int(-1);
}

value test_front_color(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_choice_is_open(value title) {
  (void)title;
  return Val_false;
}

value test_front_menu_items(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_is_tracked(value unit) {
  (void)unit;
  return Val_false;
}

value test_front_windows_shown(value unit) {
  (void)unit;
  return Val_int(-1);
}

value test_front_most_width(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_unlike_in_a_part(value title) {
  (void)title;
  return Val_int(-1);
}

value test_front_signal_all_along(value on) {
  (void)on;
  return Val_unit;
}

value test_front_threads_named(value name) {
  (void)name;
  return Val_int(-1);
}

value test_front_click_button(value title) {
  (void)title;
  return Val_int(-1);
}
