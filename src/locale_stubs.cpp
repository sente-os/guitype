#include "clock.h"
#include <DateFormat.h>
#include <String.h>

#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <algorithm>
#include <vector>

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
}

extern "C" {

value gui_locale_date(value seconds) {
  CAMLparam1(seconds);
  BString date;
  if (BDateFormat().Format(date, static_cast<time_t>(Int64_val(seconds)), B_MEDIUM_DATE_FORMAT) !=
      B_OK)
    date = "";
  CAMLreturn(caml_copy_string(date.String()));
}

value gui_locale_country(value unit) {
  BFormattingConventions conventions;
  const char *code = nullptr;
  if (BLocale::Default()->GetFormattingConventions(&conventions) == B_OK)
    code = conventions.CountryCode();
  return caml_copy_string(code == nullptr ? "" : code);
}

value gui_locale_first_weekday(value unit) {
  BWeekday day;
  if (BDateFormat().GetStartOfWeek(&day) != B_OK) day = B_WEEKDAY_MONDAY;
  return Val_int(day);
}

value gui_locale_weekday(value day, value full) {
  CAMLparam2(day, full);
  BString name;
  if (BDateFormat().GetDayName(Int_val(day), name,
                               Bool_val(full) ? B_FULL_DATE_FORMAT : B_SHORT_DATE_FORMAT) != B_OK) name = "";
  CAMLreturn(caml_copy_string(name.String()));
}

static void trim(BString& text) {
  text.Trim();
  if (text.EndsWith("\u202f")) text.Truncate(text.Length() - strlen("\u202f"));
}

value gui_locale_time(value clock, value seconds) {
  CAMLparam2(clock, seconds);
  BString text;
  if (time_format(Int_val(clock))
          .Format(text, static_cast<time_t>(Int64_val(seconds)), B_SHORT_TIME_FORMAT) != B_OK)
    text = "";
  trim(text);
  CAMLreturn(caml_copy_string(text.String()));
}

value gui_locale_time_parts(value clock, value minutes) {
  CAMLparam2(clock, minutes);
  CAMLlocal4(result, list, part, cell);
  struct Part {
    int kind;
    size_t start, end;
  };
  struct tm day = {};
  day.tm_year = 126;
  day.tm_mday = 15;
  day.tm_hour = Int_val(minutes) / 60;
  day.tm_min = Int_val(minutes) % 60;
  day.tm_isdst = -1;
  BTimeFormat format = time_format(Int_val(clock));
  BString text;
  int* places = nullptr;
  int place_count = 0, kind_count = 0;
  BDateElement* kinds = nullptr;
  std::vector<Part> parts;
  if (format.Format(text, places, place_count, mktime(&day), B_SHORT_TIME_FORMAT) == B_OK &&
      format.GetTimeFields(kinds, kind_count, B_SHORT_TIME_FORMAT) == B_OK) {
    auto offset = [&text](int unit) {
      size_t at = 0, length = text.Length();
      for (; unit > 0 && at < length; unit--)
        do at++;
        while (at < length && (text[at] & 0xc0) == 0x80);
      return at;
    };
    for (int i = 0; i < kind_count && i * 2 + 1 < place_count; i++) {
      int kind = kinds[i] == B_DATE_ELEMENT_HOUR     ? 0
                 : kinds[i] == B_DATE_ELEMENT_MINUTE ? 1
                 : kinds[i] == B_DATE_ELEMENT_AM_PM  ? 2
                                                     : -1;
      if (kind >= 0) parts.push_back({kind, offset(places[i * 2]), offset(places[i * 2 + 1])});
    }
  }
  free(places);
  free(kinds);
  trim(text);
  if (parts.empty()) {
    text.SetToFormat("%02d:%02d", day.tm_hour, day.tm_min);
    parts = {{0, 0, 2}, {1, 3, 5}};
  }
  std::sort(parts.begin(), parts.end(),
            [](const Part& a, const Part& b) { return a.start > b.start; });
  list = Val_emptylist;
  for (const Part& each : parts) {
    part = caml_alloc_small(3, 0);
    Field(part, 0) = Val_int(each.kind);
    Field(part, 1) = Val_long(each.start);
    Field(part, 2) = Val_long(each.end);
    cell = caml_alloc_small(2, 0);
    Field(cell, 0) = part;
    Field(cell, 1) = list;
    list = cell;
  }
  result = caml_alloc(2, 0);
  Store_field(result, 0, caml_copy_string(text.String()));
  Store_field(result, 1, list);
  CAMLreturn(result);
}

value gui_locale_month(value year, value month) {
  CAMLparam2(year, month);
  struct tm middle = {};
  middle.tm_year = Int_val(year) - 1900;
  middle.tm_mon = Int_val(month) - 1;
  middle.tm_mday = 15;
  middle.tm_hour = 12;
  middle.tm_isdst = -1;
  BDateFormat format;
  format.SetDateFormat(B_FULL_DATE_FORMAT, "LLLL y");
  BString name;
  if (format.Format(name, mktime(&middle), B_FULL_DATE_FORMAT) != B_OK) name = "";
  CAMLreturn(caml_copy_string(name.String()));
}

}
