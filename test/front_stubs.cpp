#include <AppDefs.h>
#include <Application.h>
#include <Bitmap.h>
#include <Button.h>
#include <CheckBox.h>
#include <ListView.h>
#include <MenuBar.h>
#include <MenuField.h>
#include <MenuItem.h>
#include <Message.h>
#include <Messenger.h>
#include <OS.h>
#include <PopUpMenu.h>
#include <Roster.h>
#include <Screen.h>
#include <TabView.h>
#include <TextView.h>
#include <Window.h>

#include <signal.h>
#include <unistd.h>

#include <caml/memory.h>
#include <caml/mlvalues.h>

#include <algorithm>
#include <cmath>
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

template <typename V>
static V* find_view(BView* view) {
  if (V* found = dynamic_cast<V*>(view)) return found;
  for (BView* child = view->ChildAt(0); child != nullptr; child = child->NextSibling())
    if (V* found = find_view<V>(child)) return found;
  return nullptr;
}

template <typename V, typename F>
static int with_view(value title, F f) {
  int answer = -1;
  with_window(String_val(title), [&](BWindow* w) {
    V* view = nullptr;
    for (int32 i = 0; view == nullptr && i < w->CountChildren(); i++)
      view = find_view<V>(w->ChildAt(i));
    if (view != nullptr) answer = f(view);
    return view != nullptr;
  });
  return answer;
}

static BPoint middle(BView* view) {
  BRect bounds = view->Bounds();
  return BPoint(roundf(bounds.Width() / 2), roundf(bounds.Height() / 2));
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

extern "C" value test_front_look(value title) {
  CAMLparam1(title);
  int look = -1;
  with_window(String_val(title), [&look](BWindow* w) {
    look = w->Look();
    return true;
  });
  CAMLreturn(Val_int(look));
}

extern "C" value test_front_width(value title) {
  CAMLparam1(title);
  int width = -1;
  with_window(String_val(title), [&width](BWindow* w) {
    width = w->Bounds().IntegerWidth() + 1;
    return true;
  });
  CAMLreturn(Val_int(width));
}

static value runs_a_thread(const char* name) {
  int32 cookie = 0;
  thread_info thread;
  bool runs = false;
  while (get_next_thread_info(0, &cookie, &thread) == B_OK)
    runs = runs || strcmp(thread.name, name) == 0;
  return Val_bool(runs);
}

extern "C" value test_front_menu_is_open(value unit) {
  (void)unit;
  return runs_a_thread("popup");
}

extern "C" value test_front_is_tracked(value unit) {
  (void)unit;
  return runs_a_thread("menu_tracking");
}

extern "C" value test_front_ask(value asked) {
  CAMLparam1(asked);
  static const uint32 kAsked[] = {B_SILENT_RELAUNCH, 'gset', B_QUIT_REQUESTED, 'gtry'};
  BMessage message(kAsked[Int_val(asked)]);
  message.AddRect("frame", BRect(1, 2, 3, 4));
  be_app->PostMessage(&message);
  CAMLreturn(Val_unit);
}

extern "C" value test_front_no_debugger(value unit) {
  disable_debugger(1);
  return unit;
}

extern "C" value test_front_press_box(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(with_view<BCheckBox>(title, [](BCheckBox* box) {
    box->SetValue(!box->Value());
    box->Invoke();
    return 0;
  })));
}

extern "C" value test_front_box(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(with_view<BCheckBox>(title, [](BCheckBox* box) { return box->Value(); })));
}

extern "C" value test_front_invoke_choice(value title, value index) {
  CAMLparam2(title, index);
  CAMLreturn(Val_int(with_view<BMenuField>(title, [&](BMenuField* field) {
    BInvoker* item = field->Menu()->ItemAt(Int_val(index));
    return item == nullptr ? -1 : item->Invoke();
  })));
}

extern "C" value test_front_choice(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(with_view<BMenuField>(title, [](BMenuField* field) {
    BMenuItem* marked = field->Menu()->FindMarked();
    return marked == nullptr ? -2 : field->Menu()->IndexOf(marked);
  })));
}

extern "C" value test_front_choice_width(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(with_view<BMenuField>(
      title, [](BMenuField* field) { return field->Bounds().IntegerWidth() + 1; })));
}

// As the pointer pressed and let go in its middle.
static int click(BView* view) {
  BPoint where = middle(view);
  BMessage press(B_MOUSE_DOWN);
  press.AddInt64("when", system_time());
  press.AddPoint("be:view_where", where);
  press.AddPoint("screen_where", view->ConvertToScreen(where));
  press.AddInt32("buttons", B_PRIMARY_MOUSE_BUTTON);
  press.AddInt32("modifiers", 0);
  press.AddInt32("clicks", 1);
  if (view->Window()->PostMessage(&press, view) != B_OK) return -1;
  BMessage release(B_MOUSE_UP);
  release.AddInt64("when", system_time());
  release.AddPoint("be:view_where", where);
  release.AddPoint("screen_where", view->ConvertToScreen(where));
  release.AddInt32("buttons", 0);
  release.AddInt32("modifiers", 0);
  return view->Window()->PostMessage(&release, view) == B_OK ? 0 : -1;
}

extern "C" value test_front_open_choice(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(with_view<BMenuField>(title, click)));
}

extern "C" value test_front_click_button(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(with_view<BButton>(title, click)));
}

extern "C" value test_front_choice_is_open(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_bool(with_view<BMenuField>(title, [](BMenuField* field) {
    return field->Menu()->Window() == nullptr ? 0 : 1;
  }) == 1));
}

extern "C" value test_front_type_in_choice(value title, value typed) {
  CAMLparam2(title, typed);
  BMenu* menu = nullptr;
  with_view<BMenuField>(title, [&menu](BMenuField* field) {
    menu = field->Menu();
    return 0;
  });
  BMessenger open(menu);
  if (menu == nullptr || menu->Window() == nullptr || !open.IsValid()) CAMLreturn(Val_false);
  const char bytes[] = {static_cast<char>(Int_val(typed)), 0};
  BMessage key(B_KEY_DOWN);
  key.AddInt64("when", system_time());
  key.AddInt32("modifiers", 0);
  key.AddInt32("key", 0);
  key.AddInt8("byte", bytes[0]);
  key.AddString("bytes", bytes);
  key.AddInt32("raw_char", bytes[0]);
  open.SendMessage(&key);
  CAMLreturn(Val_true);
}

extern "C" value test_front_select_line(value title, value index) {
  CAMLparam2(title, index);
  CAMLreturn(Val_int(with_view<BListView>(title, [&](BListView* list) {
    list->Select(Int_val(index));
    return 0;
  })));
}

extern "C" value test_front_line(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(
      with_view<BListView>(title, [](BListView* list) { return list->CurrentSelection(); })));
}

extern "C" value test_front_select_tab(value title, value index) {
  CAMLparam2(title, index);
  CAMLreturn(Val_int(with_view<BTabView>(title, [&](BTabView* tabs) {
    tabs->Select(Int_val(index));
    return 0;
  })));
}

extern "C" value test_front_tab(value title) {
  CAMLparam1(title);
  CAMLreturn(
      Val_int(with_view<BTabView>(title, [](BTabView* tabs) { return tabs->Selection(); })));
}

extern "C" value test_front_press_text(value title, value down) {
  CAMLparam2(title, down);
  CAMLreturn(Val_int(with_view<BTextView>(title, [&](BTextView* text) {
    BPoint where = middle(text);
    if (Bool_val(down))
      text->MouseDown(where);
    else
      for (BView* view = text; view != nullptr; view = view->Parent()) {
        view->MouseUp(where);
        view->ConvertToParent(&where);
      }
    return text->ViewUIColor() == B_LIST_SELECTED_BACKGROUND_COLOR ? 1 : 0;
  })));
}

extern "C" value test_front_color(value title) {
  CAMLparam1(title);
  BRect pixel;
  with_window(String_val(title), [&pixel](BWindow* w) {
    BRect frame = w->Frame();
    pixel = BRect(0, 0, 0, 0).OffsetToCopy(roundf((frame.left + frame.right) / 2),
                                           roundf((frame.top + frame.bottom) / 2));
    return true;
  });
  int color = -1;
  BBitmap* seen = nullptr;
  if (pixel.IsValid() && BScreen().GetBitmap(&seen, false, &pixel) == B_OK) {
    const uint8* bits = static_cast<const uint8*>(seen->Bits());
    color = bits[2] << 16 | bits[1] << 8 | bits[0];
  }
  delete seen;
  CAMLreturn(Val_int(color));
}

extern "C" value test_front_menu_items(value title) {
  CAMLparam1(title);
  CAMLreturn(Val_int(with_view<BMenuBar>(title, [](BMenuBar* bar) {
    BMenuItem* first = bar->ItemAt(0);
    return first == nullptr || first->Submenu() == nullptr ? 0 : first->Submenu()->CountItems();
  })));
}

extern "C" value test_front_windows_shown(value unit) {
  (void)unit;
  int shown = 0;
  for (int32 i = 0; i < be_app->CountWindows(); i++) {
    BWindow* window = be_app->WindowAt(i);
    if (window == nullptr || !window->Lock()) continue;
    if (!window->IsHidden()) shown++;
    window->Unlock();
  }
  return Val_int(shown);
}

extern "C" value test_front_most_width(value title) {
  CAMLparam1(title);
  float least = 0, most = 0, low = 0, high = 0;
  with_window(String_val(title), [&](BWindow* window) {
    window->Layout(false);
    window->GetSizeLimits(&least, &most, &low, &high);
    return true;
  });
  CAMLreturn(Val_int(static_cast<int>(std::min(most, 100000.f))));
}

static BView* canvas_in(BView* view) {
  if (view->Name() != nullptr && strcmp(view->Name(), "canvas") == 0) return view;
  for (int32 i = 0; i < view->CountChildren(); i++)
    if (BView* found = canvas_in(view->ChildAt(i))) return found;
  return nullptr;
}

// Of a canvas as wide as what is drawn in it, and alike all along: the rows of
// pixels that a part near its end, drawn again by itself, has unlike the part before
// it. -1 if there is no such canvas, or nothing is drawn there yet.
extern "C" value test_front_unlike_in_a_part(value title) {
  CAMLparam1(title);
  BRect frame;
  bool found = with_window(String_val(title), [&](BWindow* window) {
    BView* canvas = nullptr;
    for (int32 i = 0; canvas == nullptr && i < window->CountChildren(); i++)
      canvas = canvas_in(window->ChildAt(i));
    if (canvas == nullptr) return false;
    BRect part = canvas->Bounds();
    frame = canvas->ConvertToScreen(part);
    part.left = floorf(part.Width() * 3 / 4);
    part.right = part.left + 20;
    canvas->Invalidate(part);
    window->UpdateIfNeeded();
    canvas->Sync();
    return true;
  });
  if (!found) CAMLreturn(Val_int(-1));
  snooze(100000);
  BBitmap* shot = nullptr;
  if (BScreen().GetBitmap(&shot, false, &frame) != B_OK || shot == nullptr)
    CAMLreturn(Val_int(-1));
  int32 width = shot->Bounds().IntegerWidth();
  int32 before = width / 2 * 4, within = (width * 3 / 4 + 10) * 4;
  int unlike = 0;
  bool drawn = false;
  const uint8* first = static_cast<const uint8*>(shot->Bits()) + before;
  for (int32 y = 0; y <= shot->Bounds().IntegerHeight(); y++) {
    const uint8* row = static_cast<const uint8*>(shot->Bits()) + y * shot->BytesPerRow();
    unlike += memcmp(row + before, row + within, 3) != 0;
    drawn = drawn || memcmp(row + before, first, 3) != 0;
  }
  delete shot;
  CAMLreturn(Val_int(drawn ? unlike : -1));
}

static bool signalling = false;
static thread_id signaller = -1;

// Signals the program, not one thread of it, as the system does when a program
// it started ends.
// Seldom enough that one is handled before the next: Haiku on x86_64
// may otherwise lose what the thread was at work on.
static int32 signal_the_program(void*) {
  sigset_t none_here;
  sigemptyset(&none_here);
  sigaddset(&none_here, SIGUSR1);
  sigprocmask(SIG_BLOCK, &none_here, nullptr);
  while (signalling) {
    kill(getpid(), SIGUSR1);
    snooze(4000);
  }
  return 0;
}

extern "C" value test_front_signal_all_along(value on) {
  signalling = Bool_val(on);
  if (signalling) {
    struct sigaction heard = {};
    heard.sa_handler = [](int) {};
    // OCaml's own stacks are too small for a handler.
    heard.sa_flags = SA_ONSTACK;
    sigaction(SIGUSR1, &heard, nullptr);
    signaller = spawn_thread(signal_the_program, "signaller", B_NORMAL_PRIORITY, nullptr);
    resume_thread(signaller);
  } else {
    status_t exit_value;
    while (wait_for_thread(signaller, &exit_value) == B_INTERRUPTED) {
    }
  }
  return Val_unit;
}

extern "C" value test_front_threads_named(value name) {
  int count = 0;
  int32 cookie = 0;
  thread_info info;
  while (get_next_thread_info(B_CURRENT_TEAM, &cookie, &info) == B_OK)
    count += strcmp(info.name, String_val(name)) == 0;
  return Val_int(count);
}
