#include <caml/alloc.h>
#include <caml/fail.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>

#include <stdio.h>

#define NOT_HERE(name) \
  value name(value unused) { caml_failwith(#name ": only on Haiku"); }

NOT_HERE(gui_download)
NOT_HERE(gui_attribute_read)
NOT_HERE(gui_attribute_write)
NOT_HERE(gui_attribute_copy)
NOT_HERE(gui_attribute_remove)
NOT_HERE(gui_type_install_bytecode)
NOT_HERE(gui_type_install)
NOT_HERE(gui_type_set_rule)
NOT_HERE(gui_type_claim)
NOT_HERE(gui_type_of_file)
NOT_HERE(gui_type_set)
NOT_HERE(gui_folder_find)
NOT_HERE(gui_trash_move)
NOT_HERE(gui_tracker_show)
NOT_HERE(gui_app_file_set_signature)
NOT_HERE(gui_app_file_is_background)
NOT_HERE(gui_deskbar_add)
NOT_HERE(gui_deskbar_remove)
NOT_HERE(gui_deskbar_frame)
NOT_HERE(gui_thumbnail_valid)
NOT_HERE(gui_thumbnail_set)
NOT_HERE(gui_notification_show)
NOT_HERE(gui_message_read)
NOT_HERE(gui_message_write)
NOT_HERE(gui_locale_date)
NOT_HERE(gui_locale_time)
value gui_start(value unused) { return Val_int(3); }
NOT_HERE(gui_stop)
NOT_HERE(gui_poll)
NOT_HERE(gui_apply)
NOT_HERE(gui_program_activate)
NOT_HERE(gui_program_start)
NOT_HERE(gui_setting_get)
NOT_HERE(gui_setting_set)
NOT_HERE(gui_setting_get_text)
NOT_HERE(gui_setting_set_text)
NOT_HERE(gui_download_begin)
NOT_HERE(gui_download_cancel)
NOT_HERE(gui_clipboard_copy)

value gui_locale_first_weekday(value unit) { return Val_int(1); }

value gui_locale_country(value unit) { return caml_copy_string(""); }

value gui_locale_weekday(value day, value full) {
  static const char *const names[] = {"Monday", "Tuesday",  "Wednesday", "Thursday",
                                      "Friday", "Saturday", "Sunday"};
  const char *name = names[(Int_val(day) + 6) % 7];
  return Bool_val(full) ? caml_copy_string(name) : caml_alloc_initialized_string(1, name);
}

value gui_locale_month(value year, value month) {
  static const char *const names[] = {"January",   "February", "March",    "April",
                                      "May",       "June",     "July",     "August",
                                      "September", "October",  "November", "December"};
  return caml_alloc_sprintf("%s %d", names[(Int_val(month) + 11) % 12], Int_val(year));
}

value gui_text_width(value text, value size, value bold, value face) {
  double letters = 0;
  for (const char *s = String_val(text); *s; s++) letters += (*s & 0xc0) != 0x80;
  return caml_copy_double(letters * Double_val(size) / 2);
}

value gui_field_height(value unit) { return caml_copy_double(2); }

value gui_locale_time_parts(value clock, value minutes) {
  CAMLparam0();
  CAMLlocal4(result, list, part, cell);
  int hour = Int_val(minutes) / 60, twelve = Int_val(clock) == 1;
  char text[16];
  int colon = snprintf(text, sizeof text, "%d",
                       twelve ? (hour + 11) % 12 + 1 : hour);
  snprintf(text + colon, sizeof text - colon, ":%02d%s", Int_val(minutes) % 60,
           !twelve ? "" : hour < 12 ? " AM" : " PM");
  int places[3][2] = {{0, colon}, {colon + 1, colon + 3}, {colon + 4, colon + 6}};
  list = Val_emptylist;
  for (int i = twelve ? 2 : 1; i >= 0; i--) {
    part = caml_alloc_small(3, 0);
    Field(part, 0) = Val_int(i);
    Field(part, 1) = Val_int(places[i][0]);
    Field(part, 2) = Val_int(places[i][1]);
    cell = caml_alloc_small(2, 0);
    Field(cell, 0) = part;
    Field(cell, 1) = list;
    list = cell;
  }
  result = caml_alloc(2, 0);
  Store_field(result, 0, caml_copy_string(text));
  Store_field(result, 1, list);
  CAMLreturn(result);
}

value gui_font_size(value unit) { return caml_copy_double(10); }
