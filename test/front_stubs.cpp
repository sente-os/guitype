#include <AppDefs.h>
#include <Application.h>
#include <Message.h>
#include <Window.h>

#include <caml/memory.h>
#include <caml/mlvalues.h>

#include <cstring>

template <typename F>
static bool with_window(const char* title, F f) {
  for (int32 i = 0; i < be_app->CountWindows(); i++) {
    BWindow* window = be_app->WindowAt(i);
    if (!window->Lock()) continue;
    bool named = window->Title() != nullptr && strcmp(window->Title(), title) == 0;
    bool holds = named && f(window);
    window->Unlock();
    if (named) return holds;
  }
  return false;
}

extern "C" value test_front_is_active(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_bool(with_window(String_val(title), [](BWindow* w) { return w->IsActive(); })));
}

extern "C" value test_front_minimize(value title) {
  CAMLparam1(title);
  with_window(String_val(title), [](BWindow* w) {
    w->Minimize(true);
    return true;
  });
  CAMLreturn(Val_unit);
}

extern "C" value test_front_give(value address) {
  CAMLparam1(address);
  BMessage given(B_ARGV_RECEIVED);
  given.AddInt32("argc", 2);
  given.AddString("argv", "guitype-test");
  given.AddString("argv", String_val(address));
  be_app->PostMessage(&given);
  CAMLreturn(Val_unit);
}
