#pragma once

#include <FormattingConventions.h>
#include <Language.h>
#include <Locale.h>
#include <TimeFormat.h>

enum Clock { kSystemClock, kTwelveHours, kTwentyFourHours };

inline BTimeFormat time_format(int clock) {
  BLanguage language;
  BFormattingConventions conventions;
  BLocale::Default()->GetLanguage(&language);
  BLocale::Default()->GetFormattingConventions(&conventions);
  if (clock != kSystemClock) conventions.SetExplicitUse24HourClock(clock == kTwentyFourHours);
  return BTimeFormat(language, conventions);
}
