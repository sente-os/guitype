#include <Application.h>
#include <Bitmap.h>
#include <InterfaceDefs.h>
#include <Screen.h>
#include <TextView.h>
#include <View.h>
#include <Window.h>

#include <caml/memory.h>
#include <caml/mlvalues.h>

#include <cstring>

static BView* named(BView* view, const char* name) {
  if (view->Name() != nullptr && strcmp(view->Name(), name) == 0) return view;
  for (int32 i = 0; i < view->CountChildren(); i++)
    if (BView* found = named(view->ChildAt(i), name)) return found;
  return nullptr;
}

static bool background_at(const BBitmap* shot, int32 x, int32 y, rgb_color background) {
  const uint8* pixel = (const uint8*)shot->Bits() + y * shot->BytesPerRow() + x * 4;
  return pixel[0] == background.blue && pixel[1] == background.green &&
         pixel[2] == background.red;
}

extern "C" value test_search_field_uncovered_edges(value title) {
  CAMLparam1(title);
  BRect frame;
  bool found = false;
  for (int32 i = 0; !found && i < be_app->CountWindows(); i++) {
    BWindow* window = be_app->WindowAt(i);
    if (!window->Lock()) continue;
    if (window->Title() != nullptr && strcmp(window->Title(), String_val(title)) == 0) {
      for (int32 j = 0; !found && j < window->CountChildren(); j++) {
        if (BView* field = named(window->ChildAt(j), "search field")) {
          frame = field->ConvertToScreen(field->Bounds());
          found = true;
        }
      }
    }
    window->Unlock();
  }
  if (!found) CAMLreturn(Val_int(-1));
  BBitmap* shot = nullptr;
  if (BScreen().GetBitmap(&shot, false, &frame) != B_OK || shot == nullptr)
    CAMLreturn(Val_int(-1));
  rgb_color background = ui_color(B_DOCUMENT_BACKGROUND_COLOR);
  int32 middle = shot->Bounds().IntegerWidth() / 2;
  int32 bottom = shot->Bounds().IntegerHeight();
  int uncovered = background_at(shot, middle, 0, background) +
                  background_at(shot, middle, bottom, background);
  delete shot;
  CAMLreturn(Val_int(uncovered));
}

// How much of the text of the window's view that has the keyboard is selected.
extern "C" value test_search_field_selected(value title) {
  int32 selected = -1;
  for (int32 i = 0; i < be_app->CountWindows(); i++) {
    BWindow* window = be_app->WindowAt(i);
    if (!window->Lock()) continue;
    if (window->Title() != nullptr && strcmp(window->Title(), String_val(title)) == 0) {
      if (auto text = dynamic_cast<BTextView*>(window->CurrentFocus())) {
        int32 start, end;
        text->GetSelection(&start, &end);
        selected = end - start;
      }
    }
    window->Unlock();
  }
  return Val_int(selected);
}
