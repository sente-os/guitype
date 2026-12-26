#include "columns.h"
#include "fingerprint.h"
#include "picture.h"
#include "rows.h"
#include "runs.h"
#include "scrolling.h"
#include "sharing.h"
#include "sidebar.h"
#include "snap.h"
#include <Alert.h>
#include <Application.h>
#include <AbstractLayout.h>
#include <Bitmap.h>
#include <Button.h>
#include <CardLayout.h>
#include <CardView.h>
#include <CheckBox.h>
#include <GradientLinear.h>
#include <GridLayout.h>
#include <GridView.h>
#include <GroupLayout.h>
#include <GroupView.h>
#include <Clipboard.h>
#include <ControlLook.h>
#include <Cursor.h>
#include <Entry.h>
#include <File.h>
#include <IconUtils.h>
#include <FilePanel.h>
#include <FindDirectory.h>
#include <Menu.h>
#include <MenuBar.h>
#include <MenuField.h>
#include <PopUpMenu.h>
#include <MenuItem.h>
#include <LayoutBuilder.h>
#include <LayoutUtils.h>
#include <ListView.h>
#include <MessageFilter.h>
#include <MessageRunner.h>
#include <MimeType.h>
#include <NodeInfo.h>
#include <OS.h>
#include <Path.h>
#include <List.h>
#include <Region.h>
#include <Roster.h>
#include <Screen.h>
#include <ScrollBar.h>
#include <ScrollView.h>
#include <SeparatorView.h>
#include <Shape.h>
#include <Slider.h>
#include <SplitView.h>
#include <StatusBar.h>
#include <SpaceLayoutItem.h>
#include <StringView.h>
#include <TabView.h>
#include <TextControl.h>
#include <TranslationUtils.h>
#include <TextView.h>
#include <Window.h>
#include <private/interface/AboutWindow.h>
#include <private/interface/ColumnListView.h>
#include <private/interface/ColumnTypes.h>
#include <NodeMonitor.h>
#include <DataIO.h>
#include <fs_attr.h>
#include <Query.h>
#include <package/PackageDefs.h>
#include <package/PackageRoster.h>
#include <fs_info.h>
#include <Volume.h>
#include <sys/stat.h>

#include <ctype.h>
#include <math.h>
#include <fcntl.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <errno.h>
#include <stdio.h>
#include <unistd.h>

#include <algorithm>
#include <atomic>
#include <condition_variable>
#include <functional>
#include <limits>
#include <memory>
#include <deque>
#include <mutex>
#include <optional>
#include <map>
#include <set>
#include <string>
#include <thread>
#include <unordered_map>
#include <unordered_set>
#include <vector>

extern "C" {
#include <caml/alloc.h>
#include <caml/fail.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

namespace {

const uint32 kEvent = 'GuiE';

enum Kind : int32 {
  kClick = 0,
  kChange = 1,
  kClose = 2,
  kToggle = 3,
  kSelect = 4,
  kAnswer = 5,
  kChosen = 6,
  kPlaced = 7,
  kCanvas = 8,
  kPointer = 9,
  kEdited = 10,
  kReceived = 11,
  kInWindow = 12,
  kLive = 13,
  kInView = 14,
  kApplied = 15
};

enum Op_tag {
  kWindowCreate,
  kWindowSetTitle,
  kWindowShow,
  kWindowDestroy,
  kLabelCreate,
  kButtonCreate,
  kTextFieldCreate,
  kGroupCreate,
  kSetText,
  kInsert,
  kTakeOut,
  kRemove,
  kCheckboxCreate,
  kSetChecked,
  kSetEnabled,
  kScrollCreate,
  kItemCreate,
  kPagesCreate,
  kSetPage,
  kProgressCreate,
  kSetValue,
  kParagraphCreate,
  kGlueCreate,
  kGridCreate,
  kIconCreate,
  kSetIcon,
  kTabsCreate,
  kAddTab,
  kToolbarCreate,
  kToolButtonCreate,
  kMenuButtonCreate,
  kSetToolbar,
  kAddShortcut,
  kFocus,
  kListCreate,
  kSetItems,
  kSetSelected,
  kSeparatorCreate,
  kMenuCreate,
  kMenuItemCreate,
  kMenuSeparatorCreate,
  kAddMenuItem,
  kAddMenu,
  kAddSettings,
  kAddProgramItem,
  kDetailsCreate,
  kDetailsAdd,
  kSetPictures,
  kAlertShow,
  kPanelShow,
  kAcceptDrops,
  kSetMargin,
  kPaletteCreate,
  kPaletteShow,
  kPopoverCreate,
  kPopoverShow,
  kPopoverDismiss,
  kCanvasCreate,
  kSetCanvasSize,
  kCanvasScroll,
  kMenuShow,
  kSetDrawing,
  kMakeDefault,
  kFormCreate,
  kFormAdd,
  kChoiceCreate,
  kSetChoices,
  kTableCreate,
  kSetRows,
  kDialogDismiss,
  kSkinWindowCreate,
  kPixelCanvasCreate,
  kSetPixelCanvas,
  kSetPlace,
  kAddPicture,
  kDropPicture,
  kSetPixels,
  kSliderCreate,
  kSavePanelShow,
  kMenuAsk,
  kWindowFullScreen,
  kTextAreaCreate,
  kSetTextArea,
  kSetSpans,
  kTextCommand,
  kSetTips,
  kSetFrame,
  kSearchFieldCreate,
  kBackdropCreate,
  kMediaButtonCreate,
  kSetMediaState,
  kMenuChoiceCreate,
  kWindowFront,
  kGridColumns,
  kSplitCreate,
  kWrapCreate,
  kLiveCreate,
  kSetLive,
  kClearLive,
  kSetCursor,
  kDropdownCreate,
  kDropdownShow,
  kSetFieldColors,
  kGridPart,
  kTellActive,
  kTintedCreate,
  kCarry,
  kWindowAt,
};

enum Canvas_event { kSized, kPressed, kMoved, kKey, kFocused, kScrolled, kRead, kSeen, kPressedSecondary, kCarried, kTaken, kPutDown, kLeftIt, kLetGo, kCarriedOff };

enum Key {
  kKeyLeft,
  kKeyRight,
  kKeyUp,
  kKeyDown,
  kKeyPageUp,
  kKeyPageDown,
  kKeyHome,
  kKeyEnd,
  kKeyEnter,
  kKeyEscape,
  kKeyBackspace,
  kKeyDelete,
  kKeyChar,
  kKeyCommand,
};

enum Live_event {
  kLiveResized,
  kLiveFocused,
  kLiveMoved,
  kLivePressed,
  kLiveReleased,
  kLiveScrolled,
  kLiveKeyDown,
  kLiveKeyUp,
  kLiveShown,
  kLiveLeft
};
enum Live_key { kLiveFunction, kLiveNamed, kLiveText, kLiveTab, kLiveInsert };

const char kKeyBytes[] = {B_LEFT_ARROW, B_RIGHT_ARROW, B_UP_ARROW, B_DOWN_ARROW,
                          B_PAGE_UP,    B_PAGE_DOWN,   B_HOME,     B_END,
                          B_ENTER,      B_ESCAPE,      B_BACKSPACE, B_DELETE};

bool held_escape(const BMessage* message) {
  return message->GetInt32("raw_char", 0) == B_ESCAPE && message->HasInt32("be:key_repeat");
}

struct Shortcut {
  char key = 0;
  bool command = false, shift = false;
};

using Color = std::function<rgb_color(const BView*)>;

rgb_color shade(const BView* view, color_which which);

struct Shape {
  enum { kFill, kStroke, kText, kField, kButton, kImage, kIcon, kGradient, kPixels, kTabs } kind;
  Color color;
  std::shared_ptr<BShape> path;
  float width = 0;
  bool round = false;
  std::string text;
  BPoint at;
  int32 align = 0;
  float size = 0;
  bool bold = false;
  int32 face = 0;
  float within = -1;
  bool cut_middle = false;
  BRect frame;
  std::vector<BRect> tabs;
  int32 front = -1;
  bool pressed = false;
  uint32 borders = 0;
  bool focused = false, enabled = true;
  float kept = 0;
  BRect part;
  int32 icon = 0;
  BPoint to;
  Color to_color;
  int32 picture = 0;
  float angle = 0;
  uint64 print = 0;
};

struct Event {
  Kind kind;
  int32 id;
  std::string text;
  bool checked;
  int32 index = 0;
  std::vector<std::string> files;
  BRect place;
  Canvas_event canvas{};
  float x = 0, y = 0, em = 0, by = 0;
  Key key{};
  char typed = 0;
  bool command = false;
  int32 presses = 1;
  float kept = 0;
  int32 from = 0, upto = 0;
  std::string sender, signature;
  std::shared_ptr<BMessage> message;
  Live_event live{};
  Live_key live_key{};
  int32 held = 0;
  std::vector<rows::Range> parts;

  bool Press(char byte) {
    const char* named = std::find(std::begin(kKeyBytes), std::end(kKeyBytes), byte);
    if (named != std::end(kKeyBytes)) {
      key = static_cast<Key>(named - kKeyBytes);
    } else if (byte >= ' ' && byte <= '~') {
      key = kKeyChar;
      typed = byte;
    } else {
      return false;
    }
    return true;
  }
};

struct Op {
  int tag;
  int32 id;
  int32 index;
  int32 child;
  float width, height;
  bool flag;
  int32 font, alignment;
  float spacing;
  std::string text;
  struct Line {
    bool heading;
    int32 icon_kind;
    std::string icon, text;
  };
  std::vector<Line> items;
  std::vector<Shape> shapes;
  std::shared_ptr<std::string> pixels;
  bool traits[7] = {};
  int32 rows_shown = 0;
  float place[4];
  std::vector<std::string> files;
  std::vector<std::pair<std::string, float>> pictures;
  std::string label;
  std::shared_ptr<BShape> sign;
  std::vector<std::shared_ptr<BShape>> signs;
  Shortcut shortcut;
  struct Column {
    std::string title;
    float width;
  };
  std::vector<Column> columns;
  std::vector<std::vector<std::string>> rows;
  struct Mark {
    enum { kPiece, kFill, kWrite } kind;
    int32 picture;
    int32 from_x, from_y, width, height, x, y;
    bool right;
    std::string text;
  };
  std::vector<Mark> marks;
  struct Span {
    int32 from, upto, size;
    bool bold, italic, fixed;
    int32 tone;
  };
  std::vector<Span> spans;
  std::vector<float> weights;
  std::vector<Color> colors;
  std::vector<rgb_color> shades;
  std::vector<std::pair<BRect, std::string>> tips;
  int32 from = 0, upto = 0;
  std::vector<bool> ticks;
  std::vector<std::optional<int>> places;
};

std::mutex shared;
std::deque<Event> events;
std::unordered_map<int32, BWindow*> windows;
int wake_fd = -1;

std::unordered_map<int32, BView*> views;
std::unordered_map<BView*, int32> ids;
std::unordered_map<int32, BLayout*> layouts;
std::unordered_map<int32, BMenu*> menus;
std::unordered_map<int32, BMenuItem*> menu_items;
std::unordered_map<int32, BMessenger> alerts;
class Alert;
std::unordered_map<int32, Alert*> unopened_alerts;

constexpr int32 kNoId = INT32_MIN;
constexpr uint32 kCarriedPart = 'GuiP';
constexpr int32 kRoundsPastPort = 2;

struct Taker {
  int32 window, id;
  BPoint where;
};

struct Carried_part {
  int32 from = kNoId, window = -1;
  BPoint grip, let_go_at;
  std::optional<Taker> taker;
  std::unordered_set<int32> unheard;
} part_carried;

bool is_carried(const BMessage* message) {
  return message != nullptr && message->what == kCarriedPart &&
         message->GetInt32("team", -1) == be_app->Team();
}

struct Sizing {
  BSize least{B_SIZE_UNSET, B_SIZE_UNSET};
  BSize preferred{B_SIZE_UNSET, B_SIZE_UNSET};
  BSize most{B_SIZE_UNSET, B_SIZE_UNSET};
  BAlignment align{B_ALIGN_HORIZONTAL_UNSET, B_ALIGN_VERTICAL_UNSET};
};

struct Sizings {
  Sizing own, wanted;
  bool framed = false;
};

std::unordered_map<BView*, Sizings> sizings;

class FittedScroll;
bool is_fitted(BView* view);
bool shows_backdrop(BView* view);
BWindow* window_of(int32 id);
BView* view_of(int32 id);

void yield_to(float wanted_least, float wanted_most, float natural, float* least,
              float* preferred, float* most) {
  if (wanted_least != B_SIZE_UNSET) {
    *least = wanted_least;
    if (*most != B_SIZE_UNSET) *most = std::max(*most, wanted_least);
    if (*preferred != B_SIZE_UNSET) *preferred = std::max(*preferred, wanted_least);
  }
  if (wanted_most == B_SIZE_UNSET) return;
  *most = wanted_most;
  if (natural > wanted_most || *least > wanted_most) *least = wanted_most;
  if (*preferred != B_SIZE_UNSET) *preferred = std::min(*preferred, wanted_most);
}

void set_sizes(BView* view, const Sizing& sizing) {
  view->SetExplicitMinSize(sizing.least);
  view->SetExplicitPreferredSize(sizing.preferred);
  view->SetExplicitMaxSize(sizing.most);
  view->SetExplicitAlignment(sizing.align);
  for (BView* parent = view->Parent(); parent != nullptr; parent = parent->Parent())
    if (BLayout* layout = parent->GetLayout()) layout->InvalidateLayout();
}

void apply_size(BView* view) {
  const Sizings& kept = sizings[view];
  Sizing now = kept.own;
  set_sizes(view, now);
  if (!kept.framed) return;
  const Sizing& wanted = kept.wanted;
  BSize natural = is_fitted(view) ? BSize(0, 0) : view->MinSize();
  yield_to(wanted.least.width, wanted.most.width, natural.width, &now.least.width,
           &now.preferred.width, &now.most.width);
  yield_to(wanted.least.height, wanted.most.height, natural.height, &now.least.height,
           &now.preferred.height, &now.most.height);
  if (wanted.align.horizontal != B_ALIGN_HORIZONTAL_UNSET)
    now.align.horizontal = wanted.align.horizontal;
  else if (wanted.most.width == B_SIZE_UNLIMITED)
    now.align.horizontal = B_ALIGN_USE_FULL_WIDTH;
  if (wanted.align.vertical != B_ALIGN_VERTICAL_UNSET)
    now.align.vertical = wanted.align.vertical;
  else if (wanted.most.height == B_SIZE_UNLIMITED)
    now.align.vertical = B_ALIGN_USE_FULL_HEIGHT;
  set_sizes(view, now);
}

void own_size(BView* view, BSize least, BSize preferred, BSize most) {
  Sizing& own = sizings[view].own;
  own.least = least;
  own.preferred = preferred;
  own.most = most;
  apply_size(view);
}

void own_align(BView* view, alignment horizontal, vertical_alignment vertical) {
  sizings[view].own.align = BAlignment(horizontal, vertical);
  apply_size(view);
}

const BSize kUnset(B_SIZE_UNSET, B_SIZE_UNSET);

thread_id app_thread = -1;
sem_id app_ready = -1;
status_t app_status = B_ERROR;
std::string app_signature;
bool stopping = false;

std::string app_name, app_version, app_description, app_maker;
int32 app_since = 0;

std::atomic<int32> main_window{-1};
std::atomic<int32> used_window{-1};
const char* const kFrameField = "main window frame";

bool settings_path(BPath* path) {
  if (find_directory(B_USER_SETTINGS_DIRECTORY, path) != B_OK) return false;
  return path->Append((app_name + " settings").c_str()) == B_OK;
}

status_t read_settings(BMessage* settings) {
  BPath path;
  if (!settings_path(&path)) return B_ERROR;
  BFile file(path.Path(), B_READ_ONLY);
  status_t status = file.InitCheck();
  if (status != B_OK) return status;
  off_t size;
  status = file.GetSize(&size);
  if (status != B_OK) return status;
  return size == 0 ? B_ENTRY_NOT_FOUND : settings->Unflatten(&file);
}

status_t flatten_whole(const BMessage& message, BFile* file) {
  status_t status = message.Flatten(file);
  if (status != B_OK) return status;
  off_t size;
  status = file->GetSize(&size);
  if (status != B_OK) return status;
  return size == message.FlattenedSize() ? B_OK : B_DEVICE_FULL;
}

std::mutex settings_writing;

template <typename F>
status_t write_setting(F change) {
  std::lock_guard<std::mutex> guard(settings_writing);
  BMessage settings;
  status_t status = read_settings(&settings);
  if (status == B_BAD_VALUE || status == B_BAD_DATA)
    settings.MakeEmpty();
  else if (status != B_OK && status != B_ENTRY_NOT_FOUND)
    return status;
  change(&settings);
  BPath path;
  if (!settings_path(&path)) return B_ERROR;
  const std::string fresh = std::string(path.Path()) + ".new";
  {
    BFile file(fresh.c_str(), B_WRITE_ONLY | B_CREATE_FILE | B_ERASE_FILE);
    status = file.InitCheck();
    if (status != B_OK) return status;
    status = flatten_whole(settings, &file);
  }
  if (status == B_OK && rename(fresh.c_str(), path.Path()) != 0) status = errno;
  if (status != B_OK) unlink(fresh.c_str());
  return status;
}

value written(status_t status) {
  CAMLparam0();
  CAMLlocal2(result, text);
  if (status == B_OK) {
    result = caml_alloc_small(1, 0);
    Field(result, 0) = Val_unit;
  } else {
    text = caml_copy_string(strerror(status));
    result = caml_alloc_small(1, 1);
    Field(result, 0) = text;
  }
  CAMLreturn(result);
}

bool saved_frame(BRect* frame, const char* field = kFrameField) {
  BMessage settings;
  if (read_settings(&settings) != B_OK || settings.FindRect(field, frame) != B_OK)
    return false;
  return frame->IsValid() && BScreen().Frame().Intersects(*frame);
}

void save_frame(BRect frame, const char* field = kFrameField) {
  write_setting([&](BMessage* settings) {
    settings->RemoveName(field);
    settings->AddRect(field, frame);
  });
}

const char* const kSidebarField = "sidebar width";
const char* const kFoldedField = "sidebar folded";

struct SavedSidebar {
  float ems = 0;
  bool folded = false;
};

SavedSidebar saved_sidebar() {
  BMessage settings;
  SavedSidebar saved;
  if (read_settings(&settings) != B_OK) return saved;
  float ems;
  if (settings.FindFloat(kSidebarField, &ems) == B_OK && ems > 0 && std::isfinite(ems))
    saved.ems = ems;
  saved.folded = settings.GetBool(kFoldedField, false);
  return saved;
}

void save_sidebar(SavedSidebar sidebar) {
  write_setting([&](BMessage* settings) {
    settings->RemoveName(kSidebarField);
    settings->RemoveName(kFoldedField);
    if (sidebar.ems > 0) settings->AddFloat(kSidebarField, sidebar.ems);
    settings->AddBool(kFoldedField, sidebar.folded);
  });
}

void wake() {
  char byte = 0;
  if (write(wake_fd, &byte, 1) < 0) {
  }
}

int32 pushed_in = -1;

void push_in(int32 window) {
  if (window == pushed_in) return;
  events.push_back({kInWindow, window, {}, false});
  pushed_in = window;
}

int32 id_of_window(const BLooper* looper) {
  for (auto& entry : windows)
    if (entry.second == looper) return entry.first;
  return -1;
}

void push(Event event) {
  BLooper* looper = BLooper::LooperForThread(find_thread(NULL));
  {
    std::lock_guard<std::mutex> guard(shared);
    if (event.kind != kApplied) push_in(id_of_window(looper));
    events.push_back(std::move(event));
  }
  wake();
}

void push_canvas(int32 window, int32 id, Canvas_event what, BPoint where = BPoint(0, 0)) {
  Event event{kCanvas, id, {}, false};
  event.canvas = what;
  event.x = where.x;
  event.y = where.y;
  push_in(window);
  events.push_back(std::move(event));
}

void land_part() {
  Carried_part part;
  std::swap(part, part_carried);
  if (!part.taker) push_canvas(part.window, part.from, kPutDown, part.let_go_at - part.grip);
  push_canvas(part.window, part.from, kLetGo);
  if (part.taker) push_canvas(part.taker->window, part.taker->id, kTaken, part.taker->where);
  wake();
}

void part_dropped(BWindow* window, BPoint where);

void drop_heard(int32 window) {
  if (part_carried.unheard.erase(window) != 0 && part_carried.unheard.empty()) land_part();
}

BMessage* event_message(int32 id, Kind kind) {
  BMessage* message = new BMessage(kEvent);
  message->AddInt32("gui:id", id);
  message->AddInt32("gui:kind", kind);
  return message;
}

std::vector<std::string> paths_of(BMessage* message) {
  std::vector<std::string> paths;
  entry_ref ref;
  for (int32 i = 0; message->FindRef("refs", i, &ref) == B_OK; i++)
    paths.push_back(BPath(&ref).Path());
  return paths;
}

const int32 kOpened = 0;

const int32 kReopened = -1;
const int32 kSettingsAsked = -2;
const int32 kQuitAsked = -3;
const uint32 kSettingsMessage = 'gset';
const int32 kTrayClicked = -4;
const int32 kMessageReceived = -5;
const uint32 kTrayMessage = 'gtry';

enum {
  kAlertAnswered = 'gaan',
  kPanelAsked = 'gpsh',
  kPanelChosen = 'gpch',
  kPanelDismissed = 'gpdi',
  kPanelOpen = 'gpop',
  kAlertOpen = 'gaop',
  kToFront = 'gfrt',
  kDropHeard = 'gmhd'
};

bool ask_window(int32 asked, BMessage& message);
void main_window_to_front();
void type_changed(const BMessage& message);
bool redraws_icons(BWindow* window, const BMessage* message);

class Alert : public BAlert {
 public:
  using BAlert::BAlert;

  void Ask(int32 id) {
    BMessage* answered = new BMessage(kAlertAnswered);
    answered->AddInt32("gui:id", id);
    invoker_.reset(new BInvoker(answered, be_app));
    Go(invoker_.get());
  }

 private:
  std::unique_ptr<BInvoker> invoker_;
};

void open_alert(int32 id) {
  Alert* alert = nullptr;
  {
    std::lock_guard<std::mutex> guard(shared);
    auto found = unopened_alerts.find(id);
    if (found == unopened_alerts.end()) return;
    alert = found->second;
    unopened_alerts.erase(found);
  }
  alert->Lock();
  alert->Ask(id);
}

class App : public BApplication {
 public:
  App(const char* signature, status_t* status) : BApplication(signature, status) {}

  void DispatchMessage(BMessage* message, BHandler* handler) override {
    if (message->what == B_SILENT_RELAUNCH) {
      push({kClick, kReopened, {}, false});
      BMessage restore(B_MINIMIZE);
      restore.AddBool("minimize", false);
      for (int32 i = 0; BWindow* window = WindowAt(i); i++) window->PostMessage(&restore);
    }
    if (message->what == B_QUIT_REQUESTED && handler == this && !stopping &&
        message->GetBool("_shutdown_", false))
      QuitRequested();
    else
      BApplication::DispatchMessage(message, handler);
  }

  void RefsReceived(BMessage* message) override {
    Event event{kChosen, kOpened, {}, false};
    event.files = paths_of(message);
    push(std::move(event));
    main_window_to_front();
  }

  void ArgvReceived(int32 argc, char** argv) override {
    Event event{kChosen, kOpened, {}, false};
    for (int32 i = 1; i < argc; i++) {
      BPath path;
      if (strstr(argv[i], "://") != nullptr)
        event.files.push_back(argv[i]);
      else if (BEntry(argv[i]).GetPath(&path) == B_OK)
        event.files.push_back(path.Path());
    }
    if (event.files.empty()) return;
    push(std::move(event));
    main_window_to_front();
  }

  void MessageReceived(BMessage* message) override {
    switch (message->what) {
      case B_META_MIME_CHANGED:
        type_changed(*message);
        break;
      case kAlertAnswered:
        push({kAnswer, message->GetInt32("gui:id", 0), {}, false, message->GetInt32("which", 0)});
        break;
      case kPanelAsked: {
        int32 id = message->GetInt32("gui:id", 0);
        bool folder = message->GetBool("gui:folder", false);
        BMessage chosen(kPanelChosen);
        chosen.AddInt32("gui:id", id);
        BMessenger target(this);
        const char* name = message->GetString("gui:name", nullptr);
        entry_ref in;
        bool starts = get_ref_for_path(message->GetString("gui:in", ""), &in) == B_OK;
        auto panel = new BFilePanel(name != nullptr ? B_SAVE_PANEL : B_OPEN_PANEL, &target,
                                    starts ? &in : nullptr,
                                    folder ? B_DIRECTORY_NODE : B_FILE_NODE | B_DIRECTORY_NODE,
                                    !folder && name == nullptr, &chosen);
        if (name != nullptr)
          panel->SetSaveText(name);
        else
          panel->SetButtonLabel(B_DEFAULT_BUTTON, message->GetString("gui:button", ""));
        if (panel->Window()->Lock()) {
          panel->Window()->SetTitle(message->GetString("gui:title", ""));
          panel->Window()->CenterOnScreen();
          panel->Window()->Unlock();
        }
        {
          std::lock_guard<std::mutex> guard(panels_lock_);
          panels_[panel] = {id, false};
        }
        BMessage open(kPanelOpen);
        open.AddInt32("gui:id", id);
        if (!ask_window(message->GetInt32("gui:window", -1), open)) OpenPanel(id);
        break;
      }
      case kPanelChosen: {
        int32 id = message->GetInt32("gui:id", 0);
        Event event{kChosen, id, {}, false};
        event.files = paths_of(message);
        entry_ref folder;
        const char* name;
        if (message->FindRef("directory", &folder) == B_OK &&
            message->FindString("name", &name) == B_OK)
          event.files = {BPath(BPath(&folder).Path(), name).Path()};
        {
          std::lock_guard<std::mutex> guard(panels_lock_);
          for (auto& entry : panels_)
            if (entry.second.id == id) entry.second.answered = true;
        }
        push(std::move(event));
        break;
      }
      case kPanelDismissed: {
        int32 id = message->GetInt32("gui:id", 0);
        std::lock_guard<std::mutex> guard(panels_lock_);
        for (auto entry = panels_.begin(); entry != panels_.end(); ++entry) {
          if (entry->second.id != id || entry->second.answered) continue;
          delete entry->first;
          panels_.erase(entry);
          break;
        }
        break;
      }
      case B_CANCEL: {
        void* source = nullptr;
        if (message->FindPointer("source", &source) != B_OK) break;
        std::lock_guard<std::mutex> guard(panels_lock_);
        auto found = panels_.find(static_cast<BFilePanel*>(source));
        if (found == panels_.end()) break;
        if (!found->second.answered) push({kChosen, found->second.id, {}, false});
        delete found->first;
        panels_.erase(found);
        break;
      }
      case kSettingsMessage:
        push({kClick, kSettingsAsked, {}, false});
        break;
      case kTrayMessage: {
        Event event{kPlaced, kTrayClicked, {}, false};
        if (message->FindRect("frame", &event.place) == B_OK) push(std::move(event));
        break;
      }
      default:
        if (FromProgram(message))
          Receive(message);
        else
          BApplication::MessageReceived(message);
    }
  }

  void AboutRequested() override {
    BAboutWindow* window = new BAboutWindow(app_name.c_str(), app_signature.c_str());
    window->SetVersion(("Version " + app_version).c_str());
    window->AddDescription(app_description.c_str());
    const char* authors[] = {app_maker.c_str(), nullptr};
    window->AddAuthors(authors);
    window->AddCopyright(app_since, app_maker.c_str());
    window->Show();
  }

  void OpenPanel(int32 id) {
    std::lock_guard<std::mutex> guard(panels_lock_);
    for (auto& entry : panels_)
      if (entry.second.id == id) entry.first->Show();
  }

  bool QuitRequested() override {
    if (stopping) return true;
    {
      std::lock_guard<std::mutex> guard(shared);
      push_in(-1);
      events.push_back({kClick, kQuitAsked, {}, false});
      for (auto& entry : windows) events.push_back({kClose, entry.first, {}, false});
    }
    wake();
    return false;
  }

 private:
  static bool FromProgram(BMessage* message) {
    if (!message->IsSourceRemote() || message->HasSpecifiers()) return false;
    switch (message->what) {
      case B_SILENT_RELAUNCH:
      case B_GET_PROPERTY:
      case B_SET_PROPERTY:
      case B_CREATE_PROPERTY:
      case B_DELETE_PROPERTY:
      case B_COUNT_PROPERTIES:
      case B_EXECUTE_PROPERTY:
      case B_GET_SUPPORTED_SUITES:
        return false;
    }
    return (message->what >> 24) != '_';
  }

  void Receive(BMessage* message) {
    Event event{kReceived, kMessageReceived, {}, false};
    BMessage holder;
    holder.AddMessenger("to", message->ReturnAddress());
    ssize_t size = holder.FlattenedSize();
    event.sender.resize(size);
    if (holder.Flatten(event.sender.data(), size) != B_OK) return;
    app_info info;
    if (be_roster->GetRunningAppInfo(message->ReturnAddress().Team(), &info) == B_OK)
      event.signature = info.signature;
    event.message = std::make_shared<BMessage>(*message);
    push(std::move(event));
  }

  struct Asked {
    int32 id;
    bool answered;
  };
  std::mutex panels_lock_;
  std::map<BFilePanel*, Asked> panels_;
};

struct Declared_key {
  Shortcut shortcut;
  int32 id;
};

BSize item_size(const std::vector<std::string>& items) {
  BPopUpMenu column("measured", false, false);
  for (const std::string& item : items) column.AddItem(new BMenuItem(item.c_str(), nullptr));
  BSize size(0, 0);
  column.GetPreferredSize(&size.width, &size.height);
  if (BMenuItem* first = column.ItemAt(0)) size.height = first->Frame().Height();
  return size;
}

std::mutex asked_menus_lock;
std::unordered_map<int32, BMenu*> asked_menus;
int32 asked_running = 0;
std::condition_variable asked_ended;

// A menu only watches the pointer: the press that closes it, and the wheel
// turned while it is open, still go to the window under it.
std::atomic<int32> menus_open{0};
std::atomic<bigtime_t> menus_closed{0};

void menu_opens() { menus_open++; }

void menu_closes() {
  menus_closed = system_time();
  menus_open--;
}

class MenuedWindow : public BWindow {
 public:
  using BWindow::BWindow;

  ~MenuedWindow() override {
    if (opener_ != nullptr) menu_closes();
  }

  void DispatchMessage(BMessage* message, BHandler* handler) override {
    if (IsMenus(message)) return;
    heard_ = handler;
    BWindow::DispatchMessage(message, handler);
  }

  // Of its menu bars and its pop-up fields.
  void MenusBeginning() override {
    BView* opener = dynamic_cast<BView*>(heard_);
    while (opener != nullptr && !HasMenus(opener)) opener = opener->Parent();
    if (opener == nullptr) opener = KeyMenuBar();
    if (opener == nullptr) return;
    if (opener_ == nullptr) menu_opens();
    opener_ = opener;
  }

  void MenusEnded() override {
    if (opener_ != nullptr) menu_closes();
    opener_ = nullptr;
  }

  // The window is not told that a menu ended if what opened it was taken out
  // of the window first.
  void SettleMenus() {
    if (opener_ != nullptr && !Holds(ChildAt(0))) MenusEnded();
  }

 private:
  static bool HasMenus(BView* view) {
    return dynamic_cast<BMenuField*>(view) != nullptr || dynamic_cast<BMenuBar*>(view) != nullptr;
  }

  // Only compared, as what opened the menu may be deleted by now.
  bool Holds(BView* view) const {
    for (; view != nullptr; view = view->NextSibling())
      if (view == opener_ || Holds(view->ChildAt(0))) return true;
    return false;
  }

  // A window that was busy hears of a press once the menu has closed.
  bool IsMenus(BMessage* message) {
    switch (message->what) {
      case B_MOUSE_DOWN:
        pressed_ = menus_open > 0 || message->GetInt64("when", INT64_MAX) < menus_closed;
        return pressed_;
      case B_MOUSE_UP: {
        bool was = pressed_;
        pressed_ = false;
        return was;
      }
      case B_MOUSE_WHEEL_CHANGED:
        return menus_open > 0;
      default:
        return false;
    }
  }

  BHandler* heard_ = nullptr;  // What the message being dispatched is for.
  BView* opener_ = nullptr;
  bool pressed_ = false;
};

void answer_menu(int32 id, const std::vector<std::string>& items, const std::vector<bool>& ticks) {
  BPopUpMenu menu("asked", false, false);
  for (size_t i = 0; i < items.size(); i++) {
    if (items[i].empty()) {
      menu.AddSeparatorItem();
      continue;
    }
    BMenuItem* item = new BMenuItem(items[i].c_str(), nullptr);
    item->SetMarked(ticks[i]);
    menu.AddItem(item);
  }
  BPoint where;
  uint32 buttons;
  get_mouse(&where, &buttons);
  BRect pressed(where, where);
  pressed.InsetBy(-4, -4);
  {
    std::lock_guard<std::mutex> guard(asked_menus_lock);
    auto asked = asked_menus.find(id);
    if (asked == asked_menus.end()) return;
    asked->second = &menu;
  }
  BMenuItem* chosen = menu.Go(where, false, true, pressed);
  {
    std::lock_guard<std::mutex> guard(asked_menus_lock);
    asked_menus.erase(id);
  }
  Event event{kAnswer, id, {}, false};
  event.index = chosen == nullptr ? -1 : menu.IndexOf(chosen);
  push(std::move(event));
}

void ask_menu(int32 id, const std::vector<std::string>& items, const std::vector<bool>& ticks) {
  {
    std::lock_guard<std::mutex> guard(asked_menus_lock);
    asked_menus[id] = nullptr;
    asked_running++;
    menu_opens();
  }
  std::thread([id, items, ticks] {
    answer_menu(id, items, ticks);
    menu_closes();
    std::lock_guard<std::mutex> guard(asked_menus_lock);
    asked_running--;
    asked_ended.notify_all();
  }).detach();
}

bool close_menu(int32 id) {
  std::lock_guard<std::mutex> guard(asked_menus_lock);
  auto asked = asked_menus.find(id);
  if (asked == asked_menus.end()) return true;
  BMenu* menu = asked->second;
  if (menu == nullptr) {
    asked_menus.erase(asked);
    return true;
  }
  if (!menu->LockLooper()) return false;
  const char escape = B_ESCAPE;
  menu->KeyDown(&escape, 1);
  if (menu->Window() != nullptr) menu->UnlockLooper();
  return false;
}

constexpr bigtime_t kOpening = 20000;

void end_menus() {
  std::vector<int32> open;
  {
    std::lock_guard<std::mutex> guard(asked_menus_lock);
    for (auto& asked : asked_menus) open.push_back(asked.first);
  }
  for (int32 id : open)
    while (!close_menu(id)) snooze(kOpening);
  std::unique_lock<std::mutex> lock(asked_menus_lock);
  asked_ended.wait(lock, [] { return asked_running == 0; });
}

bool dismiss_menu(int32 id) {
  {
    std::lock_guard<std::mutex> guard(asked_menus_lock);
    if (asked_menus.count(id) == 0) return false;
  }
  std::thread([id] {
    while (!close_menu(id)) snooze(kOpening);
  }).detach();
  return true;
}

void report(BMessage* message) {
  int32 id = message->GetInt32("gui:id", -1);
  switch (message->GetInt32("gui:kind", -1)) {
    case kClick:
      push({kClick, id, {}, false});
      break;
    case kChange:
      push({kChange, id, message->GetString("gui:text", ""), false});
      break;
    case kToggle:
      push({kToggle, id, {}, message->GetBool("gui:checked", false)});
      break;
    case kSelect: {
      Event event{kSelect, id, {}, false};
      event.index = message->GetInt32("gui:index", 0);
      push(event);
      break;
    }
    case kCanvas: {
      Event event{kCanvas, id, {}, false};
      BPoint at = message->GetPoint("gui:at", BPoint(0, 0));
      event.canvas = kPressed;
      event.x = at.x;
      event.y = at.y;
      event.presses = message->GetInt32("gui:presses", 1);
      push(event);
      event.canvas = kLetGo;
      push(event);
      break;
    }
    default:
      break;
  }
}

template <typename L>
class Unbound : public L {
 public:
  using L::L;

  BSize BaseMaxSize() override {
    for (int32 i = 0; i < this->CountItems(); i++)
      if (this->BLayout::ItemAt(i)->IsVisible()) return L::BaseMaxSize();
    return BSize(B_SIZE_UNLIMITED, B_SIZE_UNLIMITED);
  }
};

class GroupView : public BGroupView {
 public:
  explicit GroupView(orientation axis, float spacing = B_USE_DEFAULT_SPACING)
      : BGroupView(axis, spacing) {
    SetLayout(new Unbound<BGroupLayout>(axis, spacing));
  }
};

class RoundedPanel : public GroupView {
 public:
  explicit RoundedPanel(float radius) : GroupView(B_VERTICAL, 0), radius_(roundf(radius)) {
    if (Rounded()) SetFlags(Flags() | B_WILL_DRAW | B_DRAW_ON_CHILDREN | B_FULL_UPDATE_ON_RESIZE);
  }

  bool Rounded() const { return radius_ > 0; }

  void Join(float radius) {
    joined_ = true;
    radius_ = roundf(radius);
    SetFlags(Flags() | B_WILL_DRAW | B_DRAW_ON_CHILDREN | B_FULL_UPDATE_ON_RESIZE);
  }

  void Capture(BRect window) {
    if (!Rounded()) return;
    BScreen screen(Window());
    BRect strip(window.left, window.top, window.left + radius_ - 1, screen.Frame().bottom);
    left_.Take(screen, strip);
    right_.Take(screen, strip.OffsetByCopy(window.Width() + 1 - radius_, 0));
  }

  void Outline(Color line, float width) {
    line_ = line;
    line_width_ = line ? std::max(1.0f, roundf(width)) : 0;
    Invalidate();
  }

  void Ground(Color ground) {
    ground_ = ground;
    Invalidate();
  }

  void DrawAfterChildren(BRect) override {
    BRect bounds = Bounds();
    PushState();
    SetDrawingMode(B_OP_COPY);
    rgb_color panel = ground_(this);
    rgb_color line = line_ ? line_(this) : panel;
    SetHighColor(line);
    for (float in = 0; in < line_width_; in++) StrokeRect(Shape().InsetByCopy(in, in));
    BRect corner(0, 0, radius_ - 1, radius_ - 1);
    float right = bounds.right + 1 - radius_, bottom = bounds.bottom + 1 - radius_;
    if (!joined_) {
      DrawCorner(left_, corner, line, panel);
      DrawCorner(right_, corner.OffsetToCopy(right, 0), line, panel);
    }
    DrawCorner(left_, corner.OffsetToCopy(0, bottom), line, panel);
    DrawCorner(right_, corner.OffsetToCopy(right, bottom), line, panel);
    PopState();
  }

 private:
  BRect Shape() const {
    BRect shape = Bounds();
    if (joined_) shape.top -= 2 * radius_;
    return shape;
  }

  struct Behind {
    BRect place;
    std::unique_ptr<BBitmap> pixels;

    void Take(BScreen& screen, BRect strip) {
      place = strip;
      pixels.reset(new BBitmap(strip.OffsetToCopy(B_ORIGIN), B_RGB32));
      if (pixels->InitCheck() != B_OK || screen.ReadBitmap(pixels.get(), false, &strip) != B_OK)
        pixels.reset();
    }
  };

  BRegion Inside(BRect corner) const {
    BRegion inside;
    float reach = radius_ - 1 - line_width_;
    bool left = corner.left == Bounds().left, top = corner.top == Bounds().top;
    for (float far = 1; far <= reach; far++) {
      float across = floorf(sqrtf(reach * reach - far * far));
      if (across < 1) continue;
      float y = top ? corner.bottom + 1 - far : corner.top - 1 + far;
      inside.Include(left ? BRect(corner.right + 1 - across, y, corner.right, y)
                          : BRect(corner.left, y, corner.left - 1 + across, y));
    }
    return inside;
  }

  void DrawCorner(const Behind& behind, BRect corner, rgb_color line, rgb_color panel) {
    if (behind.pixels == nullptr) return;
    BRegion clip(corner);
    BRegion inside = Inside(corner);
    clip.Exclude(&inside);
    ConstrainClippingRegion(&clip);
    DrawBitmap(behind.pixels.get(),
               ConvertToScreen(corner).OffsetBySelf(-behind.place.left, -behind.place.top), corner);
    BRect bounds = Shape();
    SetHighColor(line);
    FillRoundRect(bounds, radius_, radius_);
    SetHighColor(panel);
    FillRoundRect(bounds.InsetByCopy(line_width_, line_width_), radius_ - line_width_,
                  radius_ - line_width_);
    ConstrainClippingRegion(nullptr);
  }

  float radius_;
  bool joined_ = false;
  Color line_ = [](const BView* view) {
    return mix_color(view->ViewColor(), ui_color(B_PANEL_TEXT_COLOR), 97);
  };
  Color ground_ = [](const BView* view) { return view->ViewColor(); };
  float line_width_ = 1;
  Behind left_, right_;
};

class Dropdown : public MenuedWindow {
 public:
  Dropdown(int32 id, int32 under, float radius, bool keyboard)
      : MenuedWindow(BRect(0, 0, 100, 100), "",
                     radius > 0 ? B_NO_BORDER_WINDOW_LOOK : B_BORDERED_WINDOW_LOOK,
                     B_FLOATING_SUBSET_WINDOW_FEEL,
                     B_NOT_MOVABLE | B_NOT_RESIZABLE | B_NOT_ZOOMABLE | B_NOT_CLOSABLE |
                         B_NOT_MINIMIZABLE | B_WILL_ACCEPT_FIRST_CLICK | B_ASYNCHRONOUS_CONTROLS |
                         (keyboard ? 0 : B_AVOID_FOCUS)),
        id_(id),
        under_(under),
        joined_(radius > 0),
        keyboard_(keyboard) {
    if (keyboard)
      AddCommonFilter(new BMessageFilter(B_ANY_DELIVERY, B_ANY_SOURCE, B_KEY_DOWN,
                                         &Dropdown::FilterKey));
    SetLayout(new BGroupLayout(B_VERTICAL, 0));
    content_ = new RoundedPanel(0);
    if (joined_) {
      content_->Join(radius);
      content_->SetViewUIColor(B_PANEL_BACKGROUND_COLOR);
    }
    GetLayout()->AddView(content_);
  }

  BGroupLayout* Content() const { return content_->GroupLayout(); }
  int32 Under() const { return under_; }
  bool HasKeyboard() const { return keyboard_; }

  void AskToClose() {
    if (!asked_.exchange(true)) push({kClose, id_, {}, false});
  }

  void Outline(Color line, float width) { content_->Outline(line, width); }
  void Ground(Color ground) { content_->Ground(ground); }

  void Present(BWindow* over, BRect anchor) {
    if (over != over_) {
      if (over_ != nullptr) RemoveFromSubset(over_);
      AddToSubset(over);
      over_ = over;
    }
    if (!IsHidden()) {
      Follow(anchor);
      return;
    }
    anchor_ = anchor;
    Place(anchor);
    if (joined_) content_->Capture(Frame());
    asked_ = false;
    Show();
    if (keyboard_) Activate(true);
  }

  void Dismiss() {
    if (!IsHidden()) Hide();
  }

  void Follow(BRect anchor) {
    if (joined_ && anchor != anchor_ && !IsHidden()) push({kClose, id_, {}, false});
    anchor_ = anchor;
    Place(anchor);
  }

  void Place(BRect anchor) {
    BLayout* layout = GetLayout();
    float border = joined_ ? 0 : kBorder, gap = joined_ ? 0 : kGap;
    float width = joined_ ? anchor.Width() : layout->PreferredSize().Width();
    float height = layout->PreferredSize().Height();
    if (layout->HasHeightForWidth()) layout->GetHeightForWidth(width, nullptr, nullptr, &height);
    ResizeTo(width, height);
    BRect screen = BScreen(this).Frame();
    float left = std::min(anchor.left + border, screen.right - width - border);
    float top = anchor.bottom + 1 + gap + border;
    float above = anchor.top - 1 - gap - border - height;
    if (!joined_ && top + height > screen.bottom && above >= screen.top) top = above;
    MoveTo(std::max(screen.left + border, left), top);
  }

  void WindowActivated(bool active) override {
    BWindow::WindowActivated(active);
    if (active) asked_ = false;
    if (!keyboard_ || active || IsHidden()) return;
    BPoint where;
    uint32 buttons;
    content_->GetMouse(&where, &buttons, false);
    content_->ConvertToScreen(&where);
    if (buttons == 0 || !anchor_.Contains(where)) AskToClose();
  }

  bool QuitRequested() override { return false; }

  void MessageReceived(BMessage* message) override {
    if (redraws_icons(this, message)) return;
    BRect anchor;
    if (message->what == kEvent)
      report(message);
    else if (message->what == kFollow && message->FindRect("anchor", &anchor) == B_OK)
      Follow(anchor);
    else
      BWindow::MessageReceived(message);
  }

  static constexpr uint32 kFollow = 'gflw';

 private:
  static filter_result FilterKey(BMessage* message, BHandler**, BMessageFilter* filter) {
    Dropdown* dropdown = static_cast<Dropdown*>(filter->Looper());
    if (message->GetInt32("raw_char", 0) != B_ESCAPE) return B_DISPATCH_MESSAGE;
    if (!held_escape(message)) push({kClose, dropdown->id_, {}, false});
    return B_SKIP_MESSAGE;
  }

  static constexpr float kBorder = 1, kGap = 2;
  int32 id_, under_;
  bool joined_, keyboard_;
  std::atomic<bool> asked_{false};
  BRect anchor_;
  BWindow* over_ = nullptr;
  RoundedPanel* content_;
};

class Window : public MenuedWindow {
 public:
  Window(int32 id, bool main, float margin, bool resizable,
         window_look look = B_TITLED_WINDOW_LOOK)
      : MenuedWindow(BRect(0, 0, 320, 200), "", look, B_NORMAL_WINDOW_FEEL,
                     B_AUTO_UPDATE_SIZE_LIMITS | B_ASYNCHRONOUS_CONTROLS |
                         (resizable ? 0 : B_NOT_RESIZABLE) |
                         (resizable && (main || look == B_DOCUMENT_WINDOW_LOOK)
                              ? 0
                              : B_NOT_ZOOMABLE)),
        id_(id),
        main_(main) {
    AddCommonFilter(new BMessageFilter(B_ANY_DELIVERY, B_ANY_SOURCE, B_KEY_DOWN,
                                       &Window::FilterKey));
    AddCommonFilter(new BMessageFilter(B_ANY_DELIVERY, B_ANY_SOURCE, B_MOUSE_DOWN,
                                       &Window::FilterPress));
    BGroupLayout* layout = new BGroupLayout(B_VERTICAL, 0);
    SetLayout(layout);
    if (main) {
      bar_ = ProgramMenu(&program_);
      layout->AddView(bar_);
    }
    content_ = new Body([this] { Changed(); });
    content_->GroupLayout()->SetInsets(margin);
    layout->AddView(content_);
  }

  BGroupLayout* Content() const { return content_->GroupLayout(); }
  BMenuBar* Bar() const { return bar_; }
  int32 Id() const { return id_; }
  bool IsMain() const { return main_; }
  void OpenAt(BPoint place) { at_ = place; }
  std::optional<BPoint> At() const { return at_; }
  BRect Windowed() const { return full_ ? windowed_ : Frame(); }
  void TellActive(int32 id) { active_id_ = id; }

  void FitFrom(BSize least) {
    least_ = least;
    fits_ = true;
    SetFlags(Flags() & ~B_AUTO_UPDATE_SIZE_LIMITS);
    Refit();
  }

  void Refit() {
    refitting_ = false;
    if (!fits_ || full_) return;
    BLayout* layout = GetLayout();
    float width = std::max({layout->PreferredSize().Width(), layout->MinSize().Width(),
                            least_.Width()});
    float height = std::max(layout->PreferredSize().Height(), layout->MinSize().Height());
    if (layout->HasHeightForWidth()) layout->GetHeightForWidth(width, nullptr, nullptr, &height);
    height = std::max(height, least_.Height());
    SetSizeLimits(width, width, height, height);
    if (width != Bounds().Width() || height != Bounds().Height()) ResizeTo(width, height);
  }

  virtual void AddMenu(BMenu* menu) {
    if (bar_ != nullptr) bar_->AddItem(menu);
  }

  void AddToProgram(BMenuItem* item) {
    if (program_ == nullptr) return;
    constexpr int32 bare = 3;
    if (program_->CountItems() == bare) program_->AddItem(new BSeparatorItem(), bare - 1);
    program_->AddItem(item, program_->CountItems() - 2);
  }

  template <typename F>
  BMenuItem* TakeProgram(F item_of) {
    if (spare_ != nullptr) return spare_.release();
    if (program_ == nullptr || bar_ == nullptr || !bar_->RemoveItem(program_)) return nullptr;
    if (bar_->CountItems() == 0) {
      bar_->RemoveSelf();
      delete bar_;
      bar_ = nullptr;
    }
    return item_of(program_);
  }

  void KeepProgram(BMenuItem* item) { spare_.reset(item); }
  BMenuItem* Spare() const { return spare_.get(); }

  void AddSettings(int32 id) {
    AddToProgram(new BMenuItem("Settings" B_UTF8_ELLIPSIS, event_message(id, kClick), ','));
  }

  void SetFullScreen(bool full) {
    if (full == full_) return;
    full_ = full;
    if (full) {
      windowed_ = Frame();
      look_ = Look();
      flags_ = Flags();
      BRect screen = BScreen(this).Frame();
      SetLook(B_NO_BORDER_WINDOW_LOOK);
      SetFlags(Flags() & ~B_AUTO_UPDATE_SIZE_LIMITS);
      SetSizeLimits(0, screen.Width(), 0, screen.Height());
      MoveTo(screen.LeftTop());
      ResizeTo(screen.Width(), screen.Height());
      be_app->ObscureCursor();
    } else {
      SetLook(look_);
      SetFlags(fits_ ? flags_ & ~B_AUTO_UPDATE_SIZE_LIMITS : flags_);
      MoveTo(windowed_.LeftTop());
      ResizeTo(windowed_.Width(), windowed_.Height());
      Refit();
    }
  }

  void Declare(Declared_key key) { keys_.push_back(key); }

  void Drop(int32 id, int32 under, bool keyboard) {
    Undrop(id);
    drops_.push_back({id, under, keyboard});
  }

  void Undrop(int32 id) {
    drops_.erase(std::remove_if(drops_.begin(), drops_.end(),
                                [id](const Dropped& drop) { return drop.id == id; }),
                 drops_.end());
  }

  void LeadDrops() {
    for (const Dropped& drop : drops_) {
      BView* under = view_of(drop.under);
      BWindow* window = window_of(drop.id);
      if (under == nullptr || window == nullptr) continue;
      BMessage follow(Dropdown::kFollow);
      follow.AddRect("anchor", under->ConvertToScreen(under->Bounds()));
      window->PostMessage(&follow);
    }
  }

  void SetToolbar(BView* bar) {
    if (bar->Parent() != nullptr) bar->RemoveSelf();
    static_cast<BGroupLayout*>(GetLayout())->AddView(bar_ != nullptr ? 1 : 0, bar);
  }

 private:
  static BMenuBar* ProgramMenu(BMenu** program) {
    BMenuBar* bar = new BMenuBar("menu bar");
    BMenu* menu = new BMenu(app_name.c_str());
    *program = menu;
    BString about;
    about.SetToFormat("About %s" B_UTF8_ELLIPSIS, app_name.c_str());
    menu->AddItem(new BMenuItem(about.String(), new BMessage(B_ABOUT_REQUESTED)));
    menu->AddSeparatorItem();
    menu->AddItem(new BMenuItem("Quit", new BMessage(B_QUIT_REQUESTED), 'Q'));
    menu->SetTargetForItems(be_app);
    bar->AddItem(menu);
    return bar;
  }

 public:

  bool QuitRequested() override {
    push({kClose, id_, {}, false});
    return false;
  }

  void AcceptDrops(int32 id) { drop_id_ = id; }

  ~Window() override { delete keeping_; }

  std::string PlaceField() const {
    return main_ || id_ == main_window ? kFrameField : place_;
  }
  void NamePlace() {
    if (place_.empty() && !main_ && id_ != main_window) place_ = std::string(Title()) + " frame";
  }

  bool Keeps() const { return !full_ && !PlaceField().empty(); }

  void FrameMoved(BPoint) override {
    KeepPlaceSoon();
    if (!drops_.empty()) PostMessage(kLeadDrops);
  }

  void FrameResized(float, float) override {
    KeepPlaceSoon();
    if (!drops_.empty()) PostMessage(kLeadDrops);
  }

  void WindowActivated(bool active) override {
    BWindow::WindowActivated(active);
    if (active) {
      used_window = id_;
      if (main_) main_window = id_;
      if (active_id_ >= 0) push({kClick, active_id_, {}, false});
    } else {
      for (const Dropped& drop : drops_)
        if (!drop.keyboard) push({kClose, drop.id, {}, false});
    }
  }

  void MessageReceived(BMessage* message) override {
    if (redraws_icons(this, message)) return;
    if (message->what == kRefit) return Refit();
    if (message->what == kLeadDrops) return LeadDrops();
    if (message->what == kToFront) return Activate(true);
    if (is_carried(message)) return part_dropped(this, message->DropPoint());
    if (message->what == kDropHeard) {
      int32 rounds = message->GetInt32("rounds", 0);
      BMessage again(kDropHeard);
      again.AddInt32("rounds", rounds + 1);
      if (rounds < kRoundsPastPort && PostMessage(&again) == B_OK) return;
      std::lock_guard<std::mutex> guard(shared);
      return drop_heard(id_);
    }
    if (message->what == kAlertOpen) return open_alert(message->GetInt32("gui:id", 0));
    if (message->what == kPanelOpen)
      return static_cast<App*>(be_app)->OpenPanel(message->GetInt32("gui:id", 0));
    if (message->what == kKeepPlace) {
      if (Keeps() && !IsHidden() && !IsMinimized()) save_frame(Frame(), PlaceField().c_str());
      return;
    }
    if (message->what == B_SIMPLE_DATA && drop_id_ >= 0 && message->HasRef("refs")) {
      Event event{kChosen, drop_id_, {}, false};
      event.files = paths_of(message);
      push(std::move(event));
      return;
    }
    if (message->what == kEvent)
      report(message);
    else
      BWindow::MessageReceived(message);
  }

 private:
  static filter_result FilterKey(BMessage* message, BHandler**, BMessageFilter* filter) {
    Window* window = static_cast<Window*>(filter->Looper());
    int32 modifiers = message->GetInt32("modifiers", 0);
    if (modifiers & (B_CONTROL_KEY | B_OPTION_KEY)) return B_DISPATCH_MESSAGE;
    bool command = (modifiers & B_COMMAND_KEY) != 0;
    bool shift = (modifiers & B_SHIFT_KEY) != 0;
    int32 raw_char = tolower(message->GetInt32("raw_char", 0));
    if (raw_char == B_ESCAPE && !command && !shift && !window->drops_.empty()) {
      if (!held_escape(message))
        for (const Dropped& drop : window->drops_) push({kClose, drop.id, {}, false});
      return B_SKIP_MESSAGE;
    }
    for (const auto& [shortcut, id] : window->keys_) {
      if (shortcut.key == raw_char && shortcut.command == command && shortcut.shift == shift) {
        if (!held_escape(message)) push({kClick, id, {}, false});
        return B_SKIP_MESSAGE;
      }
    }
    return B_DISPATCH_MESSAGE;
  }

  static filter_result FilterPress(BMessage*, BHandler** target, BMessageFilter* filter) {
    Window* window = static_cast<Window*>(filter->Looper());
    for (const Dropped& drop : window->drops_) {
      BView* under = view_of(drop.under);
      BView* pressed = dynamic_cast<BView*>(*target);
      while (pressed != nullptr && pressed != under) pressed = pressed->Parent();
      if (pressed != nullptr) continue;
      Dropdown* dropdown = drop.keyboard ? dynamic_cast<Dropdown*>(window_of(drop.id)) : nullptr;
      if (dropdown != nullptr)
        dropdown->AskToClose();
      else
        push({kClose, drop.id, {}, false});
    }
    return B_DISPATCH_MESSAGE;
  }

 protected:
  int32 id_;

 private:
  const bool main_;
  std::optional<BPoint> at_;

  struct Dropped {
    int32 id, under;
    bool keyboard;
  };

  class Body : public GroupView {
   public:
    explicit Body(std::function<void()> changed)
        : GroupView(B_VERTICAL), changed_(std::move(changed)) {}

    void LayoutInvalidated(bool descendants) override {
      BGroupView::LayoutInvalidated(descendants);
      changed_();
    }

   private:
    std::function<void()> changed_;
  };

  void Changed() {
    if (!fits_ || refitting_) return;
    refitting_ = true;
    PostMessage(kRefit);
  }

  Body* content_;
  BMenuBar* bar_ = nullptr;
  BMenu* program_ = nullptr;
  std::unique_ptr<BMenuItem> spare_;
  bool fits_ = false;
  bool refitting_ = false;
  BSize least_;
  static constexpr uint32 kKeepPlace = 'gkpl', kRefit = 'grft', kLeadDrops = 'gldr';
  static constexpr bigtime_t kStill = 500000;

  void KeepPlaceSoon() {
    delete keeping_;
    BMessage keep(kKeepPlace);
    keeping_ = new BMessageRunner(BMessenger(this), &keep, kStill, 1);
  }

  bool full_ = false;
  BRect windowed_;
  window_look look_ = B_TITLED_WINDOW_LOOK;
  uint32 flags_ = 0;
  BMessageRunner* keeping_ = nullptr;
  std::string place_;
  int32 drop_id_ = -1;
  int32 active_id_ = -1;
  std::vector<Declared_key> keys_;
  std::vector<Dropped> drops_;
};

bool ask_window(int32 asked, BMessage& message) {
  std::lock_guard<std::mutex> guard(shared);
  for (int32 id : {asked, used_window.load(), main_window.load()}) {
    auto found = windows.find(id);
    if (found == windows.end()) continue;
    auto window = dynamic_cast<Window*>(found->second);
    if (window != nullptr && window->PostMessage(&message) == B_OK) return true;
  }
  return false;
}

void let_go_of_part(BPoint where) {
  std::lock_guard<std::mutex> guard(shared);
  part_carried.let_go_at = where;
  for (auto& [id, window] : windows)
    if (dynamic_cast<Window*>(window) != nullptr && window->PostMessage(kDropHeard) == B_OK)
      part_carried.unheard.insert(id);
  if (part_carried.unheard.empty()) land_part();
}

void main_window_to_front() {
  std::lock_guard<std::mutex> guard(shared);
  auto found = windows.find(main_window);
  if (found == windows.end()) return;
  if (auto window = dynamic_cast<Window*>(found->second)) window->PostMessage(kToFront);
}

class SkinWindow : public Window {
 public:
  SkinWindow(int32 id, int32 keys)
      : Window(id, false, 0, false, B_NO_BORDER_WINDOW_LOOK),
        keys_id_(keys),
        menu_(new BPopUpMenu("skin", false, false)) {
    BString about;
    about.SetToFormat("About %s" B_UTF8_ELLIPSIS, app_name.c_str());
    menu_->AddItem(new BMenuItem(about.String(), new BMessage(B_ABOUT_REQUESTED)));
    menu_->AddSeparatorItem();
    menu_->AddItem(new BMenuItem("Quit", new BMessage(B_QUIT_REQUESTED), 'Q'));
    menu_->SetTargetForItems(be_app);
    std::lock_guard<std::mutex> guard(all_lock);
    all.push_back(this);
  }

  ~SkinWindow() override {
    {
      std::lock_guard<std::mutex> guard(all_lock);
      all.erase(std::find(all.begin(), all.end(), this));
      if (front == this) front = nullptr;
    }
    delete menu_;
  }

  void Show() override {
    Window::Show();
    Keep();
  }

  void Minimize(bool minimize) override {
    Window::Minimize(minimize);
    Keep();
  }

  void FrameMoved(BPoint at) override {
    Keep();
    Window::FrameMoved(at);
  }
  void FrameResized(float width, float height) override {
    Keep();
    Window::FrameResized(width, height);
  }

  void WindowActivated(bool active) override {
    Window::WindowActivated(active);
    if (!active) return;
    std::lock_guard<std::mutex> guard(all_lock);
    front = this;
    for (SkinWindow* window : all)
      if (window != this && window->on_screen_) window->PostMessage(kFollow);
  }

  void MessageReceived(BMessage* message) override {
    if (message->what == kFollow) return Follow();
    if (message->what == kLead) {
      if (IsActive()) Activate(true);
      return;
    }
    if (message->what != kMoveTo) return Window::MessageReceived(message);
    BPoint to;
    {
      std::lock_guard<std::mutex> guard(all_lock);
      asked_ = false;
      to = target_;
    }
    MoveTo(to);
  }

  static void MinimizeAll() {
    std::lock_guard<std::mutex> guard(all_lock);
    for (SkinWindow* window : all) {
      BMessage minimize(B_MINIMIZE);
      minimize.AddBool("minimize", true);
      window->PostMessage(&minimize);
    }
  }

  void Stack(const Window* main) {
    std::lock_guard<std::mutex> guard(all_lock);
    std::vector<snap::Box> boxes;
    size_t first = 0;
    for (SkinWindow* window : all) {
      if (window == this) continue;
      if (window == main) first = boxes.size();
      boxes.push_back(box_of(window->Frame()));
    }
    float bottom = main->Frame().bottom;
    for (size_t i : snap::touching(boxes, first)) bottom = std::max(bottom, boxes[i].bottom);
    BRect screen = BScreen(this).Frame(), place = main->Frame();
    bool wider = Bounds().Width() > place.Width();
    if (!wider && bottom + 1 + Bounds().Height() <= screen.bottom)
      MoveTo(place.left, bottom + 1);
    else if (place.right + 1 + Bounds().Width() <= screen.right)
      MoveTo(place.right + 1, place.top);
    else
      MoveTo(place.left - 1 - Bounds().Width(), place.top);
  }

  void StartDrag() {
    std::lock_guard<std::mutex> guard(all_lock);
    std::vector<snap::Box> boxes{box_of(Frame())};
    std::vector<SkinWindow*> windows{this};
    for (SkinWindow* window : all) {
      if (window == this || !window->on_screen_) continue;
      boxes.push_back(window->frame_);
      windows.push_back(window);
    }
    std::vector<size_t> held{0};
    if (id_ == main_window) held = snap::touching(boxes, 0);
    dragged_.clear();
    still_.clear();
    for (size_t i = 0; i < boxes.size(); i++) {
      if (std::find(held.begin(), held.end(), i) != held.end())
        dragged_.push_back({windows[i], boxes[i]});
      else
        still_.push_back(boxes[i]);
    }
  }

  void Drag(BPoint by) {
    std::vector<snap::Box> moved;
    for (const auto& one : dragged_) moved.push_back(snap::moved(one.second, by.x, by.y));
    snap::Offset more = snap::nearest(moved, still_, box_of(BScreen(this).Frame()));
    std::lock_guard<std::mutex> guard(all_lock);
    for (const auto& one : dragged_) {
      SkinWindow* window = one.first;
      if (std::find(all.begin(), all.end(), window) == all.end()) continue;
      BPoint to(one.second.left + by.x + more.x, one.second.top + by.y + more.y);
      if (window == this) {
        MoveTo(to);
      } else {
        window->target_ = to;
        if (!window->asked_) window->asked_ = window->PostMessage(kMoveTo) == B_OK;
      }
    }
  }

  BPoint Stretch(BPoint size) {
    std::lock_guard<std::mutex> guard(all_lock);
    std::vector<snap::Box> others;
    for (SkinWindow* window : all)
      if (window != this && window->on_screen_) others.push_back(window->frame_);
    snap::Box wanted = box_of(Frame());
    wanted.right = wanted.left + size.x;
    wanted.bottom = wanted.top + size.y;
    snap::Offset more = snap::stretched(wanted, others, box_of(BScreen(this).Frame()));
    return BPoint(more.x, more.y);
  }

  void AddMenu(BMenu* menu) override {
    if (menu_->CountItems() == 3) menu_->AddItem(new BSeparatorItem(), 0);
    menu_->AddItem(menu, menu_->CountItems() - 4);
  }

  BMenu* Menu() const { return menu_; }

  void OpenMenu(BPoint where) {
    for (int32 i = 0; i < menu_->CountItems(); i++)
      if (BMenu* submenu = menu_->SubmenuAt(i)) submenu->SetTargetForItems(this);
    menu_->Go(where, true, true, true);
  }

  void Fit() {
    BSize size = GetLayout()->PreferredSize();
    if (size.Width() == Bounds().Width() && size.Height() == Bounds().Height()) return;
    float down = size.Height() - Bounds().Height();
    if (!IsHidden() && down != 0) {
      std::vector<SkinWindow*> windows{this};
      std::vector<snap::Box> boxes{box_of(Frame())};
      {
        std::lock_guard<std::mutex> guard(all_lock);
        for (SkinWindow* window : all)
          if (window != this && window->IsLocked() && !window->IsHidden()) {
            windows.push_back(window);
            boxes.push_back(box_of(window->Frame()));
          }
      }
      for (size_t i : snap::hanging(boxes, 0))
        if (i != 0) windows[i]->MoveBy(0, down);
    }
    SetSizeLimits(size.Width(), size.Width(), size.Height(), size.Height());
    ResizeTo(size.Width(), size.Height());
  }

  void DispatchMessage(BMessage* message, BHandler* handler) override {
    const char* bytes;
    const int32 others = B_COMMAND_KEY | B_CONTROL_KEY | B_OPTION_KEY | B_SHIFT_KEY;
    if (message->what == B_KEY_DOWN && (message->GetInt32("modifiers", 0) & others) == 0 &&
        message->FindString("bytes", &bytes) == B_OK && strlen(bytes) == 1) {
      Event event{kCanvas, keys_id_, {}, false};
      event.canvas = kKey;
      if (event.Press(tolower(bytes[0]))) push(std::move(event));
    }
    MenuedWindow::DispatchMessage(message, handler);
  }

 private:
  static constexpr uint32 kMoveTo = 'skmv', kFollow = 'skfl', kLead = 'skld';

  void Follow() {
    if (IsActive() || IsHidden() || IsMinimized()) return;
    uint32 flags = Flags();
    SetFlags(flags | B_AVOID_FOCUS | B_NO_WORKSPACE_ACTIVATION);
    Activate(true);
    SetFlags(flags);
    std::lock_guard<std::mutex> guard(all_lock);
    if (front != nullptr) front->PostMessage(kLead);
  }

  void Keep() {
    std::lock_guard<std::mutex> guard(all_lock);
    frame_ = box_of(Frame());
    on_screen_ = !IsHidden() && !IsMinimized();
  }

  static snap::Box box_of(BRect frame) {
    return {frame.left, frame.top, frame.right, frame.bottom};
  }

  static inline std::mutex all_lock;
  static inline std::vector<SkinWindow*> all;
  static inline SkinWindow* front = nullptr;

  int32 keys_id_;
  BPopUpMenu* menu_;
  snap::Box frame_{};
  bool on_screen_ = false, asked_ = false;
  BPoint target_;
  std::vector<std::pair<SkinWindow*, snap::Box>> dragged_;
  std::vector<snap::Box> still_;
};

static float screen_density();

class LiveView : public BView {
 public:
  explicit LiveView(int32 id)
      : BView("live", B_WILL_DRAW | B_FRAME_EVENTS | B_NAVIGABLE), id_(id) {
    SetViewColor(B_TRANSPARENT_COLOR);
    SetLowUIColor(B_DOCUMENT_BACKGROUND_COLOR);
    own_size(this, BSize(0, 0), BSize(B_SIZE_UNSET, B_SIZE_UNSET),
             BSize(B_SIZE_UNLIMITED, B_SIZE_UNLIMITED));
    AddFilter(new BMessageFilter(B_ANY_DELIVERY, B_ANY_SOURCE, B_KEY_DOWN, &LiveView::FilterKey));
  }

  ~LiveView() override {
    for (const Mapped& mapped : mapped_) delete_area(mapped.mine);
  }

  void Show(area_id memory, int32 stride, int32 width, int32 height) {
    if (Copy(memory, stride, width, height) && Window() != nullptr && !IsHidden()) {
      Paint(Bounds());
      Sync();
    }
    push(Happened(kLiveShown));
  }

  void Clear() {
    shown_.reset();
    Invalidate();
  }

  void SetCursor(int32 cursor) {
    static const BCursorID kCursors[] = {
        B_CURSOR_ID_SYSTEM_DEFAULT,
        B_CURSOR_ID_FOLLOW_LINK,
        B_CURSOR_ID_I_BEAM,
        B_CURSOR_ID_CROSS_HAIR,
        B_CURSOR_ID_PROGRESS,
        B_CURSOR_ID_PROGRESS,
        B_CURSOR_ID_HELP,
        B_CURSOR_ID_MOVE,
        B_CURSOR_ID_GRAB,
        B_CURSOR_ID_GRABBING,
        B_CURSOR_ID_NOT_ALLOWED,
        B_CURSOR_ID_COPY,
        B_CURSOR_ID_CREATE_LINK,
        B_CURSOR_ID_CONTEXT_MENU,
        B_CURSOR_ID_ZOOM_IN,
        B_CURSOR_ID_ZOOM_OUT,
        B_CURSOR_ID_RESIZE_EAST_WEST,
        B_CURSOR_ID_RESIZE_NORTH_SOUTH,
        B_CURSOR_ID_RESIZE_NORTH_EAST_SOUTH_WEST,
        B_CURSOR_ID_RESIZE_NORTH_WEST_SOUTH_EAST,
        B_CURSOR_ID_NO_CURSOR,
    };
    BCursor wanted(kCursors[cursor]);
    SetViewCursor(&wanted);
  }

  void AttachedToWindow() override {
    BView::AttachedToWindow();
    Measure();
  }

  void FrameResized(float, float) override { Measure(); }

  void Draw(BRect update) override { Paint(update); }

  void WindowActivated(bool) override { TellFocus(); }

  void MakeFocus(bool focus = true) override {
    BView::MakeFocus(focus);
    TellFocus();
  }

  void KeyDown(const char* bytes, int32 count) override {
    if (!Typed(kLiveKeyDown, bytes, count)) BView::KeyDown(bytes, count);
  }

  void KeyUp(const char* bytes, int32 count) override {
    if (!Typed(kLiveKeyUp, bytes, count)) BView::KeyUp(bytes, count);
  }

  void MouseDown(BPoint where) override {
    if (!IsFocus()) MakeFocus(true);
    SetMouseEventMask(B_POINTER_EVENTS, B_NO_POINTER_HISTORY);
    int32 buttons = Current("buttons", B_PRIMARY_MOUSE_BUTTON);
    Buttons(kLivePressed, buttons & ~buttons_, where);
    buttons_ = buttons;
  }

  void MouseUp(BPoint where) override {
    int32 buttons = Current("buttons", 0);
    Buttons(kLiveReleased, buttons_ & ~buttons, where);
    buttons_ = buttons;
  }

  void MouseMoved(BPoint where, uint32 transit, const BMessage*) override {
    if (buttons_ == 0 && transit == B_OUTSIDE_VIEW) return;
    push(buttons_ == 0 && transit == B_EXITED_VIEW ? Happened(kLiveLeft)
                                                   : Happened(kLiveMoved, where));
  }

  void MessageReceived(BMessage* message) override {
    if (message->what == B_COLORS_UPDATED) Invalidate();
    if (message->what != B_MOUSE_WHEEL_CHANGED) return BView::MessageReceived(message);
    BPoint where;
    uint32 buttons;
    GetMouse(&where, &buttons, false);
    Event event = Happened(kLiveScrolled, where);
    event.held = modifiers();
    event.em = message->GetFloat("be:wheel_delta_x", 0);
    event.by = message->GetFloat("be:wheel_delta_y", 0);
    push(std::move(event));
  }

 private:
  static filter_result FilterKey(BMessage* message, BHandler** target, BMessageFilter*) {
    LiveView* view = dynamic_cast<LiveView*>(*target);
    int32 held = message->GetInt32("modifiers", 0);
    const char* bytes;
    if (view == nullptr || (held & B_COMMAND_KEY) == 0 || (held & B_CONTROL_KEY) != 0 ||
        message->FindString("bytes", &bytes) != B_OK)
      return B_DISPATCH_MESSAGE;
    int32 key = toupper(message->GetInt32("raw_char", bytes[0]));
    bool edits = (held & B_SHIFT_KEY) == 0 &&
                 (key == 'X' || key == 'C' || key == 'V' || key == 'A');
    bool system = key == 'Q' || key == B_ESCAPE || key == B_TAB;
    if (system || (!edits && view->Window()->HasShortcut(key, held))) return B_DISPATCH_MESSAGE;
    view->KeyDown(bytes, strlen(bytes));
    return B_SKIP_MESSAGE;
  }

  struct Mapped {
    area_id theirs, mine;
    const uint8* bits;
    size_t size;
  };
  static constexpr size_t kMostMapped = 6;

  const Mapped* Map(area_id memory) {
    for (const Mapped& mapped : mapped_)
      if (mapped.theirs == memory) return &mapped;
    void* bits = nullptr;
    area_id mine = clone_area("live view", &bits, B_ANY_ADDRESS, B_READ_AREA, memory);
    if (mine < 0) return nullptr;
    area_info info;
    if (get_area_info(mine, &info) != B_OK) {
      delete_area(mine);
      return nullptr;
    }
    if (mapped_.size() == kMostMapped) {
      delete_area(mapped_.front().mine);
      mapped_.pop_front();
    }
    mapped_.push_back({memory, mine, static_cast<const uint8*>(bits), info.size});
    return &mapped_.back();
  }

  bool Copy(area_id memory, int32 stride, int32 width, int32 height) {
    if (width <= 0 || height <= 0 || stride / 4 < width) return false;
    const Mapped* from = Map(memory);
    if (from == nullptr || from->size / stride < (size_t)height) return false;
    BRect bounds(0, 0, width - 1, height - 1);
    if (shown_ == nullptr || shown_->Bounds() != bounds) {
      shown_.reset(new BBitmap(bounds, 0, B_RGB32));
      if (shown_->InitCheck() != B_OK) {
        shown_.reset();
        return false;
      }
    }
    uint8* to = static_cast<uint8*>(shown_->Bits());
    int32 row = shown_->BytesPerRow();
    if (row == stride) {
      memcpy(to, from->bits, (size_t)stride * height);
    } else {
      for (int32 y = 0; y < height; y++)
        memcpy(to + (size_t)y * row, from->bits + (size_t)y * stride, (size_t)width * 4);
    }
    return true;
  }

  void Paint(BRect update) {
    BRect covered(0, 0, -1, -1);
    if (shown_ != nullptr) {
      BRect pixels = shown_->Bounds();
      covered.right = (pixels.right + 1) / density_ - 1 / density_;
      covered.bottom = (pixels.bottom + 1) / density_ - 1 / density_;
      DrawBitmapAsync(shown_.get(), pixels, covered);
    }
    BRegion rest(update & Bounds());
    if (covered.IsValid()) rest.Exclude(covered);
    if (rest.CountRects() > 0) FillRegion(&rest, B_SOLID_LOW);
  }

  void Measure() {
    density_ = screen_density();
    BRect bounds = Bounds();
    int32 width = (int32)roundf((bounds.Width() + 1) * density_);
    int32 height = (int32)roundf((bounds.Height() + 1) * density_);
    if (width <= 0 || height <= 0 || (width == width_ && height == height_)) return;
    width_ = width;
    height_ = height;
    Event event = Happened(kLiveResized);
    event.x = width;
    event.y = height;
    event.em = density_;
    push(std::move(event));
  }

  void TellFocus() {
    bool focused = IsFocus() && Window() != nullptr && Window()->IsActive();
    if (focused == focused_) return;
    focused_ = focused;
    Event event = Happened(kLiveFocused);
    event.checked = focused;
    push(std::move(event));
  }

  int32 Current(const char* name, int32 otherwise) const {
    BMessage* message = Window()->CurrentMessage();
    return message == nullptr ? otherwise : message->GetInt32(name, otherwise);
  }

  Event Happened(Live_event what) const {
    Event event{kLive, id_, {}, false};
    event.live = what;
    return event;
  }

  Event Happened(Live_event what, BPoint where) const {
    Event event = Happened(what);
    event.x = floorf(where.x * density_);
    event.y = floorf(where.y * density_);
    event.held = Current("modifiers", modifiers());
    return event;
  }

  void Buttons(Live_event what, int32 changed, BPoint where) {
    for (int32 button = 0; button < 5; button++) {
      if ((changed & (1 << button)) == 0) continue;
      Event event = Happened(what, where);
      event.index = button;
      event.presses = Current("clicks", 1);
      push(std::move(event));
    }
  }

  bool Typed(Live_event what, const char* bytes, int32 count) {
    Event event = Happened(what, BPoint(0, 0));
    event.checked = Current("be:key_repeat", 0) > 0;
    char raw = (char)Current("raw_char", count == 1 ? bytes[0] : 0);
    if (count == 1 && bytes[0] == B_FUNCTION_KEY) {
      int32 key = Current("key", 0);
      if (key < B_F1_KEY || key > B_F12_KEY) return false;
      event.live_key = kLiveFunction;
      event.index = key - B_F1_KEY + 1;
    } else if (raw == B_TAB) {
      event.live_key = kLiveTab;
    } else if (raw == B_INSERT) {
      event.live_key = kLiveInsert;
    } else if (raw != 0 && (raw < ' ' || raw == B_DELETE) && (uint8)raw < 0x80) {
      if (!event.Press(raw)) return false;
      event.live_key = kLiveNamed;
    } else {
      event.live_key = kLiveText;
      bool plain = (event.held & (B_CONTROL_KEY | B_COMMAND_KEY)) == 0;
      event.text = plain || raw == 0 ? std::string(bytes, count) : std::string(1, raw);
    }
    push(std::move(event));
    return true;
  }

  int32 id_;
  int32 width_ = 0, height_ = 0, buttons_ = 0;
  float density_ = 1;
  bool focused_ = false;
  std::unique_ptr<BBitmap> shown_;
  std::deque<Mapped> mapped_;
};

class PixelCanvas : public BView {
 public:
  explicit PixelCanvas(int32 id)
      : BView("pixels", B_WILL_DRAW | B_FULL_UPDATE_ON_RESIZE), id_(id) {
    SetViewColor(B_TRANSPARENT_COLOR);
  }

  ~PixelCanvas() override { delete shown_; }

  void SetShape(int32 width, int32 height, int32 scale) {
    scale_ = std::max(scale, (int32)1);
    if (shown_ == nullptr || width != width_ || height != height_) {
      width_ = width;
      height_ = height;
      delete shown_;
      shown_ = new BBitmap(BRect(0, 0, width - 1, height - 1), B_RGB32);
      memset(shown_->Bits(), 0, shown_->BitsLength());
    }
    SetExplicitSize(BSize(width * scale_ - 1, height * scale_ - 1));
    Invalidate();
  }

  void SetPlace(int32 what, BRect place) {
    (what == 0 ? drag_ : what == 1 ? menu_ : what == 2 ? minimize_ : resize_) = place;
  }

  void AddPicture(int32 id, int32 width, int32 height, std::string&& pixels) {
    pictures_[id] = {width, height, std::move(pixels)};
  }

  void DropPicture(int32 id) { pictures_.erase(id); }

  void SetPixels(const std::vector<Op::Mark>& marks) {
    if (shown_ == nullptr) return;
    memset(shown_->Bits(), 0, shown_->BitsLength());
    written_.clear();
    for (const Op::Mark& mark : marks) {
      if (mark.kind == Op::Mark::kWrite)
        written_.push_back(mark);
      else
        Compose(mark);
    }
    Invalidate();
  }

  void Draw(BRect) override {
    if (shown_ == nullptr) return;
    DrawBitmap(shown_, shown_->Bounds(), Bounds());
    BFont font(be_plain_font);
    font.SetSize(9 * scale_);
    SetFont(&font);
    SetDrawingMode(B_OP_OVER);
    for (const Op::Mark& mark : written_) {
      BString text(mark.text.c_str());
      font.TruncateString(&text, B_TRUNCATE_END, mark.width * scale_);
      float left = mark.x * scale_;
      if (mark.right) left -= font.StringWidth(text.String());
      SetHighColor((mark.picture >> 16) & 0xff, (mark.picture >> 8) & 0xff, mark.picture & 0xff);
      DrawString(text.String(), BPoint(left, mark.y * scale_));
    }
    SetDrawingMode(B_OP_COPY);
    Sync();
  }

  void MouseDown(BPoint where) override {
    int32 buttons = Window()->CurrentMessage()->GetInt32("buttons", 0);
    if (buttons & B_SECONDARY_MOUSE_BUTTON || menu_.Contains(Pixel(where))) {
      if (auto window = dynamic_cast<SkinWindow*>(Window()))
        window->OpenMenu(ConvertToScreen(where));
      return;
    }
    if (!(buttons & B_PRIMARY_MOUSE_BUTTON)) return;
    if (minimize_.Contains(Pixel(where))) {
      SkinWindow::MinimizeAll();
      return;
    }
    SetMouseEventMask(B_POINTER_EVENTS, B_LOCK_WINDOW_FOCUS);
    if (drag_.Contains(Pixel(where))) {
      if (Window()->CurrentMessage()->GetInt32("clicks", 1) == 2) {
        Say(4, where);
        return;
      }
      held_ = kDragging;
      grip_ = ScreenWhere(where);
      if (auto window = dynamic_cast<SkinWindow*>(Window())) window->StartDrag();
    } else if (resize_.Contains(Pixel(where))) {
      held_ = kResizing;
      grip_ = ScreenWhere(where) - Bounds().RightBottom();
    } else {
      held_ = kPressed;
      int32 modifiers = Window()->CurrentMessage()->GetInt32("modifiers", 0);
      Say(modifiers & B_SHIFT_KEY ? 6 : modifiers & B_COMMAND_KEY ? 7 : 0, where);
    }
  }

  void MouseMoved(BPoint where, uint32, const BMessage*) override {
    if (held_ == kDragging) {
      if (auto window = dynamic_cast<SkinWindow*>(Window()))
        window->Drag(ScreenWhere(where) - grip_);
    } else if (held_ == kResizing) {
      BPoint size = ScreenWhere(where) - grip_;
      if (auto window = dynamic_cast<SkinWindow*>(Window())) size += window->Stretch(size);
      SayAt(5, BPoint(roundf((size.x + 1) / scale_), roundf((size.y + 1) / scale_)));
    } else if (held_ == kPressed && Pixel(where) != last_)
      Say(1, where);
  }

  void MouseUp(BPoint where) override {
    if (held_ == kPressed || held_ == kResizing) Say(2, where);
    held_ = kFree;
  }

  void MessageReceived(BMessage* message) override {
    if (message->what == B_MOUSE_WHEEL_CHANGED) {
      Say(3, BPoint(0, message->GetFloat("be:wheel_delta_y", 0) * scale_));
    } else if (message->what == B_SIMPLE_DATA && drop_id_ >= 0 && message->HasRef("refs")) {
      BPoint where;
      if (message->WasDropped()) where = ConvertFromScreen(message->DropPoint());
      Say(8, where);
      Event event{kChosen, drop_id_, {}, false};
      event.files = paths_of(message);
      push(std::move(event));
    } else {
      BView::MessageReceived(message);
    }
  }

  void AcceptDrops(int32 id) { drop_id_ = id; }

 private:
  enum Held { kFree, kPressed, kDragging, kResizing };
  struct Picture {
    int32 width, height;
    std::string pixels;
  };

  BPoint ScreenWhere(BPoint where) const {
    BPoint screen;
    BMessage* message = Window()->CurrentMessage();
    if (message != nullptr && message->FindPoint("screen_where", &screen) == B_OK) return screen;
    return ConvertToScreen(where);
  }

  BPoint Pixel(BPoint where) const {
    return BPoint(floorf(where.x / scale_), floorf(where.y / scale_));
  }

  void Say(int32 what, BPoint where) {
    SayAt(what, Pixel(where));
  }

  void SayAt(int32 what, BPoint pixel) {
    if (what == 5 && pixel == last_) return;
    last_ = pixel;
    Event event{kPointer, id_, {}, false};
    event.index = what;
    event.place = BRect(last_, last_);
    push(std::move(event));
  }

  void Compose(Op::Mark mark) {
    const Picture* picture = nullptr;
    if (mark.kind == Op::Mark::kPiece) {
      auto found = pictures_.find(mark.picture);
      if (found == pictures_.end()) return;
      picture = &found->second;
    }
    int32 left = std::max(0, -mark.x), top = std::max(0, -mark.y);
    int32 right = std::min(mark.width, width_ - mark.x);
    int32 bottom = std::min(mark.height, height_ - mark.y);
    if (picture != nullptr) {
      left = std::max(left, -mark.from_x);
      top = std::max(top, -mark.from_y);
      right = std::min(right, picture->width - mark.from_x);
      bottom = std::min(bottom, picture->height - mark.from_y);
    }
    if (left >= right) return;
    uint8* bits = static_cast<uint8*>(shown_->Bits());
    int32 row = shown_->BytesPerRow();
    for (int32 y = top; y < bottom; y++) {
      uint8* to = bits + (mark.y + y) * row + (mark.x + left) * 4;
      if (picture != nullptr) {
        size_t at = ((size_t)(mark.from_y + y) * picture->width + mark.from_x + left) * 4;
        memcpy(to, picture->pixels.data() + at, (right - left) * 4);
      } else {
        std::fill_n(reinterpret_cast<uint32*>(to), right - left, (uint32)mark.picture);
      }
    }
  }

  int32 id_;
  int32 width_ = 0, height_ = 0, scale_ = 1;
  BBitmap* shown_ = nullptr;
  std::map<int32, Picture> pictures_;
  std::vector<Op::Mark> written_;
  BRect drag_, menu_, minimize_, resize_;
  Held held_ = kFree;
  int32 drop_id_ = -1;
  BPoint grip_, last_;
};

const uint32 kOverBackdrop = B_TRANSPARENT_BACKGROUND | B_DRAW_ON_CHILDREN;

rgb_color behind(const BView* view) {
  rgb_color color = view->ViewColor();
  return color == B_TRANSPARENT_COLOR ? view->LowColor() : color;
}

void adopt_background(BView* view) {
  view->AdoptParentColors();
  BView* parent = view->Parent();
  if (parent == nullptr || !shows_backdrop(parent)) {
    view->SetFlags(view->Flags() & ~kOverBackdrop);
    return;
  }
  view->SetFlags(view->Flags() | kOverBackdrop);
  view->SetViewColor(B_TRANSPARENT_COLOR);
}

class Echoes {
 public:
  void Sent(const char* text) {
    sent_.push_back(text);
    if (sent_.size() > 64) sent_.pop_front();
  }

  bool Heard(const char* text) {
    auto found = std::find(sent_.begin(), sent_.end(), text);
    if (found == sent_.end()) {
      sent_.clear();
      return false;
    }
    sent_.erase(sent_.begin(), found + 1);
    return true;
  }

 private:
  std::deque<std::string> sent_;
};

void Fill_smooth(BView* view, BShape* shape) {
  BGradientLinear one_color(B_ORIGIN, BPoint(1, 0));
  one_color.AddColor(view->HighColor(), 0);
  one_color.AddColor(view->HighColor(), 255);
  view->FillShape(shape, one_color);
}

class FieldKeys : public BMessageFilter {
 public:
  explicit FieldKeys(int32 id) : BMessageFilter(B_KEY_DOWN), id_(id) {}

  filter_result Filter(BMessage* message, BHandler**) override {
    Event event{kCanvas, id_, {}, false};
    event.canvas = kKey;
    switch (message->GetInt8("byte", 0)) {
      case B_UP_ARROW:
        event.key = kKeyUp;
        break;
      case B_DOWN_ARROW:
        event.key = kKeyDown;
        break;
      case B_ENTER:
        event.key = kKeyEnter;
        break;
      default:
        return B_DISPATCH_MESSAGE;
    }
    push(std::move(event));
    return B_SKIP_MESSAGE;
  }

 private:
  int32 id_;
};

class TextField : public BTextControl {
 public:
  explicit TextField(const char* label) : BTextControl(label, "", nullptr) {}

  void SendKeys(int32 id) { TextView()->AddFilter(new FieldKeys(id)); }

  Echoes& Sent() { return echoes_; }

  void SetTextQuietly(const char* text) {
    quiet_ = true;
    SetText(text);
    quiet_ = false;
  }

  status_t Invoke(BMessage* message) override {
    if (message == nullptr || message->what != kEvent) return BTextControl::Invoke(message);
    if (quiet_) return B_OK;
    BMessage copy(*message);
    copy.AddString("gui:text", Text());
    echoes_.Sent(Text());
    return BTextControl::Invoke(&copy);
  }

  void DoLayout() override {
    TextView()->ScrollTo(0, 0);
    Arrange();
    TextView()->ScrollToSelection();
  }

 protected:
  virtual void Arrange() { BTextControl::DoLayout(); }

 private:
  bool quiet_ = false;
  Echoes echoes_;
};

class HintedField : public TextField {
 public:
  HintedField(const std::string& hint, std::shared_ptr<BShape> sign)
      : TextField(nullptr), hint_(hint), sign_(sign) {
    SetFlags(Flags() | B_DRAW_ON_CHILDREN);
  }

  status_t Invoke(BMessage* message) override {
    bool empty = TextView()->TextLength() == 0;
    if (empty != empty_) {
      empty_ = empty;
      TextView()->Invalidate();
    }
    return TextField::Invoke(message);
  }

  void Arrange() override {
    TextField::Arrange();
    BTextView* text = TextView();
    float strip = Strip();
    text->MoveBy(strip, 0);
    text->ResizeBy(-strip, 0);
    text->SetTextRect(text->Bounds());
  }

  void Draw(BRect update) override {
    BRect border = TextView()->Frame().InsetByCopy(-kBorder, -kBorder);
    border.left -= Strip();
    uint32 flags = IsEnabled() ? 0 : BControlLook::B_DISABLED;
    bool focused = TextView()->IsFocus() && Window()->IsActive();
    if (focused) flags |= BControlLook::B_FOCUSED;
    if (focused != focused_) {
      focused_ = focused;
      Invalidate(border);
    }
    BRect inside = border;
    be_control_look->DrawTextControlBorder(this, inside, update,
                                           ui_color(B_PANEL_BACKGROUND_COLOR), flags);
    inside.right = TextView()->Frame().left - 1;
    PushState();
    SetHighColor(TextView()->ViewColor());
    FillRect(inside);
    float em = be_plain_font->Size(), side = roundf(em * kSign);
    float before_text = Strip() + floorf(be_control_look->DefaultLabelSpacing() / 2);
    SetHighColor(Faint());
    float unit = side / kGrid;
    BRect ink = sign_->Bounds();
    SetOrigin(border.left + kBorder + (before_text - (ink.left + ink.right) * unit) / 2,
              Baseline().y - (em * kCapital + (ink.top + ink.bottom) * unit) / 2);
    SetScale(unit);
    MovePenTo(B_ORIGIN);
    Fill_smooth(this, sign_.get());
    PopState();
  }

  void DrawAfterChildren(BRect) override {
    if (TextView()->TextLength() > 0) return;
    BFont font;
    TextView()->GetFontAndColor(0, &font);
    PushState();
    SetFont(&font);
    SetHighColor(Faint());
    SetDrawingMode(B_OP_OVER);
    DrawString(hint_.c_str(), Baseline());
    PopState();
  }

 private:
  static constexpr float kBorder = 2;

  static constexpr float kSign = 1.2f, kGrid = 16;
  static constexpr float kCapital = 0.714f;

  static float Strip() { return ceilf(be_plain_font->Size() * (kSign + 0.35f)); }

  BPoint Baseline() {
    BTextView* text = TextView();
    BFont font;
    text->GetFontAndColor(0, &font);
    font_height height;
    font.GetHeight(&height);
    return text->ConvertToParent(text->PointAt(0)) + BPoint(0, ceilf(height.ascent));
  }

  static rgb_color Faint() {
    return mix_color(ui_color(B_DOCUMENT_BACKGROUND_COLOR), ui_color(B_DOCUMENT_TEXT_COLOR), 140);
  }

  std::string hint_;
  std::shared_ptr<BShape> sign_;
  bool empty_ = true;
  bool focused_ = false;
};

class Button : public BButton {
 public:
  Button(const char* label, BMessage* message) : BButton(label, message) {}

  void DetachedFromWindow() override {
    if (Window()->DefaultButton() == this) Window()->SetDefaultButton(nullptr);
    BButton::DetachedFromWindow();
  }
};

constexpr float kMuted = 0.4f, kHint = 0.55f;

rgb_color fainter(float part) {
  return mix_color(ui_color(B_DOCUMENT_TEXT_COLOR), ui_color(B_DOCUMENT_BACKGROUND_COLOR),
                   static_cast<uint8>(part * 255));
}

rgb_color color_of_packed(int32 color) {
  return make_color((color >> 16) & 0xff, (color >> 8) & 0xff, color & 0xff);
}

// The media buttons are MediaPlayer's SymbolButton and PlayPauseButton, from
// Haiku: Copyright 2010, Stephan Aßmus <superstippi@gmx.de>, distributed under
// the terms of the MIT License.
class MediaButton : public BButton {
 public:
  enum Symbol { kSkipBack, kPlayPause, kStop, kSkipForward };
  enum State { kPlaying, kPaused, kStopped };

  MediaButton(std::vector<std::shared_ptr<BShape>> signs, uint32 borders, rgb_color lit,
              BMessage* message)
      : BButton(nullptr, nullptr, message), signs_(std::move(signs)), borders_(borders), lit_(lit) {}

  void SetState(int32 state) {
    if (state == state_) return;
    state_ = state;
    Invalidate();
  }

  void Draw(BRect update) override {
    uint32 flags = be_control_look->Flags(this);
    rgb_color base = LowColor();
    BRect bounds(Bounds());
    be_control_look->DrawButtonFrame(this, bounds, update, base, base,
                                     flags & ~BControlLook::B_DISABLED, borders_);
    be_control_look->DrawButtonBackground(this, bounds, update, base, flags);
    float side = Side(), step = side + Gap(), width = step * signs_.size() - Gap();
    BRect whole(Bounds());
    BPoint at(floorf((whole.Width() + 1 - width) / 2), floorf((whole.Height() + 1 - side) / 2));
    if (Value() == B_CONTROL_ON) at += BPoint(1, 1);
    for (size_t i = 0; i < signs_.size(); i++) {
      DrawSign(signs_[i].get(), at, IsLit(i));
      at.x += step;
    }
  }

  BSize MinSize() override {
    float side = Side();
    return BLayoutUtils::ComposeSize(
        ExplicitMinSize(), BSize(ceilf(side * (signs_.size() + 1) + Gap() * (signs_.size() - 1)),
                                 ceilf(side * 1.9f)));
  }

  BSize MaxSize() override { return BLayoutUtils::ComposeSize(ExplicitMaxSize(), MinSize()); }

  BSize PreferredSize() override { return MinSize(); }

 private:
  static constexpr float kGrid = 16;

  static float Side() { return roundf(be_plain_font->Size()); }

  static float Gap() { return roundf(be_plain_font->Size() / 6); }

  bool IsLit(size_t sign) {
    if (signs_.size() < 2 || !IsEnabled() || state_ == kStopped) return false;
    bool pressed = Value() == B_CONTROL_ON;
    return (sign == 0) == ((state_ == kPlaying) != pressed);
  }

  rgb_color Ink() {
    rgb_color base = ui_color(B_PANEL_BACKGROUND_COLOR);
    if (IsEnabled())
      return tint_color(base, Value() == B_CONTROL_ON
                                  ? (B_DARKEN_4_TINT + B_DARKEN_MAX_TINT) / 2
                                  : B_DARKEN_4_TINT);
    return tint_color(base, Value() == B_CONTROL_ON ? B_DARKEN_2_TINT : B_DARKEN_1_TINT);
  }

  void DrawSign(BShape* sign, BPoint at, bool lit) {
    PushState();
    SetOrigin(at);
    SetScale(Side() / kGrid);
    MovePenTo(B_ORIGIN);
    SetHighColor(lit ? lit_ : Ink());
    Fill_smooth(this, sign);
    if (lit) {
      SetHighColor(tint_color(lit_, B_DARKEN_3_TINT));
      SetPenSize(kGrid / Side());
      MovePenTo(B_ORIGIN);
      StrokeShape(sign);
    }
    PopState();
  }

  std::vector<std::shared_ptr<BShape>> signs_;
  uint32 borders_;
  rgb_color lit_;
  int32 state_ = kStopped;
};

class CheckBox : public BCheckBox {
 public:
  CheckBox(const char* label, BMessage* message) : BCheckBox(label, message) {}

  status_t Invoke(BMessage* message) override {
    BMessage* sent = message != nullptr ? message : Message();
    if (sent == nullptr || sent->what != kEvent) return BCheckBox::Invoke(message);
    BMessage copy(*sent);
    copy.AddBool("gui:checked", Value() == B_CONTROL_ON);
    return BCheckBox::Invoke(&copy);
  }

  void AttachedToWindow() override {
    BCheckBox::AttachedToWindow();
    AdoptParentColors();
  }
};

class Slider : public BSlider {
 public:
  Slider(int32 id, bool triangle, int32 color, float thickness, rgb_color thumb)
      : BSlider("slider", nullptr, event_message(id, kSelect), 0, kSteps, B_HORIZONTAL,
                triangle ? B_TRIANGLE_THUMB : B_BLOCK_THUMB),
        thumb_(thumb) {
    float em = be_plain_font->Size();
    SetModificationMessage(event_message(id, kSelect));
    SetBarThickness(roundf(thickness * em));
    rgb_color fill = tint_color(ui_color(B_PANEL_BACKGROUND_COLOR), B_DARKEN_3_TINT);
    if (color >= 0) fill = color_of_packed(color);
    UseFillColor(true, &fill);
    own_size(this, BSize(ceilf(kWidth * em), B_SIZE_UNSET), kUnset,
             BSize(B_SIZE_UNLIMITED, B_SIZE_UNSET));
  }

  void AttachedToWindow() override {
    BSlider::AttachedToWindow();
    adopt_background(this);
  }

  void Move(float value) {
    if (!IsTracking()) SetValue(static_cast<int32>(roundf(std::clamp(value, 0.0f, 1.0f) * kSteps)));
  }

  void SetValue(int32 value) override {
    int32 before = Value();
    BSlider::SetValue(value);
    if (Style() != B_TRIANGLE_THUMB || Value() == before) return;
    BRect under = Bounds();
    under.top = BarFrame().bottom;
    Invalidate(under);
  }

  status_t Invoke(BMessage* message) override {
    BMessage* sent = message != nullptr ? message : Message();
    if (sent == nullptr || sent->what != kEvent) return BSlider::Invoke(message);
    BMessage copy(*sent);
    copy.AddInt32("gui:index", Value());
    return BSlider::Invoke(&copy);
  }

  BRect BarFrame() const override {
    BRect frame = BSlider::BarFrame();
    frame.left = 0;
    frame.right = Bounds().Width();
    return frame;
  }

  BRect ThumbFrame() const override {
    BRect frame = BSlider::ThumbFrame();
    frame.OffsetBy(std::max(0.0f, -frame.left), 0);
    frame.OffsetBy(std::min(0.0f, Bounds().Width() - frame.right), 0);
    if (Style() == B_BLOCK_THUMB) {
      frame.InsetBy(2, 2);
      frame.bottom += 1;
    }
    return frame;
  }

  void DrawThumb() override {
    if (!IsEnabled()) return;
    if (Style() == B_BLOCK_THUMB) return BSlider::DrawThumb();
    BRect frame = ThumbFrame();
    be_control_look->DrawSliderTriangle(this, frame, frame, thumb_, 0,
                                        B_HORIZONTAL);
  }

 private:
  static const int32 kSteps = 1000;
  static constexpr float kWidth = 5;
  rgb_color thumb_;
};

class Scrolled {
 public:
  virtual ~Scrolled() = default;
  virtual float HeightFor(float width) = 0;
};

bool at_window_right(BView* view) {
  BWindow* window = view->Window();
  if (window == nullptr) return false;
  return view->ConvertToScreen(view->Bounds()).right >= window->Frame().right - 1;
}

bool line_above(BView* view) {
  BWindow* window = view->Window();
  if (window == nullptr) return false;
  BPoint corner = window->ConvertFromScreen(view->ConvertToScreen(view->Bounds().LeftTop()));
  if (corner.y < 1) return true;
  BView* there = window->FindView(corner + BPoint(1, -1));
  return dynamic_cast<BSeparatorView*>(there) != nullptr || dynamic_cast<BMenuBar*>(there) != nullptr;
}

constexpr float kKnobSize = 18;
constexpr float kKnobBorder = 5;

float knob_room(BView* view) {
  BWindow* window = view->Window();
  if (window == nullptr || window->Look() != B_DOCUMENT_WINDOW_LOOK) return 0;
  BRect bounds = view->ConvertToScreen(view->Bounds());
  if (!at_window_right(view) || bounds.bottom < window->Frame().bottom - 1) return 0;
  float scale = std::max(be_bold_font->Size() / 12, 1.0f);
  return std::ceil(kKnobSize * scale - int32(kKnobBorder * scale));
}

float past_edge(BView* view) { return at_window_right(view) ? 1 : 0; }

class KnobScrollView : public BScrollView {
 public:
  using BScrollView::BScrollView;

  void DoLayout() override {
    BScrollView::DoLayout();
    BScrollBar* bar = ScrollBar(B_VERTICAL);
    if (bar == nullptr) return;
    float room = knob_room(this);
    if (ScrollBar(B_HORIZONTAL) == nullptr && room > 0) bar->ResizeBy(0, -room);
    if (Border() == B_NO_BORDER && line_above(this)) {
      bar->MoveBy(0, -1);
      bar->ResizeBy(0, 1);
    }
    float past = past_edge(this);
    bar->MoveBy(past, 0);
    if (BView* target = Target()) target->ResizeBy(past, 0);
  }
};

class ScrollPane : public BView {
 public:
  template <typename V>
  explicit ScrollPane(V* target)
      : BView("scroll pane", 0),
        target_(target),
        scrolled_(target),
        bar_(new BScrollBar(nullptr, target, 0, 0, B_VERTICAL)) {
    SetViewUIColor(B_PANEL_BACKGROUND_COLOR);
    AddChild(target_);
    AddChild(bar_);
    bar_->Hide();
  }

  BView* Target() const { return target_; }

  BSize MinSize() override {
    BSize size = WithBar(target_->MinSize());
    size.height = std::max(size.height, bar_->MinSize().height);
    return BLayoutUtils::ComposeSize(ExplicitMinSize(), size);
  }
  BSize MaxSize() override {
    return BLayoutUtils::ComposeSize(ExplicitMaxSize(), WithBar(target_->MaxSize()));
  }
  BSize PreferredSize() override {
    return BLayoutUtils::ComposeSize(ExplicitPreferredSize(), WithBar(target_->PreferredSize()));
  }

  void HideBar(bool hidden) {
    barless_ = hidden;
    InvalidateLayout();
  }

  void DoLayout() override {
    BRect room = Bounds();
    bool over = !barless_ && scrolled_->HeightFor(room.Width()) > room.Height();
    if (over && bar_->IsHidden(bar_)) bar_->Show();
    if (!over && !bar_->IsHidden(bar_)) bar_->Hide();
    float bar = bar_->PreferredSize().width;
    target_->MoveTo(0, 0);
    float past = past_edge(this);
    target_->ResizeTo(over ? room.Width() - bar - 1 + past : room.Width(), room.Height());
    float above = line_above(this) ? 1 : 0;
    bar_->MoveTo(room.Width() - bar + past, -above);
    bar_->ResizeTo(bar, room.Height() + above - knob_room(this));
  }

 private:
  BSize WithBar(BSize size) const {
    if (size.width < B_SIZE_UNLIMITED) size.width += bar_->PreferredSize().width + 1;
    return size;
  }

  BView* target_;
  Scrolled* scrolled_;
  BScrollBar* bar_;
  bool barless_ = false;
};

BView* scroll_target(BView* view) {
  if (auto pane = dynamic_cast<ScrollPane*>(view)) return pane->Target();
  auto scroll = dynamic_cast<BScrollView*>(view);
  return scroll == nullptr ? nullptr : scroll->Target();
}

class Grid;

class ScrollableGroup : public BView, public Scrolled {
 public:
  ScrollableGroup(bool document, float margin, bool follow)
      : BView(nullptr, B_FRAME_EVENTS),
        content_(new BGroupView(B_VERTICAL, 0.0)),
        follow_(follow) {
    color_which background = document ? B_DOCUMENT_BACKGROUND_COLOR : B_PANEL_BACKGROUND_COLOR;
    color_which text = document ? B_DOCUMENT_TEXT_COLOR : B_PANEL_TEXT_COLOR;
    for (BView* view : {static_cast<BView*>(this), static_cast<BView*>(content_)}) {
      view->SetViewUIColor(background);
      view->SetLowUIColor(background);
      view->SetHighUIColor(text);
    }
    content_->GroupLayout()->SetInsets(margin);
    content_->GroupLayout()->AddItem(BSpaceLayoutItem::CreateGlue());
    AddChild(content_);
  }

  BGroupLayout* Content() const { return content_->GroupLayout(); }

  void Follow(Grid* grid) { grids_.push_back(grid); }
  void Unfollow(Grid* grid) {
    grids_.erase(std::remove(grids_.begin(), grids_.end(), grid), grids_.end());
    hold_.Arrive();
  }

  float Goal() const { return hold_.Goal(); }
  bool Waits() const { return hold_.Waits(); }
  void Arrive() { hold_.Arrive(); }

  using BView::ScrollTo;
  void ScrollTo(BPoint where) override {
    left_ = where.x;
    hold_.To(where.y);
  }

  float Top() const { return Bounds().top; }
  float Bar(float otherwise) const {
    BScrollBar* bar = ScrollBar(B_VERTICAL);
    return bar != nullptr ? bar->Value() : otherwise;
  }
  float SetBar(float where) {
    if (BScrollBar* bar = ScrollBar(B_VERTICAL)) bar->SetValue(where);
    return Bar(where);
  }
  void Move(float top) { BView::ScrollTo(BPoint(left_, top)); }
  bool Ready() const;

  BSize MinSize() override;

  BSize MaxSize() override { return BSize(content_->MaxSize().width, B_SIZE_UNLIMITED); }

  BSize PreferredSize() override {
    BSize size = content_->PreferredSize();
    size.height = std::min(size.height, be_plain_font->Size() * kPreferredLines);
    return size;
  }

  void DoLayout() override { Fit(); }

  void FrameResized(float width, float height) override {
    BView::FrameResized(width, height);
    Fit();
  }

  void KeyDown(const char* bytes, int32 count) override {
    BScrollBar* bar = ScrollBar(B_VERTICAL);
    if (bar == nullptr || count != 1) return BView::KeyDown(bytes, count);
    float step, page, first, last;
    bar->GetSteps(&step, &page);
    bar->GetRange(&first, &last);
    page -= step;
    bool back = (modifiers() & B_SHIFT_KEY) != 0;
    switch (bytes[0]) {
      case B_UP_ARROW:
        return bar->SetValue(bar->Value() - step);
      case B_DOWN_ARROW:
        return bar->SetValue(bar->Value() + step);
      case B_PAGE_UP:
        return bar->SetValue(bar->Value() - page);
      case B_PAGE_DOWN:
        return bar->SetValue(bar->Value() + page);
      case B_SPACE:
        return bar->SetValue(bar->Value() + (back ? -page : page));
      case B_HOME:
        return bar->SetValue(first);
      case B_END:
        return bar->SetValue(last);
    }
    BView::KeyDown(bytes, count);
  }

  float HeightFor(float width) override {
    float height = content_->PreferredSize().height;
    if (content_->HasHeightForWidth()) {
      float least, most;
      content_->GetHeightForWidth(width, &least, &most, &height);
      height = std::max(height, least);
    }
    return height;
  }

  std::vector<std::pair<Grid*, int>> Tops() const;
  float Sum(const std::vector<std::pair<Grid*, int>>& tops) const;
  void Look();

  void Fit() {
    float width = Bounds().Width();
    float visible = Bounds().Height();
    std::vector<std::pair<Grid*, int>> tops = Tops();
    float above = Sum(tops);
    float height = HeightFor(width);
    float moved = Sum(tops) - above;
    content_->MoveTo(0, 0);
    content_->ResizeTo(width, std::max(height, visible));
    BScrollBar* bar = ScrollBar(B_VERTICAL);
    if (bar == nullptr) return;
    float first, last;
    bar->GetRange(&first, &last);
    bool at_end = bar->Value() >= last - 1;
    bar->SetRange(0, std::max(0.0f, height - visible));
    hold_.Shift(moved);
    if (moved != 0) bar->SetValue(bar->Value() + moved);
    if (follow_ && at_end) bar->SetValue(std::max(0.0f, height - visible));
    bar->SetProportion(height > 0 ? std::min(1.0f, visible / height) : 1);
    bar->SetSteps(be_plain_font->Size() * 2, visible);
  }

 private:
  static constexpr float kMinimumLines = 6;
  static constexpr float kPreferredLines = 30;
  std::vector<Grid*> grids_;
  scrolling::Hold<ScrollableGroup> hold_{*this};
  float left_ = 0;
  BGroupView* content_;
  bool follow_;
};

class FittedScroll : public BView {
 public:
  FittedScroll(bool document, float margin, bool follow)
      : BView("fitted scroll", 0),
        document_(document),
        group_(new ScrollableGroup(document, margin, follow)),
        bar_(new BScrollBar(nullptr, group_, 0, 0, B_VERTICAL)) {
    SetViewUIColor(document ? B_DOCUMENT_BACKGROUND_COLOR : B_PANEL_BACKGROUND_COLOR);
    AddChild(group_);
    AddChild(bar_);
    bar_->Hide();
  }

  BGroupLayout* Content() const { return group_->Content(); }

  BSize MinSize() override {
    return BSize(std::max(group_->MinSize().width, ExplicitMinSize().width), Height());
  }
  BSize MaxSize() override {
    BSize most = ExplicitMaxSize();
    return BSize(most.width == B_SIZE_UNSET ? B_SIZE_UNLIMITED : most.width,
                 most.height == B_SIZE_UNLIMITED ? B_SIZE_UNLIMITED : Height());
  }
  BSize PreferredSize() override { return MinSize(); }

  void DoLayout() override {
    float width = Bounds().Width(), height = Bounds().Height();
    bool scrolls = !document_ && group_->HeightFor(width) > height + 1;
    if (scrolls != scrolls_) {
      scrolls_ = scrolls;
      if (scrolls)
        bar_->Show();
      else
        bar_->Hide();
    }
    if (scrolls) {
      float bar = bar_->PreferredSize().width;
      bar_->MoveTo(width - bar, 0);
      bar_->ResizeTo(bar, height);
      width -= bar + 1;
    }
    group_->MoveTo(0, 0);
    group_->ResizeTo(width, height);
    group_->Fit();
  }

  void Rewind() { bar_->SetValue(0); }

 private:
  float Height() {
    float most = ExplicitMaxSize().height;
    if (most == B_SIZE_UNSET) most = BScreen(Window()).Frame().Height() * kMost;
    float width = ExplicitMinSize().width;
    float whole = width > 0 ? group_->HeightFor(width)
                            : group_->Content()->View()->PreferredSize().height;
    float height = std::min(whole, most);
    return ceilf(std::max(height, ExplicitMinSize().height));
  }

  static constexpr float kMost = 0.55f;
  bool document_;
  bool scrolls_ = false;
  ScrollableGroup* group_;
  BScrollBar* bar_;
};

bool is_fitted(BView* view) { return dynamic_cast<FittedScroll*>(view) != nullptr; }

template <typename T>
T* find_view(BView* view) {
  if (auto found = dynamic_cast<T*>(view)) return found;
  for (int32 i = 0; i < view->CountChildren(); i++)
    if (T* found = find_view<T>(view->ChildAt(i))) return found;
  return nullptr;
}

void pass_click(BView* view, BPoint where) {
  if (BView* parent = view->Parent()) parent->MouseDown(view->ConvertToParent(where));
}

class Placed {
 public:
  virtual ~Placed() = default;
  virtual BAlignment Placing() = 0;
};

BAlignment placing_of(BLayoutItem* item) {
  if (auto placed = dynamic_cast<Placed*>(item)) return placed->Placing();
  if (auto placed = dynamic_cast<Placed*>(item->View())) return placed->Placing();
  return item->Alignment();
}

BAlignment uncentred(BAlignment placing) {
  if (placing.horizontal == B_ALIGN_HORIZONTAL_CENTER) placing.horizontal = B_ALIGN_USE_FULL_WIDTH;
  return placing;
}

float held_width(BAlignment placing, float width, float most) {
  return placing.horizontal == B_ALIGN_USE_FULL_WIDTH ? width : std::min(width, most);
}

template <typename L>
class Held : public L, public Placed {
 public:
  using L::L;

  BAlignment Placing() override { return L::Alignment(); }

  BAlignment Alignment() override {
    return this->HasHeightForWidth() ? uncentred(Placing()) : Placing();
  }

  void GetHeightForWidth(float width, float* min, float* max, float* preferred) override {
    L::GetHeightForWidth(held_width(Placing(), width, this->MaxSize().width), min, max, preferred);
  }

  void SetFrame(BRect frame) override {
    float over = frame.Width() - this->MaxSize().width;
    if (Placing().horizontal == B_ALIGN_HORIZONTAL_CENTER && over > 0) {
      frame.left += floorf(over / 2);
      frame.right = frame.left + this->MaxSize().width;
    }
    L::SetFrame(frame);
  }
};

class Group : public BGroupView {
 public:
  Group(orientation axis, float spacing) : BGroupView(axis, spacing) {
    SetLayout(new Held<Unbound<BGroupLayout>>(axis, spacing));
  }

  void Fit() {
    bool empty = CountChildren() == 0;
    if (empty == collapsed_) return;
    collapsed_ = empty;
    if (empty)
      Hide();
    else
      Show();
  }

  void AttachedToWindow() override {
    BGroupView::AttachedToWindow();
    adopt_background(this);
  }

  void MouseDown(BPoint where) override { pass_click(this, where); }

 private:
  bool collapsed_ = false;
};

class Tinted : public Group {
 public:
  explicit Tinted(const std::vector<rgb_color>& shades)
      : Group(B_VERTICAL, 0), shades_(shades) {}

  void AttachedToWindow() override {
    BGroupView::AttachedToWindow();
    SetViewColor(shades_[0]);
    SetLowColor(shades_[0]);
    SetHighColor(shades_[1]);
  }

  rgb_color Shade(color_which which) const {
    switch (which) {
      case B_PANEL_BACKGROUND_COLOR:
      case B_CONTROL_BACKGROUND_COLOR:
        return shades_[0];
      case B_PANEL_TEXT_COLOR:
        return shades_[1];
      case B_DOCUMENT_BACKGROUND_COLOR:
        return shades_[2];
      case B_DOCUMENT_TEXT_COLOR:
        return shades_[3];
      default:
        return ui_color(which);
    }
  }

 private:
  std::vector<rgb_color> shades_;
};

class WrapLayout : public BGroupLayout {
 public:
  explicit WrapLayout(float spacing) : BGroupLayout(B_HORIZONTAL, spacing) {}

  BSize BaseMinSize() override {
    BSize least(0, 0);
    for (BLayoutItem* item : Shown()) {
      BSize size = item->MinSize();
      least.width = std::max(least.width, size.width);
      least.height = std::max(least.height, size.height);
    }
    return Padded(least);
  }

  BSize BaseMaxSize() override {
    BSize most(0, 0);
    std::vector<BLayoutItem*> shown = Shown();
    for (BLayoutItem* item : shown) {
      BSize size = item->MaxSize();
      most.width += size.width;
      most.height += size.height;
    }
    float gaps = Spacing() * std::max<int>(0, shown.size() - 1);
    most.width = most.width >= B_SIZE_UNLIMITED ? B_SIZE_UNLIMITED : most.width + gaps;
    most.height = most.height >= B_SIZE_UNLIMITED ? B_SIZE_UNLIMITED : most.height + gaps;
    BSize least = BaseMinSize(), padded = Padded(most);
    return BSize(std::max(padded.width, least.width), std::max(padded.height, least.height));
  }

  BSize BasePreferredSize() override {
    BSize preferred(0, 0);
    std::vector<BLayoutItem*> shown = Shown();
    for (BLayoutItem* item : shown) {
      BSize size = item->PreferredSize();
      preferred.width += size.width;
      preferred.height = std::max(preferred.height, size.height);
    }
    preferred.width += Spacing() * std::max<int>(0, shown.size() - 1);
    return Padded(preferred);
  }

  BAlignment BaseAlignment() override {
    return BAlignment(B_ALIGN_USE_FULL_WIDTH, B_ALIGN_VERTICAL_CENTER);
  }

  bool HasHeightForWidth() override { return true; }

  void GetHeightForWidth(float width, float* min, float* max, float* preferred) override {
    float left, top, right, bottom;
    GetInsets(&left, &top, &right, &bottom);
    float height = Arrange(BRect(0, 0, width - left - right, 0), false) + top + bottom;
    if (min != nullptr) *min = height;
    if (max != nullptr) *max = height;
    if (preferred != nullptr) *preferred = height;
  }

  void DoLayout() override {
    float left, top, right, bottom;
    GetInsets(&left, &top, &right, &bottom);
    BRect area = LayoutArea();
    Arrange(BRect(area.left + left, area.top + top, area.right - right, area.bottom - bottom),
            true);
  }

 private:
  std::vector<BLayoutItem*> Shown() {
    std::vector<BLayoutItem*> shown;
    for (int32 i = 0; i < CountItems(); i++)
      if (ItemAt(i)->IsVisible()) shown.push_back(ItemAt(i));
    return shown;
  }

  BSize Padded(BSize size) {
    float left, top, right, bottom;
    GetInsets(&left, &top, &right, &bottom);
    auto add = [](float a, float b) { return a >= B_SIZE_UNLIMITED ? a : a + b; };
    return BSize(add(size.width, left + right), add(size.height, top + bottom));
  }

  static float HeightAt(BLayoutItem* item, float width) {
    float least = item->MinSize().height, most = item->MaxSize().height;
    float preferred = item->PreferredSize().height;
    if (item->HasHeightForWidth()) item->GetHeightForWidth(width, &least, &most, &preferred);
    return std::max(least, std::min(preferred, most));
  }

  float Arrange(BRect inner, bool place) {
    std::vector<BLayoutItem*> shown = Shown();
    float width = inner.Width() + 1;
    float y = inner.top;
    size_t first = 0;
    while (first < shown.size()) {
      std::vector<float> widths{shown[first]->MinSize().width};
      float used = widths.back();
      size_t next = first + 1;
      for (; next < shown.size(); next++) {
        float wide = shown[next]->MinSize().width;
        if (used + Spacing() + wide > width + 0.5f) break;
        widths.push_back(wide);
        used += Spacing() + wide;
      }
      float left = width - used;
      std::vector<size_t> order;
      for (size_t i = 0; i < widths.size(); i++) order.push_back(i);
      auto short_of = [&](size_t i) {
        return std::max(0.f, shown[first + i]->PreferredSize().width - widths[i]);
      };
      std::stable_sort(order.begin(), order.end(),
                       [&](size_t a, size_t b) { return short_of(a) < short_of(b); });
      for (size_t i : order) {
        float grown = std::min(left, short_of(i));
        widths[i] += grown;
        left -= grown;
      }
      while (left > 0.5f) {
        std::vector<size_t> growing;
        for (size_t i = 0; i < widths.size(); i++)
          if (widths[i] < shown[first + i]->MaxSize().width) growing.push_back(i);
        if (growing.empty()) break;
        float share = left / growing.size();
        for (size_t i : growing) {
          float grown = std::min(share, shown[first + i]->MaxSize().width - widths[i]);
          widths[i] += grown;
          left -= grown;
        }
      }
      float tall = 0;
      for (size_t i = 0; i < widths.size(); i++)
        tall = std::max(tall, HeightAt(shown[first + i], widths[i]));
      if (place) {
        float x = inner.left;
        for (size_t i = 0; i < widths.size(); i++) {
          shown[first + i]->AlignInFrame(BRect(x, y, x + widths[i] - 1, y + tall - 1));
          x += widths[i] + Spacing();
        }
      }
      y += tall + Spacing();
      first = next;
    }
    return shown.empty() ? 0 : y - Spacing() - inner.top;
  }
};

class Wrap : public Group {
 public:
  explicit Wrap(float spacing) : Group(B_HORIZONTAL, spacing) {
    SetLayout(new Held<Unbound<WrapLayout>>(spacing));
  }
};

class Split : public BSplitView {
 public:
  Split(orientation axis, std::vector<float> weights)
      : BSplitView(axis, 0), weights_(std::move(weights)) {}

  void Weigh() {
    for (int32 i = 0; i < CountItems(); i++) {
      SetItemWeight(i, i < (int32)weights_.size() ? weights_[i] : 1, false);
      SetCollapsible(i, false);
    }
  }

  void AttachedToWindow() override {
    BSplitView::AttachedToWindow();
    adopt_background(this);
  }

 private:
  std::vector<float> weights_;
};

class Label : public BStringView {
 public:
  explicit Label(bool truncate = false) : BStringView(nullptr, ""), truncate_(truncate) {}

  void AttachedToWindow() override {
    BStringView::AttachedToWindow();
    adopt_background(this);
    if (muted_) {
      float tint;
      color_which which = HighUIColor(&tint);
      if (which != B_NO_COLOR)
        SetHighUIColor(which, B_LIGHTEN_1_TINT);
      else
        SetHighColor(tint_color(HighColor(), B_LIGHTEN_1_TINT));
    }
  }

  void Mute() { muted_ = true; }

  void MouseDown(BPoint where) override { pass_click(this, where); }

  BSize MinSize() override {
    BSize size = BStringView::MinSize();
    if (truncate_ && ExplicitMinSize().width == B_SIZE_UNSET) size.width = StringWidth("M") * 4;
    return size;
  }

  void Draw(BRect update) override {
    if (!truncate_) {
      BStringView::Draw(update);
      return;
    }
    BRect bounds = Bounds();
    BString text(Text());
    BFont font;
    GetFont(&font);
    font.TruncateString(&text, B_TRUNCATE_END, bounds.Width());
    font_height height;
    font.GetHeight(&height);
    float width = font.StringWidth(text.String());
    float x = 0;
    if (Alignment() == B_ALIGN_RIGHT)
      x = bounds.Width() - width;
    else if (Alignment() == B_ALIGN_CENTER)
      x = (bounds.Width() - width) / 2;
    float y = (bounds.Height() - ceilf(height.ascent + height.descent)) / 2 + ceilf(height.ascent);
    DrawString(text.String(), BPoint(x, y));
  }

 private:
  bool muted_ = false;
  bool truncate_;
};

static float screen_density() {
  if (be_app == nullptr) return 1;
  BScreen screen;
  display_mode mode;
  if (screen.GetMode(&mode) != B_OK) return 1;
  return std::max(1.0f, mode.virtual_width / (screen.Frame().Width() + 1));
}

static BBitmap* fit_icon(BBitmap* picture, float pixels) {
  BRect square(0, 0, pixels - 1, pixels - 1);
  BBitmap* icon;
  BRect source = picture->Bounds();
  float scale = std::min(pixels / (source.Width() + 1), pixels / (source.Height() + 1));
  float width = roundf((source.Width() + 1) * scale), height = roundf((source.Height() + 1) * scale);
  BRect fitted(0, 0, width - 1, height - 1);
  fitted.OffsetTo(floorf((pixels - width) / 2), floorf((pixels - height) / 2));
  icon = new BBitmap(square, B_BITMAP_ACCEPTS_VIEWS, B_RGBA32);
  BView* view = new BView(square, "icon", 0, 0);
  icon->AddChild(view);
  if (icon->Lock()) {
    view->SetHighColor(0, 0, 0, 0);
    view->FillRect(square);
    draw_picture(view, icon, picture, fitted);
    icon->RemoveChild(view);
    icon->Unlock();
  }
  delete view;
  delete picture;
  return icon;
}

static BBitmap* picture_icon(const char* file, float pixels) {
  BRect square(0, 0, pixels - 1, pixels - 1);
  BFile in(file, B_READ_ONLY);
  off_t size = 0;
  if (in.GetSize(&size) != B_OK || size <= 0) return nullptr;
  if (size <= 1024 * 1024) {
    std::vector<uint8> data(size);
    if (in.Read(data.data(), size) != size) return nullptr;
    BBitmap* icon = new BBitmap(square, B_RGBA32);
    if (BIconUtils::GetVectorIcon(data.data(), size, icon) == B_OK) return icon;
    delete icon;
  }
  BBitmap* picture = BTranslationUtils::GetBitmapFile(file);
  if (picture == nullptr) return nullptr;
  return fit_icon(picture, pixels);
}

static BBitmap* thumbnail_icon(const char* path, float pixels) {
  BNode node(path);
  time_t modified;
  int64 created;
  attr_info info;
  if (node.InitCheck() != B_OK || node.GetModificationTime(&modified) != B_OK ||
      node.ReadAttr("Media:Thumbnail:CreationTime", B_TIME_TYPE, 0, &created, sizeof(created)) !=
          sizeof(created) ||
      created <= modified || node.GetAttrInfo("Media:Thumbnail", &info) != B_OK)
    return nullptr;
  BMallocIO data;
  data.SetSize(info.size);
  if (node.ReadAttr("Media:Thumbnail", info.type, 0, const_cast<void*>(data.Buffer()),
                    info.size) != info.size)
    return nullptr;
  BBitmap* picture = BTranslationUtils::GetBitmap(&data);
  return picture == nullptr ? nullptr : fit_icon(picture, pixels);
}

enum Icon_kind : int32 { kIconFile, kIconType, kIconPicture, kIconNone };

static BBitmap* read_icon(int32 kind, const char* source, float pixels) {
  if (kind == kIconPicture) return picture_icon(source, pixels);
  BBitmap* bitmap = new BBitmap(BRect(0, 0, pixels - 1, pixels - 1), B_RGBA32);
  status_t status = B_ERROR;
  if (kind == kIconFile) {
    BNodeInfo info;
    BNode node(source);
    char type[B_MIME_TYPE_LENGTH];
    bool program = info.SetTo(&node) == B_OK && info.GetType(type) == B_OK &&
                   strcmp(type, B_APP_MIME_TYPE) == 0;
    if (!program) {
      if (BBitmap* thumbnail = thumbnail_icon(source, pixels)) {
        delete bitmap;
        return thumbnail;
      }
    }
    entry_ref ref;
    if (get_ref_for_path(source, &ref) == B_OK)
      status = BNodeInfo::GetTrackerIcon(&ref, bitmap, static_cast<icon_size>(pixels));
  }
  const char* type = kind == 0 ? "application/x-vnd.Be-elfexecutable" : source;
  if (status != B_OK) status = BMimeType(type).GetIcon(bitmap, static_cast<icon_size>(pixels));
  if (status != B_OK) {
    delete bitmap;
    return nullptr;
  }
  return bitmap;
}

static sharing::Shared<std::pair<std::string, float>, BBitmap> type_icons;

static std::shared_ptr<BBitmap> load_icon(int32 kind, const char* source, float points) {
  float pixels = roundf(points * screen_density());
  auto read = [&] { return std::shared_ptr<BBitmap>(read_icon(kind, source, pixels)); };
  if (kind != kIconType) return read();
  static std::once_flag watched;
  std::call_once(watched, [] {
    if (dynamic_cast<App*>(be_app) != nullptr) BMimeType::StartWatching(BMessenger(be_app));
  });
  return type_icons.Get({source, pixels}, [&] {
    std::shared_ptr<BBitmap> icon = read();
    if (icon != nullptr) return icon;
    icon = std::make_shared<BBitmap>(BRect(0, 0, pixels - 1, pixels - 1), B_RGBA32);
    memset(icon->Bits(), 0, icon->BitsLength());
    return icon;
  });
}

const uint32 kIconsChanged = 'gicn';

class Shows_icons {
 public:
  virtual ~Shows_icons() = default;
  virtual void IconsChanged() = 0;
};

void type_changed(const BMessage& message) {
  const char* type = message.GetString("be:type", nullptr);
  int32 what = message.GetInt32("be:which", 0);
  if (type == nullptr || (what != B_ICON_CHANGED && what != B_MIME_TYPE_DELETED)) return;
  bool changed = false;
  type_icons.Each([&](const std::pair<std::string, float>& key, BBitmap& shown) {
    if (strcasecmp(key.first.c_str(), type) != 0) return;
    std::unique_ptr<BBitmap> now(read_icon(kIconType, type, key.second));
    size_t length = shown.BitsLength();
    if (now == nullptr) {
      memset(shown.Bits(), 0, length);
    } else {
      if (static_cast<size_t>(now->BitsLength()) != length ||
          memcmp(now->Bits(), shown.Bits(), length) == 0)
        return;
      memcpy(shown.Bits(), now->Bits(), length);
    }
    changed = true;
  });
  if (!changed) return;
  for (int32 i = 0; BWindow* window = be_app->WindowAt(i); i++) window->PostMessage(kIconsChanged);
}

static void redraw_icons(BView* view) {
  for (; view != nullptr; view = view->NextSibling()) {
    if (Shows_icons* shows = dynamic_cast<Shows_icons*>(view)) shows->IconsChanged();
    redraw_icons(view->ChildAt(0));
  }
}

bool redraws_icons(BWindow* window, const BMessage* message) {
  if (message->what != kIconsChanged) return false;
  redraw_icons(window->ChildAt(0));
  return true;
}

class Icon : public BView, public Shows_icons {
 public:
  explicit Icon(float size)
      : BView(nullptr, B_WILL_DRAW), pixels_(roundf(size * be_plain_font->Size() / 12)) {
    BSize square(pixels_ - 1, pixels_ - 1);
    own_size(this, square, kUnset, square);
  }

  void AttachedToWindow() override {
    BView::AttachedToWindow();
    adopt_background(this);
  }

  void MouseDown(BPoint where) override { pass_click(this, where); }

  void IconsChanged() override { Invalidate(); }

  void Set(int32 kind, const char* source) {
    bitmap_ = load_icon(kind, source, pixels_);
    Invalidate();
  }

  void Draw(BRect) override {
    if (bitmap_ == nullptr) return;
    SetDrawingMode(B_OP_ALPHA);
    SetBlendingMode(B_PIXEL_ALPHA, B_ALPHA_OVERLAY);
    DrawBitmap(bitmap_.get(), bitmap_->Bounds(), Bounds(), B_FILTER_BITMAP_BILINEAR);
    SetDrawingMode(B_OP_COPY);
  }

 private:
  float pixels_;
  std::shared_ptr<BBitmap> bitmap_;
};

bool is_canvas(BView* view);
bool is_paragraph(BView* view);
void light_paragraph(BView* view, bool on);

class Item : public GroupView {
 public:
  Item(int32 id, bool card) : GroupView(B_VERTICAL, 0), id_(id), card_(card) {
    GroupLayout()->SetInsets(card ? B_USE_ITEM_INSETS : B_USE_HALF_ITEM_INSETS);
    if (card) SetFlags(Flags() | B_WILL_DRAW | B_FULL_UPDATE_ON_RESIZE);
  }

  void AttachedToWindow() override {
    BGroupView::AttachedToWindow();
    Rest(this);
  }

  void Draw(BRect update) override {
    BGroupView::Draw(update);
    if (!card_) return;
    float radius = be_control_look->DefaultItemSpacing() / 2;
    BRect bounds = Bounds();
    if (Parent() != nullptr) {
      SetHighColor(Parent()->ViewColor());
      FillRect(bounds);
    }
    SetHighColor(ViewColor());
    FillRoundRect(bounds, radius, radius);
    SetHighColor(tint_color(ui_color(B_PANEL_BACKGROUND_COLOR), B_DARKEN_2_TINT));
    StrokeRoundRect(bounds, radius, radius);
  }

  void MouseDown(BPoint) override {
    SetMouseEventMask(B_POINTER_EVENTS, B_LOCK_WINDOW_FOCUS);
    pressed_ = true;
    Highlight(true);
  }

  void MouseMoved(BPoint where, uint32, const BMessage*) override {
    if (pressed_) Highlight(Bounds().Contains(where));
  }

  void MouseUp(BPoint where) override {
    if (!pressed_) return;
    pressed_ = false;
    Highlight(false);
    if (Bounds().Contains(where)) push({kClick, id_, {}, false});
  }

 private:
  void Highlight(bool on) {
    if (on == lit_) return;
    lit_ = on;
    Paint(this, on);
  }

  void Rest(BView* view) {
    if (view == this && card_) {
      SetViewUIColor(B_DOCUMENT_BACKGROUND_COLOR);
      SetLowUIColor(B_DOCUMENT_BACKGROUND_COLOR);
      SetHighUIColor(B_DOCUMENT_TEXT_COLOR);
    } else {
      view->AdoptParentColors();
    }
  }

  void Paint(BView* view, bool on) {
    if (on) {
      view->SetViewUIColor(B_LIST_SELECTED_BACKGROUND_COLOR);
      view->SetLowUIColor(B_LIST_SELECTED_BACKGROUND_COLOR);
      view->SetHighUIColor(B_LIST_SELECTED_ITEM_TEXT_COLOR);
    } else {
      Rest(view);
    }
    if (is_paragraph(view)) light_paragraph(view, on);
    view->Invalidate();
    for (int32 i = 0; i < view->CountChildren(); i++) {
      BView* child = view->ChildAt(i);
      if (dynamic_cast<Group*>(child) != nullptr || dynamic_cast<Label*>(child) != nullptr ||
          dynamic_cast<Icon*>(child) != nullptr || is_canvas(child) || is_paragraph(child))
        Paint(child, on);
    }
  }

  int32 id_;
  bool card_;
  bool pressed_ = false;
  bool lit_ = false;
};

bool all_drawn(BView* view);

class FlowLayout : public BAbstractLayout {
 public:
  FlowLayout(float em, float spacing) : em_(em), spacing_(spacing) {}

  BSize BaseMinSize() override {
    float least = most_ > 0 ? columns::narrowest(most_, Column(), Spacing()) : Column();
    return BSize(least, Height(B_SIZE_UNLIMITED / 2));
  }
  BSize BasePreferredSize() override {
    float width = std::min(Column() * 3 + Spacing() * 2, Widest());
    return BSize(width, Height(width));
  }
  BSize BaseMaxSize() override { return BSize(Widest(), B_SIZE_UNLIMITED); }

  bool InPart() const { return total_ >= 0; }

  bool Measured() const { return rows_.Usual() > 0; }
  rows::Range FirstOnes() const { return {0, std::min(total_, fitted_.count)}; }

  bool Shows(const rows::Range& seen) const {
    return places_.Shows(seen, [this](int child) { return all_drawn(ItemAt(child)->View()); });
  }

  void SetPart(int total, const std::vector<std::optional<int>>& places, bool fresh) {
    if (fresh) rows_.Forget();
    total_ = total;
    places_.Set(places);
    InvalidateLayout();
  }

  int RowAt(float y) const { return rows_.At(y, Rows(fitted_.count), fitted_.spacing); }
  float TopOf(int row) const { return rows_.Top(row, fitted_.spacing); }

  rows::Range Between(float top, float bottom) const {
    rows::Range range = rows_.Between(top, bottom, Rows(fitted_.count), fitted_.spacing);
    return {std::min(total_, range.first * fitted_.count),
            std::min(total_, range.upto * fitted_.count)};
  }

  void SetMost(int most) {
    most_ = most;
    InvalidateLayout();
  }

  float FirstRow() {
    std::vector<BLayoutItem*> items = Visible();
    if (items.empty()) return InPart() && total_ > 0 ? rows_.Tall(0) : 0;
    columns::Columns columns = Fit(BaseMinSize().width);
    return Tallest(Row(items, 0, columns), columns);
  }

  bool HasHeightForWidth() override { return true; }
  void GetHeightForWidth(float width, float* min, float* max, float* preferred) override {
    float height = Height(width);
    if (min != nullptr) *min = height;
    if (max != nullptr) *max = height;
    if (preferred != nullptr) *preferred = height;
  }

  void DoLayout() override {
    BRect area = LayoutArea();
    columns::Columns columns = Fit(area.Width());
    if (InPart()) return LayOutPart(area, columns);
    float y = area.top;
    std::vector<BLayoutItem*> items = Visible();
    for (size_t start = 0; start < items.size(); start += columns.count) {
      std::vector<BLayoutItem*> row = Row(items, start, columns);
      float tallest = Tallest(row, columns);
      for (size_t i = 0; i < row.size(); i++) {
        float x = area.left + columns.Left(i);
        row[i]->AlignInFrame(BRect(x, y, x + columns.Width(i), y + tallest));
      }
      y += tallest + columns.spacing;
    }
  }

 private:
  float Column() const { return be_plain_font->Size() * em_; }
  float Spacing() const { return BControlLook::ComposeSpacing(spacing_); }
  columns::Columns Fit(float width) const {
    return columns::fit(std::min(width, Widest()), Column(), Spacing());
  }
  float Widest() const {
    return most_ > 0 ? columns::widest(most_, Column(), Spacing()) : B_SIZE_UNLIMITED;
  }

  std::vector<BLayoutItem*> Visible() {
    std::vector<BLayoutItem*> items;
    for (int32 i = 0; i < CountItems(); i++)
      if (ItemAt(i)->IsVisible()) items.push_back(ItemAt(i));
    return items;
  }

  static std::vector<BLayoutItem*> Row(const std::vector<BLayoutItem*>& items, size_t start,
                                       const columns::Columns& columns) {
    return {items.begin() + start, items.begin() + std::min(items.size(), start + columns.count)};
  }

  static float Tallest(const std::vector<BLayoutItem*>& row, const columns::Columns& columns) {
    float tallest = 0;
    for (size_t i = 0; i < row.size(); i++) {
      float height = row[i]->PreferredSize().height;
      if (row[i]->HasHeightForWidth())
        row[i]->GetHeightForWidth(columns.Width(i), nullptr, nullptr, &height);
      tallest = std::max(tallest, height);
    }
    return ceilf(tallest);
  }

  int Rows(int count) const { return (total_ + count - 1) / std::max(1, count); }

  void Learn(const columns::Columns& columns, rows::Rows* rows) {
    int count = columns.count;
    places_.Each([&](int index) {
      if (index % count != 0) return;
      std::vector<BLayoutItem*> row;
      int upto = std::min(total_, index + count);
      for (int i = index; i < upto; i++)
        if (std::optional<int> child = places_.Child(i)) row.push_back(ItemAt(*child));
      if (static_cast<int>(row.size()) == upto - index)
        rows->Learn(index / count, Tallest(row, columns));
    });
  }

  static bool Same(const columns::Columns& a, const columns::Columns& b) {
    return a.count == b.count && a.width == b.width && a.wider == b.wider;
  }

  void LayOutPart(BRect area, const columns::Columns& columns) {
    if (!Same(columns, fitted_)) {
      fitted_ = columns;
      rows_.Forget();
    }
    Learn(columns, &rows_);
    for (int child = 0; child < CountItems(); child++) {
      BLayoutItem* item = ItemAt(child);
      std::optional<int> index = places_.Of(child);
      if (!index) {
        BRect frame = item->Frame();
        item->SetFrame(frame.OffsetToCopy(frame.left, -frame.Height() - 1));
        continue;
      }
      int row = *index / columns.count, column = *index % columns.count;
      float x = area.left + columns.Left(column);
      float y = area.top + rows_.Top(row, columns.spacing);
      item->AlignInFrame(BRect(x, y, x + columns.Width(column), y + rows_.Tall(row)));
    }
    places_.LaidOut();
  }

  float HeightOfPart(const columns::Columns& columns) {
    if (Same(columns, fitted_)) {
      Learn(columns, &rows_);
      return rows_.Height(Rows(columns.count), columns.spacing);
    }
    rows::Rows rows = rows_;
    rows.Forget();
    Learn(columns, &rows);
    return rows.Height(Rows(columns.count), columns.spacing);
  }

  float Height(float width) {
    std::vector<BLayoutItem*> items = Visible();
    columns::Columns columns = Fit(width);
    if (InPart()) return HeightOfPart(columns);
    float height = 0;
    for (size_t start = 0; start < items.size(); start += columns.count)
      height += Tallest(Row(items, start, columns), columns) + (start > 0 ? columns.spacing : 0);
    return height;
  }

  float em_, spacing_;
  int most_ = 0;
  int total_ = -1;
  rows::Places places_;
  columns::Columns fitted_{1, 0, 0, 0};
  rows::Rows rows_;
};

class Grid : public BView {
 public:
  Grid(int32 id, float em, float spacing)
      : BView(nullptr, 0), id_(id), layout_(new Held<FlowLayout>(em, spacing)) {
    SetLayout(layout_);
  }

  void AttachedToWindow() override {
    BView::AttachedToWindow();
    adopt_background(this);
    for (BView* view = Parent(); view != nullptr && within_ == nullptr; view = view->Parent())
      within_ = dynamic_cast<ScrollableGroup*>(view);
    if (within_ != nullptr) within_->Follow(this);
  }

  void DetachedFromWindow() override {
    if (within_ != nullptr) within_->Unfollow(this);
    within_ = nullptr;
    BView::DetachedFromWindow();
  }

  void DoLayout() override {
    BView::DoLayout();
    Look();
    if (within_ != nullptr) within_->Arrive();
  }

  FlowLayout* Flow() const { return layout_; }

  bool Ready() const {
    if (!layout_->InPart() || IsHidden()) return true;
    float top = within_->Goal() - Down();
    rows::Range seen = layout_->Between(top, top + within_->Bounds().Height());
    return layout_->Shows(seen);
  }

  void SetPart(int32 total, const std::vector<std::optional<int>>& places, bool fresh) {
    layout_->SetPart(total, places, fresh);
    if (fresh) told_ = {{-1, -1}};
    if (within_ != nullptr && within_->Waits()) Window()->Layout(false);
  }

  float Down() const {
    float down = 0;
    for (const BView* view = this; view != nullptr && view != within_; view = view->Parent())
      down += view->Frame().top;
    return down;
  }

  void Look() {
    if (!layout_->InPart() || Window() == nullptr || IsHidden()) return;
    std::vector<rows::Range> wanted{{0, std::numeric_limits<int32>::max()}};
    if (within_ != nullptr) {
      BRect bounds = within_->Bounds();
      float tall = bounds.Height();
      if (tall <= 0) return;
      float top = within_->Goal() - Down();
      float now = bounds.top - Down();
      wanted = rows::Together(layout_->Between(top - tall, top + 2 * tall),
                              layout_->Between(now, now + tall));
      if (!layout_->Measured()) wanted = {layout_->FirstOnes()};
    }
    if (wanted == told_) return;
    told_ = wanted;
    Event event{kInView, id_, {}, false};
    event.parts = wanted;
    push(std::move(event));
  }

 private:
  int32 id_;
  FlowLayout* layout_;
  ScrollableGroup* within_ = nullptr;
  std::vector<rows::Range> told_{{-1, -1}};
};

bool ScrollableGroup::Ready() const {
  return std::all_of(grids_.begin(), grids_.end(), [](Grid* grid) { return grid->Ready(); });
}

std::vector<std::pair<Grid*, int>> ScrollableGroup::Tops() const {
  std::vector<std::pair<Grid*, int>> tops;
  for (Grid* grid : grids_) {
    float y = Goal() - grid->Down();
    if (grid->Flow()->InPart() && y > 0) tops.emplace_back(grid, grid->Flow()->RowAt(y));
  }
  return tops;
}

float ScrollableGroup::Sum(const std::vector<std::pair<Grid*, int>>& tops) const {
  float sum = 0;
  for (auto& [grid, row] : tops) sum += grid->Flow()->TopOf(row);
  return sum;
}

void ScrollableGroup::Look() {
  for (Grid* grid : grids_) grid->Look();
}

static float tallest_first_row(BView* view) {
  float tallest = 0;
  if (Grid* grid = dynamic_cast<Grid*>(view)) tallest = grid->Flow()->FirstRow();
  for (BView* child = view->ChildAt(0); child != nullptr; child = child->NextSibling())
    tallest = std::max(tallest, tallest_first_row(child));
  return tallest;
}

BSize ScrollableGroup::MinSize() {
  float top, bottom;
  content_->GroupLayout()->GetInsets(nullptr, &top, nullptr, &bottom);
  float row = tallest_first_row(content_);
  float least = be_plain_font->Size() * kMinimumLines;
  if (row > 0) least = std::max(least, ceilf(row + top + bottom));
  return BSize(content_->MinSize().width, least);
}

const uint8 kExpandIcon[] = {
    0x6e, 0x63, 0x69, 0x66, 0x07, 0x01, 0x00, 0x00, 0x00, 0x55, 0x02, 0x00, 0x02, 0x03, 0x3a, 0x00,
    0x00, 0x3c, 0xe0, 0x00, 0xbc, 0xe0, 0x00, 0x3a, 0x00, 0x00, 0x4a, 0x60, 0x00, 0x4a, 0x00, 0x00,
    0x00, 0xff, 0xff, 0xff, 0xff, 0x80, 0xfb, 0xfc, 0xfe, 0xff, 0xff, 0xd0, 0xd8, 0xe7, 0xff, 0x02,
    0x00, 0x02, 0x03, 0x39, 0x80, 0x00, 0x3c, 0xe0, 0x00, 0xbc, 0xe0, 0x00, 0x39, 0x80, 0x00, 0x47,
    0x40, 0x00, 0x4a, 0x00, 0x00, 0x00, 0xaa, 0xdc, 0xff, 0xff, 0x80, 0x4f, 0xa6, 0xee, 0xff, 0xff,
    0x1f, 0x6a, 0xc0, 0xff, 0x01, 0xff, 0xff, 0xff, 0x80, 0x01, 0x3a, 0x3e, 0x48, 0xff, 0x02, 0x00,
    0x02, 0x03, 0x39, 0x00, 0x00, 0x3b, 0x20, 0x00, 0xbb, 0x20, 0x00, 0x39, 0x00, 0x00, 0x4a, 0x60,
    0x00, 0x4a, 0x08, 0x00, 0x00, 0xd0, 0xfb, 0xa6, 0xff, 0x80, 0x5a, 0xd0, 0x48, 0xff, 0xff, 0x1d,
    0x8a, 0x2b, 0xff, 0x01, 0x12, 0x4d, 0x1a, 0xff, 0x06, 0x02, 0x08, 0x26, 0x35, 0x26, 0x35, 0x26,
    0xb9, 0x63, 0x2f, 0x2c, 0xb6, 0xff, 0x2c, 0x2f, 0x2c, 0x55, 0x2c, 0x55, 0x2c, 0xca, 0x19, 0x2c,
    0x5e, 0x35, 0x5e, 0xb9, 0x63, 0x5e, 0x35, 0x5e, 0x53, 0x5e, 0x53, 0x5e, 0xc9, 0x4d, 0x55, 0x5c,
    0xca, 0x19, 0x5c, 0x55, 0x5c, 0x2f, 0x5c, 0x2f, 0x5c, 0xb6, 0xff, 0x5c, 0x26, 0x53, 0x26, 0xc9,
    0x4d, 0x26, 0x53, 0x02, 0x08, 0x23, 0x30, 0x23, 0x30, 0x23, 0xb7, 0xd6, 0x2a, 0x29, 0xb5, 0x72,
    0x29, 0x2a, 0x29, 0x52, 0x29, 0x52, 0x29, 0xc8, 0x76, 0x29, 0x59, 0x30, 0x59, 0xb7, 0xd6, 0x59,
    0x30, 0x59, 0x50, 0x59, 0x50, 0x59, 0xc7, 0xaa, 0x52, 0x57, 0xc8, 0x76, 0x57, 0x52, 0x57, 0x2a,
    0x57, 0x2a, 0x57, 0xb5, 0x72, 0x57, 0x23, 0x50, 0x23, 0xc7, 0xaa, 0x23, 0x50, 0x02, 0x06, 0x23,
    0x30, 0x23, 0x30, 0x23, 0xb7, 0xd6, 0x2a, 0x29, 0xb5, 0x72, 0x29, 0x2a, 0x29, 0x37, 0x29, 0x37,
    0x29, 0x37, 0x29, 0x37, 0x57, 0x37, 0x57, 0x37, 0x57, 0x2a, 0x57, 0x2a, 0x57, 0xb5, 0x72, 0x57,
    0x23, 0x50, 0x23, 0xc7, 0xaa, 0x23, 0x50, 0x08, 0x02, 0x29, 0x2b, 0x36, 0x2b, 0x08, 0x02, 0x37,
    0x29, 0x37, 0x57, 0x0a, 0x07, 0x3d, 0x3b, 0x46, 0x3b, 0x46, 0x33, 0x53, 0x40, 0x46, 0x4d, 0x46,
    0x45, 0x3d, 0x45, 0x08, 0x0a, 0x00, 0x01, 0x00, 0x00, 0x0a, 0x01, 0x01, 0x01, 0x00, 0x0a, 0x02,
    0x01, 0x02, 0x00, 0x0a, 0x03, 0x01, 0x03, 0x10, 0x01, 0x17, 0x82, 0x02, 0x04, 0x0a, 0x04, 0x01,
    0x04, 0x10, 0x01, 0x17, 0x82, 0x02, 0x04, 0x0a, 0x04, 0x01, 0x01, 0x10, 0x01, 0x17, 0x82, 0x22,
    0x04, 0x0a, 0x05, 0x01, 0x05, 0x00, 0x0a, 0x06, 0x01, 0x05, 0x10, 0x01, 0x17, 0x82, 0x22, 0x04};

class SideItem : public BListItem {
 public:
  explicit SideItem(const Op::Line& line) : heading_(line.heading), text_(line.text) {
    iconless_ = line.icon_kind == kIconNone;
    if (!heading_ && !iconless_) icon_ = load_icon(line.icon_kind, line.icon.c_str(), IconPixels());
  }

  static float IconPixels() { return be_control_look->ComposeIconSize(16).Width() + 1; }

  bool IsHeading() const { return heading_; }

  const std::string& Text() const { return text_; }

  static float FoldedWidth() {
    return IconPixels() + be_control_look->DefaultLabelSpacing() * 4;
  }

  void Fold(bool folded) { folded_ = folded; }

  void MakeButton() {
    float pixels = roundf(IconPixels() * screen_density());
    icon_ = std::make_shared<BBitmap>(BRect(0, 0, pixels - 1, pixels - 1), B_RGBA32);
    button_ = BIconUtils::GetVectorIcon(kExpandIcon, sizeof(kExpandIcon), icon_.get()) == B_OK;
  }

  BRect Button(BRect frame) const {
    return button_ && folded_ ? frame : BRect();
  }

  static BFont HeadingFont() {
    BFont font(be_bold_font);
    font.SetSize(be_plain_font->Size() * 0.85f);
    return font;
  }

  float Width() const {
    BFont font = heading_ ? HeadingFont() : BFont(be_plain_font);
    float spacing = be_control_look->DefaultLabelSpacing();
    float icon = heading_ || iconless_ ? 0 : IconPixels() + spacing;
    return font.StringWidth(text_.c_str()) + icon + spacing * 4;
  }

  void Update(BView* owner, const BFont* font) override {
    BFont own = heading_ ? HeadingFont() : *font;
    BListItem::Update(owner, &own);
    if (!heading_) SetHeight(std::max(Height(), IconPixels() + 1));
    float padding = roundf(be_control_look->DefaultLabelSpacing() * 0.5f);
    SetHeight(Height() + padding * (heading_ ? 4 : 2));
  }

  void DrawItem(BView* owner, BRect frame, bool complete) override {
    rgb_color low = owner->LowColor();
    bool listed = owner->LowUIColor() == B_LIST_BACKGROUND_COLOR;
    rgb_color text = ui_color(listed ? B_LIST_ITEM_TEXT_COLOR : B_PANEL_TEXT_COLOR);
    if (IsSelected() && !heading_) {
      owner->SetLowColor(ui_color(B_LIST_SELECTED_BACKGROUND_COLOR));
      text = ui_color(B_LIST_SELECTED_ITEM_TEXT_COLOR);
    }
    if (IsSelected() || complete) {
      owner->SetHighColor(owner->LowColor());
      owner->FillRect(frame);
    }
    BFont saved;
    owner->GetFont(&saved);
    float spacing = be_control_look->DefaultLabelSpacing();
    float x = frame.left + spacing;
    if (folded_ && heading_) {
      if (button_) {
        DrawIcon(owner, frame, Centred(frame));
      } else {
        owner->SetHighColor(tint_color(ui_color(B_PANEL_BACKGROUND_COLOR), B_DARKEN_2_TINT));
        float middle = roundf((frame.top + frame.bottom) / 2);
        owner->StrokeLine(BPoint(x, middle), BPoint(frame.right - spacing, middle));
      }
      owner->SetLowColor(low);
      return;
    }
    if (heading_) {
      BFont font = HeadingFont();
      owner->SetFont(&font);
      text = tint_color(ui_color(B_PANEL_TEXT_COLOR), B_LIGHTEN_1_TINT);
    } else {
      x += spacing;
      float pixels = IconPixels();
      if (icon_ != nullptr) DrawIcon(owner, frame, folded_ ? Centred(frame) : x);
      if (folded_ && !iconless_) {
        owner->SetLowColor(low);
        return;
      }
      if (!iconless_) x += pixels + spacing;
    }
    font_height height;
    owner->GetFontHeight(&height);
    float padding = roundf(spacing * 0.5f);
    float baseline =
        heading_ ? frame.bottom - padding - height.descent
                 : frame.top + roundf((frame.Height() + height.ascent - height.descent) / 2);
    owner->SetHighColor(text);
    BString shown(text_.c_str());
    BFont font;
    owner->GetFont(&font);
    font.TruncateString(&shown, B_TRUNCATE_END, frame.right - spacing - x);
    owner->DrawString(shown.String(), BPoint(x, baseline));
    owner->SetFont(&saved);
    owner->SetLowColor(low);
  }

 private:
  void DrawIcon(BView* owner, BRect frame, float left) {
    float side = IconPixels();
    BRect icon(0, 0, side - 1, side - 1);
    icon.OffsetTo(left, frame.top + roundf((frame.Height() - icon.Height()) / 2));
    owner->SetDrawingMode(B_OP_ALPHA);
    owner->SetBlendingMode(B_PIXEL_ALPHA, B_ALPHA_OVERLAY);
    owner->DrawBitmap(icon_.get(), icon_->Bounds(), icon, B_FILTER_BITMAP_BILINEAR);
    owner->SetDrawingMode(B_OP_COPY);
  }

  static float Centred(BRect frame) {
    return frame.left + roundf((frame.Width() - IconPixels() + 1) / 2);
  }

  bool heading_, iconless_ = false, folded_ = false, button_ = false;
  std::string text_;
  std::shared_ptr<BBitmap> icon_;
};

class SideList : public BListView, public Scrolled, public Shows_icons {
 public:
  SideList(int32 id, bool field, int32 menu)
      : BListView("side list", B_SINGLE_SELECTION_LIST,
                  B_WILL_DRAW | B_NAVIGABLE | B_FRAME_EVENTS | B_FULL_UPDATE_ON_RESIZE),
        id_(id),
        menu_(menu),
        field_(field) {
    color_which background = field ? B_LIST_BACKGROUND_COLOR : B_PANEL_BACKGROUND_COLOR;
    SetViewUIColor(background);
    SetLowUIColor(background);
  }

  ~SideList() override { Clear(); }

  void IconsChanged() override { Invalidate(); }

  void SetItems(const std::vector<Op::Line>& items) {
    quiet_ = true;
    int32 selected = CurrentSelection();
    BPoint scrolled = Bounds().LeftTop();
    NameNone();
    Clear();
    float width = 0;
    for (const auto& item : items) {
      SideItem* line = new SideItem(item);
      line->Fold(folded_);
      if (on_button_ && CountItems() == 0 && item.heading) line->MakeButton();
      width = std::max(width, line->Width());
      AddItem(line);
    }
    if (selected >= 0 && selected < CountItems()) Select(selected);
    previous_ = CurrentSelection();
    quiet_ = false;
    ScrollTo(scrolled);
    natural_ = width;
    if (!field_)
      own_size(this, BSize(width, B_SIZE_UNSET), kUnset, BSize(width, B_SIZE_UNLIMITED));
    InvalidateLayout();
  }

  float Natural() const { return natural_; }

  void OnButton(std::function<void()> pressed) { on_button_ = std::move(pressed); }

  void Fold(bool folded) {
    if (folded == folded_) return;
    folded_ = folded;
    NameNone();
    for (int32 i = 0; i < CountItems(); i++) static_cast<SideItem*>(ItemAt(i))->Fold(folded);
    Invalidate();
  }

  float HeightFor(float) override {
    return CountItems() == 0 ? 0 : ItemFrame(CountItems() - 1).bottom;
  }

  void SelectQuietly(int32 index) {
    if (index == CurrentSelection()) return;
    quiet_ = true;
    if (index < 0 || index >= CountItems())
      DeselectAll();
    else
      Select(index);
    previous_ = CurrentSelection();
    quiet_ = false;
    ScrollToSelection();
  }

  void MouseMoved(BPoint where, uint32 transit, const BMessage* message) override {
    int32 over = transit != B_EXITED_VIEW && folded_ ? IndexOf(where) : -1;
    if (over != named_) {
      named_ = over;
      if (over < 0)
        SetToolTip(static_cast<const char*>(nullptr));
      else if (OverButton(where))
        SetToolTip("Expand sidebar");
      else
        SetToolTip(static_cast<SideItem*>(ItemAt(over))->Text().c_str());
    }
    BListView::MouseMoved(where, transit, message);
  }

  void MouseDown(BPoint where) override {
    int32 pressed = IndexOf(where);
    int32 buttons = 0;
    if (BMessage* message = Window()->CurrentMessage())
      message->FindInt32("buttons", &buttons);
    if ((buttons & B_SECONDARY_MOUSE_BUTTON) != 0 && menu_ >= 0) {
      if (pressed < 0 || static_cast<SideItem*>(ItemAt(pressed))->IsHeading()) return;
      Event event{kSelect, menu_, {}, false};
      event.index = pressed;
      push(event);
      return;
    }
    if (OverButton(where)) {
      on_button_();
      return;
    }
    bool again = pressed >= 0 && pressed == CurrentSelection();
    BListView::MouseDown(where);
    if (!again || CurrentSelection() != pressed) return;
    Event event{kSelect, id_, {}, false};
    event.index = pressed;
    push(event);
  }

  void SelectionChanged() override {
    BListView::SelectionChanged();
    if (quiet_) return;
    int32 index = CurrentSelection();
    if (index < 0) return;
    if (static_cast<SideItem*>(ItemAt(index))->IsHeading()) {
      int32 step = index > previous_ ? 1 : -1;
      int32 next = index;
      while (next >= 0 && next < CountItems() &&
             static_cast<SideItem*>(ItemAt(next))->IsHeading())
        next += step;
      quiet_ = true;
      if (next >= 0 && next < CountItems())
        Select(next);
      else if (previous_ >= 0)
        Select(previous_);
      else
        DeselectAll();
      quiet_ = false;
      index = CurrentSelection();
      if (index < 0 || index == previous_) return;
    }
    previous_ = index;
    Event event{kSelect, id_, {}, false};
    event.index = index;
    push(event);
  }

 private:
  bool OverButton(BPoint where) {
    if (CountItems() == 0) return false;
    BRect button = static_cast<SideItem*>(ItemAt(0))->Button(ItemFrame(0));
    return button.IsValid() && button.Contains(where);
  }

  void NameNone() {
    named_ = -1;
    SetToolTip(static_cast<const char*>(nullptr));
  }

  void Clear() {
    for (int32 i = CountItems() - 1; i >= 0; i--) delete static_cast<SideItem*>(RemoveItem(i));
  }

  int32 id_, menu_;
  int32 previous_ = -1;
  bool field_, quiet_ = false, folded_ = false;
  float natural_ = 0;
  int32 named_ = -1;
  std::function<void()> on_button_;
};

class SidePane : public BView {
 public:
  explicit SidePane(SideList* list)
      : BView("side pane", B_WILL_DRAW | B_FULL_UPDATE_ON_RESIZE),
        list_(list),
        pane_(new ScrollPane(list)),
        foot_(new BGroupView(B_VERTICAL, 0)) {
    SetViewUIColor(B_PANEL_BACKGROUND_COLOR);
    BGroupLayout* layout = new BGroupLayout(B_VERTICAL, 0);
    layout->SetInsets(0, 0, kDivider, 0);
    SetLayout(layout);
    AddChild(pane_);
    AddChild(foot_);
    foot_->Hide();
    SavedSidebar saved = saved_sidebar();
    wide_ = saved.ems * be_plain_font->Size();
    list_->OnButton([this] { Toggle(); });
    Fold(saved.folded);
  }

  SideList* List() const { return list_; }

  BLayout* Foot() const { return foot_->GroupLayout(); }

  // Its first view is for the whole sidebar, and its second for the folded one.
  void ShowFoot() {
    BGroupLayout* layout = foot_->GroupLayout();
    bool shown = false;
    for (int32 i = 0; i < layout->CountItems(); i++) {
      bool now = folded_ == (i == 1);
      layout->ItemAt(i)->SetVisible(now);
      shown = shown || now;
    }
    if (folded_) {
      float side = be_control_look->DefaultLabelSpacing();
      layout->SetInsets(side, side, side, B_USE_WINDOW_SPACING);
    } else {
      layout->SetInsets(B_USE_WINDOW_SPACING);
    }
    if (shown == !foot_->IsHidden(this)) return;
    if (shown)
      foot_->Show();
    else
      foot_->Hide();
  }

  void Fit() {
    float width = roundf(Shown()) - 1;
    own_size(pane_, BSize(width, B_SIZE_UNSET), BSize(width, B_SIZE_UNSET),
             BSize(width, B_SIZE_UNLIMITED));
    own_size(foot_, BSize(width, B_SIZE_UNSET), BSize(width, B_SIZE_UNSET),
             BSize(width, B_SIZE_UNSET));
    InvalidateLayout();
  }

  void Draw(BRect update) override {
    BRect divider = Divider();
    be_control_look->DrawSplitter(this, divider, update, ui_color(B_PANEL_BACKGROUND_COLOR),
                                  B_HORIZONTAL, dragged_ ? BControlLook::B_ACTIVATED : 0, 0);
  }

  void MouseDown(BPoint where) override {
    int32 buttons = 0, clicks = 1;
    if (BMessage* message = Window()->CurrentMessage()) {
      message->FindInt32("buttons", &buttons);
      message->FindInt32("clicks", &clicks);
    }
    if ((buttons & B_PRIMARY_MOUSE_BUTTON) == 0 || !Divider().Contains(where)) return;
    if (clicks == 2) {
      Toggle();
      return;
    }
    SetMouseEventMask(B_POINTER_EVENTS, B_LOCK_WINDOW_FOCUS | B_SUSPEND_VIEW_FOCUS);
    dragged_ = true;
    from_ = ConvertToScreen(where).x;
    started_ = Shown();
    Invalidate(Divider());
  }

  void MouseMoved(BPoint where, uint32 transit, const BMessage* message) override {
    bool over = dragged_ || (transit != B_EXITED_VIEW && Divider().Contains(where));
    BCursor cursor(over ? B_CURSOR_ID_RESIZE_EAST_WEST : B_CURSOR_ID_SYSTEM_DEFAULT);
    SetViewCursor(&cursor);
    if (dragged_) Drag(ConvertToScreen(where).x);
    BView::MouseMoved(where, transit, message);
  }

  void MouseUp(BPoint where) override {
    if (dragged_) {
      dragged_ = false;
      Invalidate(Divider());
      if (Shown() != started_) Save();
    }
    BView::MouseUp(where);
  }

 private:
  static constexpr float kDivider = 6;

  BRect Divider() const {
    BRect divider = Bounds();
    divider.left = divider.right - kDivider + 1;
    return divider;
  }

  float Natural() const {
    return list_->Natural() + be_control_look->GetScrollBarWidth(B_VERTICAL);
  }

  float Shown() const {
    if (folded_) return SideItem::FoldedWidth();
    float em = be_plain_font->Size();
    if (wide_ > 0) return sidebar::held(wide_, Natural(), em);
    return sidebar::opens(Natural(), em);
  }

  void Fold(bool folded) {
    folded_ = folded;
    list_->Fold(folded);
    pane_->HideBar(folded);
    ShowFoot();
    Fit();
  }

  void Toggle() {
    Fold(!folded_);
    Save();
  }

  void Drag(float to) {
    if (to == from_ && Shown() == started_) return;
    float spare = Window()->Bounds().Width() - Window()->GetLayout()->MinSize().width;
    sidebar::Width next =
        sidebar::dragged(started_ + to - from_, SideItem::FoldedWidth(), Natural(),
                         Shown() + std::max(0.0f, spare), be_plain_font->Size());
    if (!next.folded) wide_ = next.width;
    if (next.folded != folded_)
      Fold(next.folded);
    else if (!next.folded)
      Fit();
  }

  void Save() { save_sidebar({wide_ / be_plain_font->Size(), folded_}); }

  SideList* list_;
  ScrollPane* pane_;
  BGroupView* foot_;
  bool folded_ = false, dragged_ = false;
  float wide_ = 0, from_ = 0, started_ = 0;
};

class TableRow : public BRow {
 public:
  TableRow(int32 index, const std::vector<std::string>& cells) : index_(index) {
    for (size_t i = 0; i < cells.size(); i++) SetField(new BStringField(cells[i].c_str()), i);
  }

  int32 Index() const { return index_; }

 private:
  int32 index_;
};

class Table : public BColumnListView {
 public:
  Table(int32 id, const std::vector<Op::Column>& columns)
      : BColumnListView("table", B_NAVIGABLE, B_FANCY_BORDER), id_(id) {
    float em = be_plain_font->Size();
    for (size_t i = 0; i < columns.size(); i++)
      AddColumn(new BStringColumn(columns[i].title.c_str(), columns[i].width * em, 3 * em,
                                  100 * em, B_TRUNCATE_END),
                i);
    SetSelectionMode(B_SINGLE_SELECTION_LIST);
    SetColumnFlags(B_ALLOW_COLUMN_RESIZE);
    SetSortingEnabled(true);
    if (CountColumns() > 0) SetSortColumn(ColumnAt(int32(0)), false, true);
  }

  void SetRows(const std::vector<std::vector<std::string>>& rows) {
    quiet_ = true;
    Clear();
    for (size_t i = 0; i < rows.size(); i++) AddRow(new TableRow(i, rows[i]));
    quiet_ = false;
  }

  void SelectQuietly(int32 index) {
    if (index == Selected()) return;
    quiet_ = true;
    DeselectAll();
    for (int32 i = 0; i < CountRows(); i++) {
      BRow* row = RowAt(i);
      if (static_cast<TableRow*>(row)->Index() == index) SetFocusRow(row, true);
    }
    quiet_ = false;
  }

  void SelectionChanged() override {
    BColumnListView::SelectionChanged();
    if (quiet_) return;
    Event event{kSelect, id_, {}, false};
    event.index = Selected();
    push(event);
  }

 private:
  int32 Selected() const {
    BRow* row = CurrentSelection();
    return row == nullptr ? -1 : static_cast<TableRow*>(row)->Index();
  }

  int32 id_;
  bool quiet_ = false;
};

float capital_height(const BFont& font) {
  static std::mutex measuring;
  static std::map<std::pair<uint32, uint16>, float> measured;
  std::lock_guard<std::mutex> guard(measuring);
  auto key = std::make_pair(font.FamilyAndStyle(), font.Face());
  auto known = measured.find(key);
  if (known == measured.end()) {
    const float size = 100;
    BFont large(font);
    large.SetSize(size);
    large.SetRotation(0);
    BRect capital;
    large.GetBoundingBoxesAsGlyphs("H", 1, B_PRINTING_METRIC, &capital);
    font_height height;
    large.GetHeight(&height);
    float tall = capital.IsValid() && capital.top < 0 ? -capital.top : height.ascent;
    known = measured.emplace(key, tall / size).first;
  }
  return known->second * font.Size();
}

class Query : public BTextView {
 public:
  Query(int32 id, const std::string& hint, float scale, bool keys)
      : BTextView("query"), id_(id), hint_(hint), keys_(keys) {
    SetWordWrap(false);
    SetStylable(false);
    DisallowChar('\n');
    DisallowChar(B_TAB);
    BFont font(be_plain_font);
    font.SetSize(be_plain_font->Size() * scale);
    SetFontAndColor(&font);
    font_height height;
    font.GetHeight(&height);
    line_ = ceilf(height.ascent + height.descent + height.leading);
    base_ = height.ascent + 1;
    uneven_ = 2 * base_ - capital_height(font) - line_;
    spare_ = ceilf(2 + fabsf(uneven_));
    Center(line_ + spare_);
    SetExplicitMinSize(BSize(B_SIZE_UNSET, line_ + spare_ - 1));
    SetExplicitMaxSize(BSize(B_SIZE_UNLIMITED, line_ + spare_ - 1));
  }

  void Fill() {
    fills_ = true;
    SetExplicitMaxSize(BSize(B_SIZE_UNLIMITED, B_SIZE_UNLIMITED));
  }

  float Spare() const { return spare_; }

  void Paint(Color back, Color text, Color hint) {
    back_ = back;
    text_ = text;
    hint_color_ = hint;
    if (Window() != nullptr) Apply();
  }

  void AttachedToWindow() override {
    BTextView::AttachedToWindow();
    Apply();
  }

  void MessageReceived(BMessage* message) override {
    if (message->what == B_COLORS_UPDATED) Apply();
    BTextView::MessageReceived(message);
  }

  void Draw(BRect update) override {
    BTextView::Draw(update);
    if (TextLength() > 0) return;
    BFont font;
    GetFontAndColor(0, &font);
    font_height height;
    font.GetHeight(&height);
    PushState();
    SetFont(&font);
    SetDrawingMode(B_OP_OVER);
    SetHighColor(hint_color_(this));
    DrawString(hint_.c_str(), TextRect().LeftTop() + BPoint(0, base_));
    PopState();
  }

  void FrameResized(float width, float height) override {
    BTextView::FrameResized(width, height);
    if (fills_) Center(height + 1);
    if (TextRect().right <= width) ScrollTo(0, Bounds().top);
  }

  void MakeFocus(bool focus) override {
    BTextView::MakeFocus(focus);
    if (Parent() != nullptr) Parent()->Invalidate();
  }

  void MouseDown(BPoint where) override {
    BTextView::MouseDown(where);
    Happened(kPressed, kKeyEnter);
  }

  void KeyDown(const char* bytes, int32 count) override {
    if (keys_) switch (bytes[0]) {
      case B_UP_ARROW:
        return Happened(kKey, kKeyUp);
      case B_DOWN_ARROW:
        return Happened(kKey, kKeyDown);
      case B_ENTER:
        return Happened(kKey, kKeyEnter);
    }
    BTextView::KeyDown(bytes, count);
  }

  void SetTextQuietly(const char* text) {
    quiet_ = true;
    SetText(text);
    Select(TextLength(), TextLength());
    quiet_ = false;
  }

 protected:
  void InsertText(const char* text, int32 length, int32 offset,
                  const text_run_array* runs) override {
    bool hinted = TextLength() == 0;
    BTextView::InsertText(text, length, offset, runs);
    if (hinted) Invalidate();
    Report();
  }

  void DeleteText(int32 from, int32 to) override {
    BTextView::DeleteText(from, to);
    if (TextLength() == 0) Invalidate();
    Report();
  }

 private:
  void Happened(Canvas_event what, Key key) {
    Event event{kCanvas, id_, {}, false};
    event.canvas = what;
    event.key = key;
    push(std::move(event));
  }

  void Center(float tall) {
    float spare = std::max(spare_, tall - line_);
    SetInsets(0, (spare - uneven_) / 2, 0, (spare + uneven_) / 2);
  }

  void Apply() {
    SetViewColor(back_(this));
    SetLowColor(back_(this));
    rgb_color text = text_(this);
    BFont font;
    GetFontAndColor(0, &font);
    SetFontAndColor(&font, B_FONT_ALL, &text);
    Invalidate();
  }

  void Report() {
    if (quiet_) return;
    if (Window() != nullptr)
      if (auto scroll = find_view<FittedScroll>(Window()->ChildAt(0))) scroll->Rewind();
    echoes_.Sent(Text());
    push({kChange, id_, Text(), false});
  }

 public:
  Echoes& Sent() { return echoes_; }

 private:
  Echoes echoes_;
  int32 id_;
  std::string hint_;
  bool keys_;
  Color back_ = [](const BView*) { return ui_color(B_DOCUMENT_BACKGROUND_COLOR); };
  Color text_ = [](const BView*) { return ui_color(B_DOCUMENT_TEXT_COLOR); };
  Color hint_color_ = [](const BView*) { return fainter(kHint); };
  bool quiet_ = false;
  bool fills_ = false;
  float line_ = 0;
  float base_ = 0;
  float uneven_ = 0;
  float spare_ = 0;
};

class SearchField : public BGroupView {
 public:
  SearchField(Query* query, bool border)
      : BGroupView("search field", B_HORIZONTAL, 0),
        query_(query),
        border_(border) {
    SetFlags(Flags() | B_WILL_DRAW | B_DRAW_ON_CHILDREN | B_FULL_UPDATE_ON_RESIZE);
    SetViewUIColor(B_DOCUMENT_BACKGROUND_COLOR);
    float inset = roundf(be_plain_font->Size() / 2);
    float side = border ? inset : 0;
    float above = border ? std::max(0.0f, (inset - query->Spare()) / 2) : 0;
    GroupLayout()->SetInsets(side, above, side, above);
    if (!border) query->Fill();
    query->SetExplicitAlignment(BAlignment(
        B_ALIGN_USE_FULL_WIDTH, border ? B_ALIGN_MIDDLE : B_ALIGN_USE_FULL_HEIGHT));
    GroupLayout()->AddView(query);
  }

  Query* Input() const { return query_; }

  void Hold(BView* before, BView* after) {
    if (before != nullptr) GroupLayout()->AddView(0, before);
    if (after != nullptr) GroupLayout()->AddView(after);
  }

  void Paint(Color back, Color text, Color hint) {
    back_ = back;
    SetViewColor(back_(this));
    Invalidate();
    query_->Paint(back, text, hint);
  }

  void MessageReceived(BMessage* message) override {
    if (message->what == B_COLORS_UPDATED && back_) {
      SetViewColor(back_(this));
      Invalidate();
    }
    BGroupView::MessageReceived(message);
  }

  void DrawAfterChildren(BRect update) override {
    if (!border_) return;
    BRect bounds = Bounds();
    be_control_look->DrawTextControlBorder(this, bounds, update,
                                           ui_color(B_PANEL_BACKGROUND_COLOR),
                                           query_->IsFocus() ? BControlLook::B_FOCUSED : 0);
  }

 private:
  Query* query_;
  bool border_;
  Color back_;
};

class Popover : public MenuedWindow {
 public:
  Popover(int32 id, float margin)
      : MenuedWindow(BRect(0, 0, 100, 100), "", B_BORDERED_WINDOW_LOOK,
                     B_FLOATING_ALL_WINDOW_FEEL,
                     B_NOT_MOVABLE | B_NOT_RESIZABLE | B_NOT_ZOOMABLE | B_NOT_CLOSABLE |
                         B_NOT_MINIMIZABLE | B_ASYNCHRONOUS_CONTROLS,
                     B_ALL_WORKSPACES),
        id_(id) {
    AddCommonFilter(new BMessageFilter(B_ANY_DELIVERY, B_ANY_SOURCE, B_KEY_DOWN,
                                       &Popover::FilterKey));
    BGroupLayout* layout = new BGroupLayout(B_VERTICAL, 0);
    SetLayout(layout);
    content_ = new GroupView(B_VERTICAL);
    content_->GroupLayout()->SetInsets(margin);
    layout->AddView(content_);
    AddShortcut(',', B_COMMAND_KEY, new BMessage(kSettingsMessage));
  }

  BGroupLayout* Content() const { return content_->GroupLayout(); }

  void Present(BRect anchor) {
    anchor_ = anchor;
    Place();
    if (IsHidden()) Show();
    Activate(true);
  }

  void Dismiss() {
    if (!IsHidden()) Hide();
  }

  void Fit() {
    if (!IsHidden()) Place();
  }

  void WindowActivated(bool active) override {
    BWindow::WindowActivated(active);
    if (active || IsHidden()) return;
    BPoint where;
    uint32 buttons;
    content_->GetMouse(&where, &buttons, false);
    content_->ConvertToScreen(&where);
    if (buttons != 0 && anchor_.InsetByCopy(-1, -1).Contains(where)) return;
    push({kClose, id_, {}, false});
  }

  bool QuitRequested() override {
    push({kClose, id_, {}, false});
    return false;
  }

  void MessageReceived(BMessage* message) override {
    if (redraws_icons(this, message)) return;
    if (message->what == kEvent)
      report(message);
    else
      BWindow::MessageReceived(message);
  }

 private:
  void Place() {
    BSize size = GetLayout()->PreferredSize();
    ResizeTo(size.Width(), size.Height());
    BRect screen = BScreen(this).Frame();
    float gap = be_control_look->DefaultLabelSpacing();
    float left = roundf((anchor_.left + anchor_.right - size.Width()) / 2);
    left = std::max(screen.left + gap, std::min(left, screen.right - size.Width() - gap));
    float top = anchor_.bottom + gap;
    float above = anchor_.top - gap - size.Height();
    if (top + size.Height() > screen.bottom && above >= screen.top) top = above;
    MoveTo(left, top);
  }

  static filter_result FilterKey(BMessage* message, BHandler**, BMessageFilter* filter) {
    Popover* popover = static_cast<Popover*>(filter->Looper());
    if (message->GetInt32("raw_char", 0) != B_ESCAPE) return B_DISPATCH_MESSAGE;
    if (!held_escape(message)) push({kClose, popover->id_, {}, false});
    return B_SKIP_MESSAGE;
  }

  int32 id_;
  BGroupView* content_;
  BRect anchor_;
};

BBitmap* scaled(BBitmap* bitmap, float height) {
  BRect bounds = bitmap->Bounds();
  float width = roundf(height * (bounds.Width() + 1) / (bounds.Height() + 1));
  if (BBitmap* small = shrunk(bitmap, (int32)width, (int32)height)) return small;
  BRect frame(0, 0, width - 1, height - 1);
  bool alpha = has_alpha(bitmap);
  BBitmap* copy =
      new BBitmap(frame, B_BITMAP_ACCEPTS_VIEWS, alpha ? B_RGBA32 : B_RGB32);
  if (alpha) memset(copy->Bits(), 0, copy->BitsLength());
  BView* view = new BView(frame, "scale", 0, 0);
  copy->AddChild(view);
  if (copy->Lock()) {
    if (alpha) {
      view->SetDrawingMode(B_OP_ALPHA);
      view->SetBlendingMode(B_PIXEL_ALPHA, B_ALPHA_COMPOSITE);
    }
    view->DrawBitmap(bitmap, bounds, frame, B_FILTER_BITMAP_BILINEAR);
    view->Sync();
    copy->RemoveChild(view);
    copy->Unlock();
  }
  delete view;
  return copy;
}

enum { kPictureRead = 'gpic', kPictureTaken = 'gptk' };

class PictureReader {
 public:
  static void Read(BMessenger target, const std::string& file, float height) {
    PictureReader& reader = TheReader();
    std::lock_guard<std::mutex> lock(reader.mutex_);
    reader.jobs_.push_back({target, file, height});
    reader.more_.notify_one();
  }

  static void Forget(BMessenger target, const std::string& file, float height) {
    PictureReader& reader = TheReader();
    std::lock_guard<std::mutex> lock(reader.mutex_);
    auto& jobs = reader.jobs_;
    jobs.erase(std::remove_if(jobs.begin(), jobs.end(),
                              [&](const Job& job) {
                                return job.height == height && job.file == file &&
                                       job.target == target;
                              }),
               jobs.end());
  }

  static void Finish() {
    if (!started_) return;
    PictureReader& reader = TheReader();
    std::unique_lock<std::mutex> lock(reader.mutex_);
    reader.jobs_.clear();
    reader.rested_.wait(lock, [&reader]() { return !reader.busy_; });
  }

 private:
  static PictureReader& TheReader() {
    static PictureReader* reader = new PictureReader();
    return *reader;
  }

  struct Job {
    BMessenger target;
    std::string file;
    float height;
  };

  PictureReader() {
    started_ = true;
    std::thread([this]() {
      for (;;) Run(Next());
    }).detach();
  }

  Job Next() {
    std::unique_lock<std::mutex> lock(mutex_);
    busy_ = false;
    rested_.notify_all();
    more_.wait(lock, [this]() { return !jobs_.empty(); });
    busy_ = true;
    Job job = jobs_.front();
    jobs_.pop_front();
    return job;
  }

  static void Run(const Job& job) {
    if (!job.target.IsValid()) return;
    BBitmap* bitmap = BTranslationUtils::GetBitmapFile(job.file.c_str());
    if (bitmap == nullptr) return;
    if (job.height > 0) {
      BBitmap* copy = scaled(bitmap, job.height);
      delete bitmap;
      bitmap = copy;
    }
    BMessage message(kPictureRead);
    message.AddString("file", job.file.c_str());
    message.AddFloat("height", job.height);
    message.AddPointer("bitmap", bitmap);
    BMessage reply;
    if (job.target.SendMessage(&message, &reply) != B_OK || reply.what != kPictureTaken)
      delete bitmap;
  }

  std::mutex mutex_;
  static inline std::atomic<bool> started_ = false;
  std::condition_variable more_, rested_;
  bool busy_ = false;
  std::deque<Job> jobs_;
};

BFont font_of(int32 font);

const uint8 kSpacing = B_CHAR_SPACING;

BFont faced(bool bold, int32 face) {
  if (face == 2) {
    BFont font(be_fixed_font);
    if (bold) font.SetFace(B_BOLD_FACE);
    return font;
  }
  BFont font(bold ? be_bold_font : be_plain_font);
  if (face == 1) font.SetFace(bold ? B_BOLD_FACE | B_ITALIC_FACE : B_ITALIC_FACE);
  return font;
}

class TextArea : public BTextView {
 public:
  TextArea(int32 id, bool field, int32 submit, std::string placeholder, int32 lines,
           float column)
      : BTextView("text area"),
        lines_(lines),
        column_(column),
        id_(id),
        submit_(submit),
        field_(field),
        placeholder_(std::move(placeholder)) {
    SetStylable(true);
    SetWordWrap(true);
    SetDoesUndo(false);
    if (field) {
      BecomeField();
      return;
    }
    float em = be_plain_font->Size();
    SetExplicitMinSize(BSize(em * 20, em * 8));
    SetExplicitPreferredSize(BSize(em * 44, em * 40));
    SetExplicitMaxSize(BSize(B_SIZE_UNLIMITED, B_SIZE_UNLIMITED));
  }

  void BecomeField() {
    float em = be_plain_font->Size();
    float inset = floorf(be_control_look->DefaultLabelSpacing() / 2);
    SetInsets(inset, inset, inset, inset);
    font_height height;
    be_plain_font->GetHeight(&height);
    float line = ceilf(height.ascent + height.descent + height.leading);
    float tall = line * lines_ + inset * 2;
    SetExplicitMinSize(BSize(em * 20, tall));
    SetExplicitPreferredSize(BSize(em * 40, tall));
    SetExplicitMaxSize(BSize(B_SIZE_UNLIMITED, tall));
  }

  void AttachedToWindow() override {
    BTextView::AttachedToWindow();
    SetViewUIColor(B_DOCUMENT_BACKGROUND_COLOR);
    SetLowUIColor(B_DOCUMENT_BACKGROUND_COLOR);
    Center();
  }

  void FrameResized(float width, float height) override {
    Center();
    BTextView::FrameResized(width, height);
  }

  void Set(int32 revision, const std::string& text, int32 from, int32 upto) {
    if (revision != revision_) return;
    quiet_ = true;
    const char* had = Text();
    int32 old_size = TextLength(), size = text.size();
    int32 start = 0;
    while (start < old_size && start < size && had[start] == text[start]) start++;
    while (start > 0 && Inside(text[start])) start--;
    int32 tail = 0;
    while (tail < old_size - start && tail < size - start &&
           had[old_size - 1 - tail] == text[size - 1 - tail])
      tail++;
    while (tail > 0 && Inside(text[size - tail])) tail--;
    if (old_size - tail > start) Delete(start, old_size - tail);
    if (size - tail > start) Insert(start, text.data() + start, size - tail - start);
    Select(from, upto);
    ScrollToSelection();
    quiet_ = false;
    changed_ = false;
    GetSelection(&from_, &upto_);
  }

  void SetSpans(int32 size, const std::vector<Op::Span>& spans) {
    if (size != TextLength() || spans.empty()) return;
    std::vector<text_run> wanted;
    for (const Op::Span& span : spans) wanted.push_back({span.from, Font(span), Color(span)});
    text_run_array* had = RunArray(0, size);
    std::vector<int> old, starts;
    for (int32 i = 0; had != nullptr && i < had->count; i++) old.push_back(had->runs[i].offset);
    for (const text_run& run : wanted) starts.push_back(run.offset);
    std::vector<int> differing = runs::differing(old, starts, size, [&](int32 i, int32 j) {
      return had->runs[i].color == wanted[j].color && had->runs[i].font == wanted[j].font;
    });
    if (had != nullptr) FreeRunArray(had);
    int32 count = wanted.size();
    for (int32 i : differing)
      SetFontAndColor(wanted[i].offset, i + 1 < count ? wanted[i + 1].offset : size,
                      &wanted[i].font, B_FONT_ALL, &wanted[i].color);
  }

  void Draw(BRect update) override {
    BTextView::Draw(update);
    if (TextLength() > 0 || placeholder_.empty()) return;
    font_height height;
    be_plain_font->GetHeight(&height);
    SetFont(be_plain_font);
    SetHighColor(fainter(kHint));
    SetDrawingMode(B_OP_OVER);
    BRect text = TextRect();
    DrawString(placeholder_.c_str(), BPoint(text.left, text.top + ceilf(height.ascent)));
    SetDrawingMode(B_OP_COPY);
  }

  void Command(int32 command) {
    if (command == 0)
      Cut(be_clipboard);
    else if (command == 1)
      Copy(be_clipboard);
    else if (command == 2)
      Paste(be_clipboard);
    else
      SelectAll();
    Report();
  }

  void KeyDown(const char* bytes, int32 count) override {
    if (submit_ >= 0 && count == 1 && bytes[0] == B_ENTER && (modifiers() & B_SHIFT_KEY) == 0) {
      Report();
      push(Event{kClick, submit_, "", false});
      return;
    }
    BTextView::KeyDown(bytes, count);
    Report();
  }

  void MouseUp(BPoint where) override {
    BTextView::MouseUp(where);
    Report();
  }

  void Select(int32 from, int32 upto) override {
    BTextView::Select(from, upto);
    Report();
  }

  void MessageReceived(BMessage* message) override {
    if (message->what != kReport) BTextView::MessageReceived(message);
    Report();
  }

 protected:
  void InsertText(const char* text, int32 length, int32 offset,
                  const text_run_array* runs) override {
    BTextView::InsertText(text, length, offset, runs);
    if (TextLength() == length) Invalidate();
    Changed();
  }

  void DeleteText(int32 from, int32 upto) override {
    BTextView::DeleteText(from, upto);
    if (TextLength() == 0) Invalidate();
    Changed();
  }

 private:
  int32 lines_;
  static const uint32 kReport = 'grep';

  static bool Inside(char byte) { return (byte & 0xc0) == 0x80; }

  void Changed() {
    if (quiet_) return;
    revision_++;
    if (changed_) return;
    changed_ = true;
    if (BLooper* looper = Looper()) looper->PostMessage(kReport, this);
  }

  void Report() {
    if (quiet_) return;
    int32 from, upto;
    GetSelection(&from, &upto);
    if (!changed_ && from == from_ && upto == upto_) return;
    changed_ = false;
    from_ = from;
    upto_ = upto;
    Event event{kEdited, id_, std::string(Text(), TextLength()), false};
    event.index = revision_;
    event.from = from;
    event.upto = upto;
    push(std::move(event));
  }

  void Center() {
    if (field_) return;
    float em = be_plain_font->Size();
    float side = std::max(em * 2, floorf((Bounds().Width() - em * column_) / 2));
    if (side == side_) return;
    side_ = side;
    SetInsets(side, em * 2, side, em * 2);
  }

  friend class Paragraph;

  static BFont Font(const Op::Span& span) {
    BFont font = faced(span.bold, span.fixed ? 2 : span.italic ? 1 : 0);
    font.SetSize(font_of(span.size == 2 ? 4 : span.size == 1 ? 3 : 0).Size());
    return font;
  }

  static rgb_color Color(const Op::Span& span) {
    rgb_color text = ui_color(B_DOCUMENT_TEXT_COLOR);
    if (span.tone == 2) return ui_color(B_LINK_TEXT_COLOR);
    return span.tone == 1 ? fainter(kMuted) : text;
  }

  float column_;
  int32 id_, submit_;
  bool field_;
  std::string placeholder_;
  int32 revision_ = 0;
  int32 from_ = 0, upto_ = 0;
  bool quiet_ = false, changed_ = false;
  float side_ = -1;
};

bool keeps_keyboard(BWindow* window);


class Canvas : public BView, public Shows_icons {
 public:
  Canvas(int32 id, const bool (&traits)[7])
      : BView("canvas", B_WILL_DRAW | B_FRAME_EVENTS | B_FULL_UPDATE_ON_RESIZE |
                            (traits[0] ? B_NAVIGABLE : 0)),
        id_(id),
        keys_(traits[0]),
        hovers_(traits[1]),
        scrolls_(traits[2]),
        wider_(traits[3]),
        taller_(traits[4]),
        points_(traits[5]),
        takes_(traits[6]) {}

  ~Canvas() override {
    for (auto& [key, picture] : pictures_) delete picture.bitmap;
  }

  void SetFit(float width, float height) {
    float em = be_plain_font->Size();
    auto extent = [em](float ems) { return std::max(0.0f, ceilf(ems * em - 0.01f) - 1); };
    BSize size(extent(width), extent(height));
    own_size(this, size, size,
             BSize(wider_ ? B_SIZE_UNLIMITED : size.width,
                   taller_ ? B_SIZE_UNLIMITED : size.height));
  }

  void SetEnabled(bool enabled) {
    enabled_ = enabled;
    if (!keys_) return;
    if (!enabled && IsFocus()) MakeFocus(false);
    SetFlags(enabled ? Flags() | B_NAVIGABLE : Flags() & ~B_NAVIGABLE);
  }

  void ShowMenu(int32 answer, int32 rows, const std::vector<std::string>& items, int32 marked) {
    BPopUpMenu* menu = new BPopUpMenu("canvas", false, false, B_ITEMS_IN_MATRIX);
    BSize size = item_size(items);
    for (int32 i = 0; i < static_cast<int32>(items.size()); i++) {
      BMessage* message = new BMessage(kEvent);
      message->AddInt32("gui:id", answer);
      message->AddInt32("gui:kind", kSelect);
      message->AddInt32("gui:index", i);
      BMenuItem* item = new BMenuItem(items[i].c_str(), message);
      item->SetMarked(i == marked);
      BPoint at((i / rows) * (size.width + 1), (i % rows) * (size.height + 1));
      menu->AddItem(item, BRect(at, size));
    }
    menu->SetTargetForItems(Window());
    menu->SetAsyncAutoDestruct(true);
    menu->Go(ConvertToScreen(BPoint(0, Bounds().bottom + 1)), true, true,
             ConvertToScreen(Bounds()), true);
  }

  bool Drawn() const { return drawn_ || !Bounds().IsValid(); }

  void Set(const std::vector<Shape>& shapes) {
    size_t before = shapes_.size();
    bool adds = before > 0 && shapes.size() > before && Window() != nullptr;
    for (size_t i = 0; adds && i < shapes.size(); i++)
      adds = shapes[i].kind != Shape::kPixels &&
             (i >= before || shapes[i].print == shapes_[i].print);
    shapes_ = shapes;
    std::map<std::string, std::shared_ptr<BBitmap>> icons;
    for (const Shape& shape : shapes_) {
      if (shape.kind != Shape::kIcon) continue;
      std::string key = IconKey(shape);
      if (icons.count(key) != 0) continue;
      auto found = icons_.find(key);
      if (found != icons_.end()) {
        icons[key] = found->second;
        icons_.erase(found);
      } else {
        icons[key] = load_icon(shape.icon, shape.text.c_str(), shape.frame.Width() + 1);
      }
    }
    icons_ = std::move(icons);
    Cover();
    if (adds) {
      Paint(*this, before, Bounds());
      Flush();
      Stand(before);
    } else {
      standing_.reset();
      Invalidate();
    }
    if (drawn_ || !sized_) return;
    drawn_ = true;
    for (BView* view = Parent(); view != nullptr; view = view->Parent())
      if (auto scroll = dynamic_cast<ScrollableGroup*>(view)) scroll->Arrive();
  }

  void IconsChanged() override {
    if (icons_.empty()) return;
    standing_.reset();
    Invalidate();
  }

  void KeepPicture(int32 id, int32 width, int32 height, const std::string& pixels) {
    BRect bounds(0, 0, width - 1, height - 1);
    std::unique_ptr<BBitmap> bitmap = std::move(spare_);
    if (bitmap == nullptr || bitmap->Bounds() != bounds)
      bitmap.reset(new BBitmap(bounds, B_RGB32));
    bitmap->ImportBits(pixels.data(), pixels.size(), width * 4, 0, B_RGB32);
    kept_[id] = std::move(bitmap);
  }

  void DropPicture(int32 id) {
    auto found = kept_.find(id);
    if (found == kept_.end()) return;
    spare_ = std::move(found->second);
    kept_.erase(found);
  }

  void SetPictures(const std::vector<std::pair<std::string, float>>& pictures) {
    std::set<std::pair<std::string, float>> wanted(pictures.begin(), pictures.end());
    for (auto it = pictures_.begin(); it != pictures_.end();) {
      if (wanted.count(it->first) != 0) {
        ++it;
      } else {
        if (it->second.bitmap == nullptr)
          PictureReader::Forget(BMessenger(this), it->first.first, it->first.second);
        delete it->second.bitmap;
        it = pictures_.erase(it);
      }
    }
    for (const auto& key : pictures)
      if (pictures_.emplace(key, Picture{}).second && Window() != nullptr)
        PictureReader::Read(BMessenger(this), key.first, key.second);
  }

  void SetTips(const std::vector<std::pair<BRect, std::string>>& tips) { tips_ = tips; }

  void ScrollInto(float top, float bottom) {
    if (BWindow* window = Window()) window->Layout(false);
    for (BView* view = Parent(); view != nullptr; view = view->Parent()) {
      BScrollBar* bar = view->ScrollBar(B_VERTICAL);
      if (bar == nullptr) continue;
      BRect shown = view->Bounds();
      float from = view->ConvertFromScreen(ConvertToScreen(BPoint(0, top))).y;
      float to = view->ConvertFromScreen(ConvertToScreen(BPoint(0, bottom))).y;
      if (from < shown.top)
        bar->SetValue(from);
      else if (to > shown.bottom)
        bar->SetValue(std::min(from, to - shown.Height()));
      return;
    }
  }

  void AttachedToWindow() override {
    BView::AttachedToWindow();
    AdoptGround();
    if (keeps_keyboard(Window())) SetFlags(Flags() & ~B_NAVIGABLE);
    for (const auto& [key, picture] : pictures_)
      if (picture.bitmap == nullptr) PictureReader::Read(BMessenger(this), key.first, key.second);
    Measure();
  }

  void DetachedFromWindow() override {
    {
      std::lock_guard<std::mutex> guard(shared);
      if (part_carried.from == id_) part_carried = {};
    }
    for (const auto& [key, picture] : pictures_)
      if (picture.bitmap == nullptr)
        PictureReader::Forget(BMessenger(this), key.first, key.second);
    BView::DetachedFromWindow();
  }

  void FrameResized(float, float) override { Measure(); }

  void Draw(BRect update) override {
    TellSeen();
    update = update & Bounds();
    if (!update.IsValid()) return;
    BRegion open(update);
    Uncover(this, &open);
    ConstrainClippingRegion(CountChildren() > 0 ? &open : nullptr);
    if (grounded_ && !covered_) {
      if (ShowStanding(update) || Compose(update)) return ConstrainClippingRegion(nullptr);
      SetDrawingMode(B_OP_COPY);
      SetHighColor(behind(this));
      FillRect(update);
    }
    Paint(*this, 0, update);
    ConstrainClippingRegion(nullptr);
  }

  void Uncover(BView* view, BRegion* open) {
    for (int32 i = 0; i < view->CountChildren(); i++) {
      BView* child = view->ChildAt(i);
      if (child->IsHidden(child)) continue;
      if ((child->Flags() & kOverBackdrop) == kOverBackdrop)
        Uncover(child, open);
      else
        open->Exclude(ConvertFromScreen(child->ConvertToScreen(child->Bounds())));
    }
  }

  void Paint(const Canvas& of, size_t first, BRect update) {
    SetDrawingMode(B_OP_ALPHA);
    SetBlendingMode(B_PIXEL_ALPHA, B_ALPHA_OVERLAY);
    bool pixels = false;
    for (size_t i = first; i < of.shapes_.size(); i++) {
      const Shape& shape = of.shapes_[i];
      if (shape.color) SetHighColor(shape.color(this));
      MovePenTo(0, 0);
      switch (shape.kind) {
        case Shape::kFill:
          Fill_smooth(this, shape.path.get());
          break;
        case Shape::kStroke:
          SetPenSize(shape.width);
          if (shape.round) SetLineMode(B_ROUND_CAP, B_ROUND_JOIN);
          StrokeShape(shape.path.get());
          if (shape.round) SetLineMode(B_BUTT_CAP, B_MITER_JOIN);
          break;
        case Shape::kText:
          Write(shape, update);
          break;
        case Shape::kField:
          Field_frame(shape);
          break;
        case Shape::kButton:
          Button_frame(shape, update);
          break;
        case Shape::kTabs:
          Tab_frames(shape, update);
          break;
        case Shape::kImage: {
          auto found = of.pictures_.find({shape.text, shape.kept});
          if (found == of.pictures_.end() || found->second.bitmap == nullptr ||
              !shape.frame.Intersects(update))
            break;
          if (!found->second.alpha) SetDrawingMode(B_OP_COPY);
          DrawBitmap(found->second.bitmap, shape.part, Whole(shape.frame),
                     B_FILTER_BITMAP_BILINEAR);
          SetDrawingMode(B_OP_ALPHA);
          break;
        }
        case Shape::kIcon:
          if (auto found = of.icons_.find(IconKey(shape));
              found != of.icons_.end() && found->second != nullptr)
            DrawBitmap(found->second.get(), found->second->Bounds(), Whole(shape.frame),
                       B_FILTER_BITMAP_BILINEAR);
          break;
        case Shape::kGradient: {
          BGradientLinear gradient(shape.at, shape.to);
          gradient.AddColor(shape.color(this), 0);
          gradient.AddColor(shape.to_color(this), 255);
          FillRect(Whole(shape.frame), gradient);
          break;
        }
        case Shape::kPixels:
          if (auto found = of.kept_.find(shape.picture); found != of.kept_.end()) {
            SetDrawingMode(B_OP_COPY);
            DrawBitmap(found->second.get(), found->second->Bounds(), Whole(shape.frame),
                       B_FILTER_BITMAP_BILINEAR);
            SetDrawingMode(B_OP_ALPHA);
            pixels = true;
          }
          break;
      }
    }
    if (pixels) Sync();
  }

  bool TakesKeys() const { return keys_ && enabled_; }

  bool Key(char byte, bool command) {
    if (!keys_ || !enabled_) return false;
    Event event = Happened(kKey);
    event.command = command;
    if (byte == B_ESCAPE || !event.Press(byte)) return false;
    push(std::move(event));
    return true;
  }

  void KeyDown(const char* bytes, int32 count) override {
    if (count != 1 || (modifiers() & B_COMMAND_KEY) != 0 || !Key(bytes[0], false))
      BView::KeyDown(bytes, count);
  }

  void MouseDown(BPoint where) override {
    if (!enabled_ || HasPart()) return;
    if (keys_ && !keeps_keyboard(Window())) MakeFocus(true);
    Event event = Happened(kPressed, where);
    if (BMessage* message = Window()->CurrentMessage()) {
      event.presses = message->GetInt32("clicks", 1);
      if (points_ && (message->GetInt32("buttons", 0) & B_SECONDARY_MOUSE_BUTTON) != 0)
        return push(Happened(kPressedSecondary, where));
    }
    push(std::move(event));
    held_ = true;
    SetMouseEventMask(B_POINTER_EVENTS);
  }

  void MouseUp(BPoint where) override {
    bool carrying = carrying_;
    carrying_ = held_ = false;
    if (!HasPart()) return push(Happened(kLetGo));
    if (!carrying) return;
    SetEventMask(B_POINTER_EVENTS);
    SetEventMask(0);
    Sync();
    let_go_of_part(ConvertToScreen(where));
  }

  void Carry(BRect part);
  bool Takes() const { return takes_; }
  int32 Id() const { return id_; }

  void MakeFocus(bool focus = true) override {
    bool before = IsFocus();
    BView::MakeFocus(focus);
    if (IsFocus() == before) return;
    Event event = Happened(kFocused);
    event.checked = IsFocus();
    push(std::move(event));
  }

  void MessageReceived(BMessage* message) override {
    if (message->what == kPictureRead || message->what == B_COLORS_UPDATED) standing_.reset();
    if (message->what == kPictureRead) return Read(message);
    float by;
    if (message->what != B_MOUSE_WHEEL_CHANGED || !enabled_ ||
        !(points_ || (scrolls_ && IsFocus())) ||
        message->FindFloat("be:wheel_delta_y", &by) != B_OK || by == 0)
      return BView::MessageReceived(message);
    BPoint where;
    uint32 buttons;
    GetMouse(&where, &buttons, false);
    Event event = Happened(kScrolled, where);
    event.by = by;
    push(std::move(event));
  }

  void MouseMoved(BPoint where, uint32 transit, const BMessage* message) override {
    if (takes_ && is_carried(message)) {
      if (transit == B_ENTERED_VIEW || transit == B_INSIDE_VIEW) {
        push(Happened(kCarried, where));
      } else if (transit == B_EXITED_VIEW) {
        push(Happened(kCarriedOff));
      }
      return;
    }
    if (carrying_) return;
    Tip(transit == B_EXITED_VIEW ? BPoint(-1, -1) : where);
    if (points_ && held_) return push(Happened(kMoved, where));
    if (!hovers_ || transit == B_OUTSIDE_VIEW) return;
    push(transit == B_EXITED_VIEW ? Happened(kLeftIt) : Happened(kMoved, where));
  }

 private:
  bool HasPart() const {
    std::lock_guard<std::mutex> guard(shared);
    return part_carried.from == id_;
  }

  void Tip(BPoint where) {
    std::string tip;
    for (const auto& [area, text] : tips_)
      if (area.Contains(where)) {
        tip = text;
        break;
      }
    if (tip == tip_) return;
    tip_ = tip;
    SetToolTip(tip.empty() ? nullptr : tip.c_str());
  }

  Event Happened(Canvas_event what, BPoint where = BPoint(0, 0)) const {
    Event event{kCanvas, id_, {}, false};
    event.canvas = what;
    event.x = where.x;
    event.y = where.y;
    return event;
  }

  void Cover() {
    bool covered = false;
    for (const Shape& shape : shapes_)
      covered = covered || (shape.kind == Shape::kPixels && shape.frame.Contains(Bounds()));
    covered_ = covered;
  }

  void AdoptGround() {
    adopt_background(this);
    grounded_ = (Flags() & kOverBackdrop) != kOverBackdrop;
    if (!grounded_) return;
    float tint = B_NO_TINT;
    color_which which = ViewUIColor(&tint);
    if (which != B_NO_COLOR)
      SetLowUIColor(which, tint);
    else
      SetLowColor(ViewColor());
    SetViewColor(B_TRANSPARENT_COLOR);
  }

  BRect Whole(BRect frame) const {
    float more = 1 - 1 / Scale();
    frame.right += more;
    frame.bottom += more;
    return frame;
  }

  bool Scales() const {
    return std::none_of(shapes_.begin(), shapes_.end(), [](const Shape& shape) {
      return shape.kind == Shape::kField || shape.kind == Shape::kButton ||
             shape.kind == Shape::kTabs;
    });
  }

  bool Compose(BRect update);

  void Stand(size_t first);
  bool ShowStanding(BRect update);

  void TellSeen() {
    if (id_ == kNoId) return;
    BRect seen = Bounds();
    for (BView* view = Parent(); view != nullptr; view = view->Parent()) {
      BRect shown = view->ConvertToScreen(view->Bounds());
      seen = seen & ConvertFromScreen(shown);
    }
    if (!seen.IsValid() || (seen.top == seen_.top && seen.bottom == seen_.bottom)) return;
    seen_ = seen;
    push(Happened(kSeen, BPoint(seen.top, seen.bottom)));
  }

  void Measure() {
    BRect bounds = Bounds();
    if (bounds.Width() <= 0 || bounds.Height() < 0) return;
    TellSeen();
    sized_ = true;
    Event event = Happened(kSized, BPoint(bounds.Width() + 1, bounds.Height() + 1));
    event.em = be_plain_font->Size();
    push(std::move(event));
  }

  void Read(BMessage* message) {
    void* pointer;
    if (message->FindPointer("bitmap", &pointer) != B_OK) return;
    auto bitmap = static_cast<BBitmap*>(pointer);
    std::string file = message->GetString("file", "");
    float height = message->GetFloat("height", 0);
    auto found = pictures_.find({file, height});
    if (found == pictures_.end()) return;
    message->SendReply(kPictureTaken);
    delete found->second.bitmap;
    found->second = {bitmap, has_alpha(bitmap)};
    BRect bounds = bitmap->Bounds();
    Event event = Happened(kRead, BPoint(bounds.Width() + 1, bounds.Height() + 1));
    event.text = file;
    event.kept = height;
    push(std::move(event));
  }

  static std::string IconKey(const Shape& shape) {
    return std::to_string(shape.icon) + ":" + std::to_string(shape.frame.IntegerWidth()) + ":" +
           shape.text;
  }

  // The system's look draws only what meets the part asked for, and compares the
  // two in the view's coordinates, moved to them here as it moves the frame.
  BRect Asked(BRect update) const {
    BPoint corners[] = {update.LeftTop(), update.RightBottom()};
    TransformTo(B_VIEW_COORDINATES).Apply(corners, 2);
    return BRect(corners[0], corners[1]);
  }

  void Field_frame(const Shape& shape) {
    BRect rect = shape.frame;
    uint32 flags = (shape.focused ? BControlLook::B_FOCUSED : 0) |
                   (shape.enabled ? 0 : BControlLook::B_DISABLED);
    SetDrawingMode(B_OP_COPY);
    SetPenSize(1);
    be_control_look->DrawTextControlBorder(this, rect, Asked(shape.frame), behind(this), flags);
    SetHighColor(shape.color(this));
    FillRect(rect);
    SetDrawingMode(B_OP_ALPHA);
  }

  void Button_frame(const Shape& shape, BRect update) {
    BRect rect = shape.frame;
    rgb_color base = shade(this, B_PANEL_BACKGROUND_COLOR);
    uint32 flags = shape.pressed ? BControlLook::B_ACTIVATED : 0;
    SetDrawingMode(B_OP_COPY);
    SetPenSize(1);
    be_control_look->DrawButtonFrame(this, rect, update, base, base, flags, shape.borders);
    be_control_look->DrawButtonBackground(this, rect, update, base, flags);
    SetDrawingMode(B_OP_ALPHA);
  }

  void Tab_frames(const Shape& shape, BRect update) {
    update = Asked(update);
    BRect rect = shape.frame;
    rgb_color base = shade(this, B_PANEL_BACKGROUND_COLOR);
    uint32 borders = BControlLook::B_TOP_BORDER | BControlLook::B_BOTTOM_BORDER;
    int32 last = static_cast<int32>(shape.tabs.size()) - 1;
    SetDrawingMode(B_OP_COPY);
    SetPenSize(1);
    be_control_look->DrawTabFrame(this, rect, update, base, 0, borders, B_NO_BORDER);
    for (int32 i = 0; i <= last; i++) {
      BRect tab = shape.tabs[i];
      if (i == shape.front)
        be_control_look->DrawActiveTab(this, tab, update, base, 0, borders,
                                       BControlLook::B_TOP_BORDER, i, shape.front, 0, last);
      else
        be_control_look->DrawInactiveTab(this, tab, update, base, 0, borders,
                                         BControlLook::B_TOP_BORDER, i, shape.front, 0, last);
    }
    SetDrawingMode(B_OP_ALPHA);
  }

  void Write(const Shape& shape, BRect update) {
    if (shape.angle == 0 && (shape.at.y + shape.size < update.top || shape.at.y - shape.size > update.bottom)) return;
    BFont font = faced(shape.bold, shape.face);
    font.SetSize(shape.size);
    font.SetSpacing(kSpacing);
    SetFont(&font);
    BString text(shape.text.c_str());
    if (shape.within >= 0)
      TruncateString(&text, shape.cut_middle ? B_TRUNCATE_MIDDLE : B_TRUNCATE_END,
                     shape.within + 1);
    float across = 0, down = capital_height(font) / 2;
    if (shape.align != 0) across = -StringWidth(text.String()) / (shape.align == 1 ? 2 : 1);
    float turn_x = cosf(shape.angle), turn_y = sinf(shape.angle);
    if (shape.angle != 0) {
      font.SetRotation(-shape.angle * 180 / M_PI);
      SetFont(&font, B_FONT_ROTATION);
    }
    DrawString(text.String(), shape.at + BPoint(across * turn_x - down * turn_y,
                                                across * turn_y + down * turn_x));
  }

  int32 id_;
  bool keys_, hovers_, scrolls_, wider_, taller_, points_, takes_;
  bool enabled_ = true, covered_ = false, grounded_ = false, held_ = false;
  bool carrying_ = false;
  BRect seen_;
  std::unique_ptr<BBitmap> standing_;
  std::vector<Shape> shapes_;
  std::map<int32, std::unique_ptr<BBitmap>> kept_;
  std::unique_ptr<BBitmap> spare_;
  struct Picture {
    BBitmap* bitmap = nullptr;
    bool alpha = false;
  };
  std::map<std::pair<std::string, float>, Picture> pictures_;
  bool sized_ = false, drawn_ = false;
  std::map<std::string, std::shared_ptr<BBitmap>> icons_;
  std::vector<std::pair<BRect, std::string>> tips_;
  std::string tip_;
};

class Offscreen : public Canvas {
 public:
  Offscreen() : Canvas(kNoId, {}) {}

  void StandFor(const BView* view) { stands_for_ = view; }
  const BView* StandsFor() const { return stands_for_; }

  void AttachedToWindow() override {}
  void FrameResized(float, float) override {}

 private:
  const BView* stands_for_ = nullptr;
};

rgb_color shade(const BView* view, color_which which) {
  if (auto sheet = dynamic_cast<const Offscreen*>(view)) view = sheet->StandsFor();
  for (; view != nullptr; view = view->Parent())
    if (auto tinted = dynamic_cast<const Tinted*>(view)) return tinted->Shade(which);
  return ui_color(which);
}

BBitmap* new_sheet(BRect size) {
  auto sheet = std::make_unique<BBitmap>(size, B_BITMAP_ACCEPTS_VIEWS, B_RGB32);
  if (sheet->InitCheck() != B_OK) return nullptr;
  Canvas* painter = new Offscreen();
  painter->ResizeTo(size.Width(), size.Height());
  sheet->AddChild(painter);
  return sheet.release();
}

bool paint_sheet(BBitmap* sheet, const Canvas& canvas, size_t first, BRect part, float density) {
  if (!sheet->Lock()) return false;
  auto painter = static_cast<Offscreen*>(sheet->ChildAt(0));
  painter->StandFor(&canvas);
  painter->SetScale(1);
  painter->SetOrigin(0, 0);
  if (first == 0) {
    rgb_color ground = behind(&canvas);
    painter->SetViewColor(ground);
    painter->SetDrawingMode(B_OP_COPY);
    painter->SetHighColor(ground);
    painter->FillRect(painter->Bounds());
  }
  painter->SetOrigin(-part.left * density, -part.top * density);
  painter->SetScale(density);
  painter->Paint(canvas, first, part);
  painter->Sync();
  sheet->Unlock();
  return true;
}

BRect dense(BRect part, float density) {
  return BRect(part.left * density, part.top * density, (part.right + 1) * density - 1,
               (part.bottom + 1) * density - 1);
}

constexpr uint32 kDenseDrag = 0x00000200;

float beyond(BRect card, float radius, float x, float y) {
  float half_width = (card.Width() + 1) / 2, half_height = (card.Height() + 1) / 2;
  float across = fabsf(x - card.left - half_width) - half_width + radius;
  float down = fabsf(y - card.top - half_height) - half_height + radius;
  return hypotf(std::max(across, 0.0f), std::max(down, 0.0f)) +
         std::min(std::max(across, down), 0.0f) - radius;
}

std::unique_ptr<BBitmap> lifted(const BBitmap& face, rgb_color edge, float radius, float density) {
  BRect card = face.Bounds();
  auto picture = std::make_unique<BBitmap>(card, density > 1 ? kDenseDrag : 0, B_RGBA32);
  if (picture->InitCheck() != B_OK) return nullptr;
  const uint8 edge_of[] = {edge.blue, edge.green, edge.red};
  for (int32 y = 0; y <= card.IntegerHeight(); y++) {
    auto from = static_cast<const uint8*>(face.Bits()) + y * face.BytesPerRow();
    auto to = static_cast<uint8*>(picture->Bits()) + y * picture->BytesPerRow();
    for (int32 x = 0; x <= card.IntegerWidth(); x++, from += 4, to += 4) {
      float out = beyond(card, radius * density, x + 0.5f, y + 0.5f);
      float inner = std::clamp(0.5f - out - density, 0.0f, 1.0f);
      for (int32 part = 0; part < 3; part++)
        to[part] = uint8(lroundf(edge_of[part] * (1 - inner) + from[part] * inner));
      to[3] = uint8(lroundf(std::clamp(0.5f - out, 0.0f, 1.0f) * 255));
    }
  }
  return picture;
}

void Canvas::Carry(BRect part) {
  if (!held_ || carrying_) return;
  part = BRect(roundf(part.left), roundf(part.top), roundf(part.right), roundf(part.bottom));
  const float density = floorf(screen_density());
  std::unique_ptr<BBitmap> face(new_sheet(dense(part.OffsetToCopy(B_ORIGIN), density)));
  if (face == nullptr || !paint_sheet(face.get(), *this, 0, part, density)) return;
  auto picture = lifted(*face, tint_color(behind(this), B_DARKEN_3_TINT),
                        be_plain_font->Size() / 3, density);
  if (picture == nullptr) return;
  BPoint where;
  uint32 buttons;
  GetMouse(&where, &buttons, false);
  if (buttons == 0) return;
  where.ConstrainTo(part);
  const BPoint grip = where - part.LeftTop();
  {
    std::lock_guard<std::mutex> guard(shared);
    if (part_carried.from != kNoId) return;
    part_carried = {id_, id_of_window(Window()), grip};
  }
  carrying_ = true;
  BMessage message(kCarriedPart);
  message.AddInt32("team", be_app->Team());
  message.AddInt32("buttons", buttons);
  DragMessage(&message, picture.release(), B_OP_ALPHA, grip);
}

void part_dropped(BWindow* window, BPoint where) {
  for (BView* view = window->FindView(window->ConvertFromScreen(where)); view != nullptr;
       view = view->Parent()) {
    auto canvas = dynamic_cast<Canvas*>(view);
    if (canvas == nullptr || !canvas->Takes()) continue;
    BPoint at = canvas->ConvertFromScreen(where);
    std::lock_guard<std::mutex> guard(shared);
    part_carried.taker = Taker{id_of_window(window), canvas->Id(), at};
    return;
  }
}

std::mutex composing;
BBitmap* composed = nullptr;

void drop_composed() {
  std::lock_guard<std::mutex> guard(composing);
  delete composed;
  composed = nullptr;
}

bool Canvas::Compose(BRect update) {
  float density = screen_density();
  if (density != floorf(density) || (density != 1 && !Scales())) return false;
  std::lock_guard<std::mutex> guard(composing);
  update.Set(floorf(update.left), floorf(update.top), ceilf(update.right), ceilf(update.bottom));
  BRect needed = dense(update.OffsetToCopy(B_ORIGIN), density);
  if (composed == nullptr || !composed->Bounds().Contains(needed)) {
    BRect size = composed == nullptr ? needed : composed->Bounds() | needed;
    delete composed;
    composed = new_sheet(size);
    if (composed == nullptr) return false;
  }
  if (!paint_sheet(composed, *this, 0, update, density)) return false;
  SetDrawingMode(B_OP_COPY);
  DrawBitmap(composed, needed, update);
  Sync();
  return true;
}

void Canvas::Stand(size_t first) {
  const size_t kMany = 300;
  float density = screen_density();
  BRect size = dense(Bounds(), density);
  if (shapes_.size() < kMany || !grounded_ || covered_ || density != floorf(density) ||
      (density != 1 && !Scales()) ||
      !BScreen(Window()).Frame().Contains(Bounds().OffsetToCopy(B_ORIGIN))) {
    standing_.reset();
    return;
  }
  if (standing_ == nullptr || standing_->Bounds() != size) {
    standing_.reset(new_sheet(size));
    first = 0;
  }
  if (standing_ != nullptr && !paint_sheet(standing_.get(), *this, first, Bounds(), density))
    standing_.reset();
}

bool Canvas::ShowStanding(BRect update) {
  if (standing_ == nullptr) return false;
  float density = screen_density();
  if (standing_->Bounds() != dense(Bounds(), density)) return false;
  update.Set(floorf(update.left), floorf(update.top), ceilf(update.right), ceilf(update.bottom));
  SetDrawingMode(B_OP_COPY);
  DrawBitmap(standing_.get(), dense(update, density), update);
  Sync();
  return true;
}

class BackdropLayout : public BGroupLayout {
 public:
  BackdropLayout() : BGroupLayout(B_VERTICAL, 0) {}

  BSize BaseMaxSize() override {
    BSize most = BGroupLayout::BaseMaxSize();
    for (int32 i = 0; i < CountItems(); i++) {
      BAlignment placed = placing_of(ItemAt(i));
      if (placed.horizontal != B_ALIGN_HORIZONTAL_UNSET &&
          placed.horizontal != B_ALIGN_USE_FULL_WIDTH)
        most.width = B_SIZE_UNLIMITED;
      if (placed.vertical != B_ALIGN_VERTICAL_UNSET && placed.vertical != B_ALIGN_USE_FULL_HEIGHT)
        most.height = B_SIZE_UNLIMITED;
    }
    return most;
  }
};

class Backdrop : public Canvas {
 public:
  Backdrop(int32 id, const bool (&traits)[7]) : Canvas(id, traits), points_(traits[5]) {
    SetLayout(layout_ = new Held<Unbound<BackdropLayout>>());
  }

  BGroupLayout* Content() const { return layout_; }

  void MouseDown(BPoint where) override {
    if (points_)
      Canvas::MouseDown(where);
    else
      pass_click(this, where);
  }

 private:
  BGroupLayout* layout_;
  bool points_;
};

bool shows_backdrop(BView* view) {
  return dynamic_cast<Backdrop*>(view) != nullptr ||
         (view->Flags() & kOverBackdrop) == kOverBackdrop;
}

Canvas* keyed_canvas(BView* view) {
  if (view->IsHidden(view)) return nullptr;
  if (auto canvas = dynamic_cast<Canvas*>(view); canvas != nullptr && canvas->TakesKeys())
    return canvas;
  for (int32 i = 0; i < view->CountChildren(); i++)
    if (Canvas* found = keyed_canvas(view->ChildAt(i))) return found;
  return nullptr;
}

bool all_drawn(BView* view) {
  if (view == nullptr || view->IsHidden(view)) return true;
  auto canvas = dynamic_cast<Canvas*>(view);
  if (canvas != nullptr && !canvas->Drawn()) return false;
  for (BView* child = view->ChildAt(0); child != nullptr; child = child->NextSibling())
    if (!all_drawn(child)) return false;
  return true;
}

bool is_canvas(BView* view) { return dynamic_cast<Canvas*>(view) != nullptr; }

class Palette : public MenuedWindow {
 public:
  Palette(int32 id, float margin, float top, float radius)
      : MenuedWindow(BRect(0, 0, 320, 80), "",
                     radius > 0 ? B_NO_BORDER_WINDOW_LOOK : B_BORDERED_WINDOW_LOOK,
                     B_FLOATING_ALL_WINDOW_FEEL,
                     B_NOT_MOVABLE | B_NOT_RESIZABLE | B_NOT_ZOOMABLE | B_NOT_CLOSABLE |
                         B_AUTO_UPDATE_SIZE_LIMITS | B_ASYNCHRONOUS_CONTROLS,
                     B_ALL_WORKSPACES),
        id_(id),
        top_(top) {
    AddCommonFilter(new BMessageFilter(B_ANY_DELIVERY, B_ANY_SOURCE, B_KEY_DOWN,
                                       &Palette::FilterKey));
    BGroupLayout* layout = new BGroupLayout(B_VERTICAL, 0);
    SetLayout(layout);
    body_ = new RoundedPanel(radius);
    body_->GroupLayout()->SetInsets(margin);
    body_->SetViewUIColor(B_PANEL_BACKGROUND_COLOR);
    layout->AddView(body_);
  }

  BGroupLayout* Content() const { return body_->GroupLayout(); }

  void Cover(BWindow* under, const Color& ground) {
    over_ = under->Frame();
    body_->SetViewColor(ground(body_));
    SetLook(B_NO_BORDER_WINDOW_LOOK);
    SetFeel(B_FLOATING_SUBSET_WINDOW_FEEL);
    SetWorkspaces(under->Workspaces());
    AddToSubset(under);
  }

  void Present() {
    if (auto query = find_view<Query>(body_)) {
      query->MakeFocus(true);
      query->SelectAll();
    }
    BRect screen = BScreen(this).Frame();
    Fit();
    if (!over_.IsValid())
      MoveTo(screen.left + roundf((screen.Width() - Frame().Width()) / 2),
             screen.top + roundf(screen.Height() * top_));
    if (IsHidden()) {
      body_->Capture(Frame());
      Show();
    }
    Activate(true);
  }

  void Dismiss() {
    if (!IsHidden()) Hide();
  }

  void Fit() {
    if (!over_.IsValid()) return ResizeToPreferred();
    MoveTo(over_.LeftTop());
    ResizeTo(over_.Width(), over_.Height());
  }

  void WindowActivated(bool active) override {
    BWindow::WindowActivated(active);
    if (!active && !IsHidden()) push({kClose, id_, {}, false});
  }

  void WorkspaceActivated(int32 workspace, bool active) override {
    BWindow::WorkspaceActivated(workspace, active);
    if (body_->Rounded() && !IsHidden()) push({kClose, id_, {}, false});
  }

  bool QuitRequested() override {
    push({kClose, id_, {}, false});
    return false;
  }

  void MessageReceived(BMessage* message) override {
    if (redraws_icons(this, message)) return;
    if (message->what == kEvent)
      report(message);
    else
      BWindow::MessageReceived(message);
  }

 private:
  static filter_result FilterKey(BMessage* message, BHandler**, BMessageFilter* filter) {
    Palette* palette = static_cast<Palette*>(filter->Looper());
    int32 modifiers = message->GetInt32("modifiers", 0);
    if (modifiers & (B_CONTROL_KEY | B_OPTION_KEY)) return B_DISPATCH_MESSAGE;
    bool command = (modifiers & B_COMMAND_KEY) != 0;
    int32 raw_char = message->GetInt32("raw_char", 0);
    Canvas* results = keyed_canvas(palette->body_);
    Query* query = find_view<Query>(palette->body_);
    if (!command && raw_char == B_ESCAPE) {
      if (held_escape(message)) return B_SKIP_MESSAGE;
      if (query != nullptr && query->TextLength() > 0) {
        query->SelectAll();
        query->Clear();
      } else
        push({kClose, palette->id_, {}, false});
      return B_SKIP_MESSAGE;
    }
    if (results == nullptr) return B_DISPATCH_MESSAGE;
    if (command && raw_char != B_ENTER && (raw_char < '1' || raw_char > '9'))
      return B_DISPATCH_MESSAGE;
    if (!command && raw_char != B_UP_ARROW && raw_char != B_DOWN_ARROW && raw_char != B_ENTER)
      return B_DISPATCH_MESSAGE;
    return results->Key(static_cast<char>(raw_char), command) ? B_SKIP_MESSAGE
                                                              : B_DISPATCH_MESSAGE;
  }

  int32 id_;
  float top_;
  BRect over_;
  RoundedPanel* body_;
};

bool keeps_keyboard(BWindow* window) { return dynamic_cast<Palette*>(window) != nullptr; }

class LiveQuery : public BLooper {
 public:
  LiveQuery(int32 id, std::vector<std::string> volumes, std::string predicate, int32 limit)
      : BLooper("live query"),
        id_(id),
        volumes_(std::move(volumes)),
        predicate_(std::move(predicate)),
        limit_(limit) {}

  enum { kFetch = 'gqfe' };

  void Close() {
    closed_ = true;
    PostMessage(B_QUIT_REQUESTED);
  }

  void MessageReceived(BMessage* message) override {
    switch (message->what) {
      case kFetch:
        Fetch();
        break;
      case B_QUERY_UPDATE:
        Update(message);
        break;
      case B_PACKAGE_UPDATE:
        for (dev_t device : packaged_) Ask(device);
        Report();
        break;
      default:
        BLooper::MessageReceived(message);
    }
  }

 private:
  bool QuitRequested() override {
    if (!packaged_.empty()) BPackageKit::BPackageRoster().StopWatching(BMessenger(this));
    return BLooper::QuitRequested();
  }

  void Fetch() {
    std::set<dev_t> devices;
    for (const std::string& path : volumes_) {
      struct stat st;
      if (stat(path.c_str(), &st) == 0) devices.insert(st.st_dev);
    }
    for (dev_t device : devices) {
      fs_info info;
      if (fs_stat_dev(device, &info) == B_OK && strcmp(info.fsh_name, "packagefs") == 0)
        packaged_.insert(device);
    }
    if (!packaged_.empty())
      BPackageKit::BPackageRoster().StartWatching(
          BMessenger(this), BPackageKit::B_WATCH_PACKAGE_INSTALLATION_LOCATIONS);
    for (dev_t device : devices) Ask(device);
    Report();
  }

  void Ask(dev_t device) {
    for (auto it = paths_.begin(); it != paths_.end();)
      it = it->first.device == device ? paths_.erase(it) : std::next(it);
    queries_.erase(device);
    BVolume volume(device);
    if (volume.InitCheck() != B_OK || !volume.KnowsQuery()) return;
    std::unique_ptr<BQuery> query(new BQuery());
    query->SetVolume(&volume);
    if (query->SetPredicate(predicate_.c_str()) != B_OK ||
        query->SetTarget(BMessenger(this)) != B_OK || query->Fetch() != B_OK)
      return;
    entry_ref ref;
    while (!closed_ && static_cast<int32>(paths_.size()) < limit_ &&
           query->GetNextRef(&ref) == B_OK)
      Add(ref);
    queries_[device] = std::move(query);
  }

  void Update(BMessage* message) {
    int32 opcode = message->GetInt32("opcode", -1);
    dev_t device = message->GetInt32("device", -1);
    ino_t node = message->GetInt64("node", -1);
    if (opcode == B_ENTRY_CREATED) {
      if (static_cast<int32>(paths_.size()) >= limit_) return;
      entry_ref ref(device, message->GetInt64("directory", -1), message->GetString("name", ""));
      Add(ref);
    } else if (opcode == B_ENTRY_REMOVED) {
      paths_.erase(node_ref(device, node));
    } else {
      return;
    }
    Report();
  }

  void Add(const entry_ref& ref) {
    BEntry entry(&ref);
    BPath path;
    node_ref node;
    if (entry.GetPath(&path) == B_OK && entry.GetNodeRef(&node) == B_OK)
      paths_[node] = path.Path();
  }

  void Report() {
    if (closed_) return;
    Event event{kChosen, id_, {}, false};
    for (const auto& entry : paths_) event.files.push_back(entry.second);
    push(std::move(event));
  }

  int32 id_;
  std::vector<std::string> volumes_;
  std::string predicate_;
  int32 limit_;
  std::atomic<bool> closed_{false};
  std::set<dev_t> packaged_;
  std::map<dev_t, std::unique_ptr<BQuery>> queries_;
  std::map<node_ref, std::string> paths_;
};

std::unordered_map<int32, LiveQuery*> queries;

class Tabs : public BTabView {
 public:
  explicit Tabs(int32 id) : BTabView("tabs", B_WIDTH_FROM_LABEL), id_(id) {}

  void Select(int32 index) override {
    BTabView::Select(index);
    if (!quiet_) {
      Event event{kSelect, id_, {}, false};
      event.index = index;
      push(event);
    }
  }

  void SelectQuietly(int32 index) {
    if (index == Selection() || index < 0 || index >= CountTabs()) return;
    quiet_ = true;
    Select(index);
    quiet_ = false;
  }

 private:
  int32 id_;
  bool quiet_ = false;
};

const uint8 kArrowBack[] = {
    0x6e, 0x63, 0x69, 0x66, 0x03, 0x04, 0x00, 0x66, 0x03, 0x00, 0x59, 0x00, 0x02, 0x00, 0x06, 0x02,
    0x00, 0x00, 0x00, 0x3c, 0x60, 0x00, 0xc0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x4c, 0x00, 0x00, 0x48,
    0xa0, 0x00, 0x00, 0x80, 0xff, 0x80, 0xff, 0x00, 0xb3, 0x00, 0x01, 0x0a, 0x07, 0x22, 0x35, 0x36,
    0x22, 0x36, 0x2c, 0x48, 0x2c, 0x48, 0x3e, 0x36, 0x3e, 0x36, 0x48, 0x03, 0x0a, 0x00, 0x01, 0x00,
    0x12, 0x40, 0xa3, 0x2d, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0xa3, 0x24, 0x44, 0xce, 0xa0,
    0x44, 0xd0, 0x4b, 0x01, 0x17, 0x83, 0x22, 0x04, 0x0a, 0x01, 0x01, 0x00, 0x12, 0x40, 0xa3, 0x2d,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0xa3, 0x24, 0x42, 0xfa, 0x12, 0x42, 0xfd, 0x72, 0x01,
    0x17, 0x83, 0x22, 0x04, 0x0a, 0x02, 0x01, 0x00, 0x02, 0x40, 0xa3, 0x2d, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x40, 0xa3, 0x24, 0x42, 0xfa, 0x12, 0x42, 0xfd, 0x72,
};
const uint8 kArrowForward[] = {
    0x6e, 0x63, 0x69, 0x66, 0x03, 0x04, 0x00, 0x66, 0x03, 0x00, 0x59, 0x00, 0x02, 0x00, 0x06, 0x02,
    0x00, 0x00, 0x00, 0x3c, 0x60, 0x00, 0xc0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x4c, 0x00, 0x00, 0x48,
    0xa0, 0x00, 0x00, 0x80, 0xff, 0x80, 0xff, 0x00, 0xb3, 0x00, 0x01, 0x0a, 0x07, 0x48, 0x35, 0x34,
    0x48, 0x34, 0x3e, 0x22, 0x3e, 0x22, 0x2c, 0x34, 0x2c, 0x34, 0x22, 0x03, 0x0a, 0x00, 0x01, 0x00,
    0x12, 0x40, 0xa3, 0x2d, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0xa3, 0x24, 0x44, 0xd1, 0x96,
    0x44, 0xd0, 0x4b, 0x01, 0x17, 0x83, 0x22, 0x04, 0x0a, 0x01, 0x01, 0x00, 0x12, 0x40, 0xa3, 0x2d,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0xa3, 0x24, 0x42, 0xff, 0xff, 0x42, 0xfd, 0x72, 0x01,
    0x17, 0x83, 0x22, 0x04, 0x0a, 0x02, 0x01, 0x00, 0x02, 0x40, 0xa3, 0x2d, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x40, 0xa3, 0x24, 0x42, 0xff, 0xff, 0x42, 0xfd, 0x72,
};
const uint8 kArrowUp[] = {
    0x6e, 0x63, 0x69, 0x66, 0x03, 0x04, 0x00, 0x66, 0x03, 0xbb, 0x52, 0x05, 0x02, 0x00, 0x06, 0x02,
    0x00, 0x00, 0x00, 0x3c, 0x60, 0x00, 0xc0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x4c, 0x00, 0x00, 0x48,
    0xa0, 0x00, 0x00, 0xff, 0xd2, 0x7c, 0xff, 0xd5, 0x8e, 0x05, 0x01, 0x0a, 0x07, 0x35, 0x22, 0x48,
    0x36, 0x3e, 0x36, 0x3e, 0x48, 0x2c, 0x48, 0x2c, 0x36, 0x22, 0x36, 0x03, 0x0a, 0x00, 0x01, 0x00,
    0x12, 0x40, 0xa3, 0x24, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0xa3, 0x2d, 0x44, 0xd0, 0x4b,
    0x44, 0xce, 0xa0, 0x01, 0x17, 0x83, 0x22, 0x04, 0x0a, 0x01, 0x01, 0x00, 0x12, 0x40, 0xa3, 0x24,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0xa3, 0x2d, 0x42, 0xfd, 0x72, 0x42, 0xfa, 0x12, 0x01,
    0x17, 0x83, 0x22, 0x04, 0x0a, 0x02, 0x01, 0x00, 0x02, 0x40, 0xa3, 0x24, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x40, 0xa3, 0x2d, 0x42, 0xfd, 0x72, 0x42, 0xfa, 0x12,
};

class Toolbar : public GroupView {
 public:
  Toolbar() : GroupView(B_HORIZONTAL, roundf(be_plain_font->Size() * 0.5f)) {
    GroupLayout()->SetInsets(0, 0, B_USE_HALF_ITEM_INSETS, 1);
    SetFlags(Flags() | B_WILL_DRAW | B_FULL_UPDATE_ON_RESIZE);
  }

  void Draw(BRect update) override {
    BRect bounds = Bounds();
    rgb_color base = LowColor();
    be_control_look->DrawBorder(this, bounds, update, base, B_PLAIN_BORDER, 0,
                                BControlLook::B_BOTTOM_BORDER);
    BGroupView::Draw(bounds & update);
  }
};

class FittedChoice : public BMenuField {
 public:
  FittedChoice() : BMenuField("choice", nullptr, new BPopUpMenu("")) {}

  BSize MinSize() override {
    BSize size = BMenuField::MinSize();
    if (ExplicitMinSize().width == B_SIZE_UNSET) size.width += Spare();
    return size;
  }

  BSize PreferredSize() override {
    BSize size = BMenuField::PreferredSize();
    if (ExplicitPreferredSize().width == B_SIZE_UNSET) size.width += Spare();
    return size;
  }

  BSize MaxSize() override {
    BSize size = BMenuField::MaxSize();
    if (ExplicitMaxSize().width == B_SIZE_UNSET) size.width = MinSize().width;
    return size;
  }

 private:
  float Spare() const {
    auto wide = [this](BMenuItem* item) { return ceilf(MenuBar()->StringWidth(item->Label())); };
    float shown = wide(MenuBar()->ItemAt(0)), widest = shown;
    for (int32 i = 0; i < Menu()->CountItems(); i++)
      widest = std::max(widest, wide(Menu()->ItemAt(i)));
    return widest - shown;
  }
};

class Form : public BGridView {
 public:
  Form() {
    SetLayout(new Held<Unbound<BGridLayout>>(be_control_look->DefaultLabelSpacing(),
                                    be_control_look->DefaultItemSpacing() / 2));
  }

  void AttachedToWindow() override {
    BGridView::AttachedToWindow();
    adopt_background(this);
  }

  void Add(BView* label, BView* field, bool top) {
    BGridLayout* layout = GridLayout();
    int32 row = layout->CountRows();
    own_align(label, B_ALIGN_RIGHT, top ? B_ALIGN_TOP : B_ALIGN_MIDDLE);
    own_align(field, B_ALIGN_LEFT, B_ALIGN_MIDDLE);
    layout->AddView(label, 0, row);
    layout->AddView(field, 1, row);
    layout->SetColumnWeight(0, 0);
    layout->SetColumnWeight(1, 1);
  }
};

class ToolButton : public BButton {
 public:
  ToolButton(int32 id, int32 arrow) : BButton(nullptr, nullptr, event_message(id, kClick)) {
    SetFlat(true);
    const uint8* data = kArrowBack;
    size_t size = sizeof(kArrowBack);
    if (arrow == 1) {
      data = kArrowForward;
      size = sizeof(kArrowForward);
    } else if (arrow == 2) {
      data = kArrowUp;
      size = sizeof(kArrowUp);
    }
    BBitmap icon(BRect(BPoint(0, 0), be_control_look->ComposeIconSize(20)), B_RGBA32);
    if (BIconUtils::GetVectorIcon(data, size, &icon) == B_OK) SetIcon(&icon);
  }

  void MouseMoved(BPoint where, uint32 transit, const BMessage* message) override {
    bool over = transit == B_ENTERED_VIEW || transit == B_INSIDE_VIEW;
    if (over != over_) {
      over_ = over;
      Invalidate();
    }
    BButton::MouseMoved(where, transit, message);
  }

  void Draw(BRect update) override {
    BRect rect = Bounds();
    rgb_color base = shade(this, B_CONTROL_BACKGROUND_COLOR);
    rgb_color text = shade(this, B_CONTROL_TEXT_COLOR);
    uint32 flags = be_control_look->Flags(this);
    if (!IsTracking()) flags |= BControlLook::B_FLAT;
    if (over_ && IsEnabled()) flags |= BControlLook::B_HOVER;
    be_control_look->DrawButtonFrame(this, rect, update, base,
                                     shade(this, B_PANEL_BACKGROUND_COLOR), flags);
    be_control_look->DrawButtonBackground(this, rect, update, base, flags);
    const BBitmap* icon =
        IconBitmap(B_INACTIVE_ICON_BITMAP | (IsEnabled() ? 0 : B_DISABLED_ICON_BITMAP));
    be_control_look->DrawLabel(this, Label(), icon, rect, update, base, flags,
                               BAlignment(B_ALIGN_CENTER, B_ALIGN_MIDDLE), &text);
  }

 private:
  bool over_ = false;
};

class MenuButton : public BMenuBar {
 public:
  MenuButton() : BMenuBar("program menu", B_ITEMS_IN_ROW, false) {
    SetBorder(B_BORDER_CONTENTS);
    SetItemMargins(0, 0, 0, 0);
    ToolButton like(0, 0);
    size_ = like.PreferredSize();
    SetExplicitSize(size_);
  }

  void AttachedToWindow() override {
    BMenuBar::AttachedToWindow();
    adopt_background(this);
    auto window = dynamic_cast<::Window*>(Window());
    if (window == nullptr) return;
    lines_ = static_cast<Lines*>(
        window->TakeProgram([this](BMenu* menu) { return new Lines(menu, size_); }));
    if (lines_ == nullptr) return;
    AddItem(lines_);
    window->SetKeyMenuBar(this);
  }

  void DetachedFromWindow() override {
    if (auto window = dynamic_cast<::Window*>(Window()); window != nullptr && lines_ != nullptr) {
      RemoveItem(lines_);
      window->KeepProgram(lines_);
      lines_ = nullptr;
    }
    BMenuBar::DetachedFromWindow();
  }

  void MouseMoved(BPoint where, uint32 transit, const BMessage* message) override {
    bool over = transit == B_ENTERED_VIEW || transit == B_INSIDE_VIEW;
    if (over != over_) {
      over_ = over;
      Invalidate();
    }
    BMenuBar::MouseMoved(where, transit, message);
  }

  void Draw(BRect update) override {
    BMenuBar::Draw(update);
    BRect rect = Bounds();
    bool open = lines_ != nullptr && lines_->Open();
    rgb_color ground = shade(this, B_PANEL_BACKGROUND_COLOR);
    rgb_color base = shade(this, B_CONTROL_BACKGROUND_COLOR);
    uint32 flags = open ? BControlLook::B_ACTIVATED : BControlLook::B_FLAT;
    if (over_) flags |= BControlLook::B_HOVER;
    SetHighColor(ground);
    FillRect(rect);
    be_control_look->DrawButtonFrame(this, rect, rect, base, ground, flags);
    be_control_look->DrawButtonBackground(this, rect, rect, base, flags);
    float em = be_plain_font->Size();
    float wide = roundf(em * 7 / 6), thick = std::max(1.0f, roundf(em / 6));
    float apart = roundf(em * 5 / 12);
    float left = roundf((Bounds().Width() - wide) / 2);
    float top = roundf((Bounds().Height() + 1 - 2 * apart - thick) / 2);
    SetHighColor(shade(this, B_PANEL_TEXT_COLOR));
    for (int line = 0; line < 3; line++)
      FillRect(BRect(left, top + line * apart, left + wide - 1, top + line * apart + thick - 1));
  }

 private:
  class Lines : public BMenuItem {
   public:
    Lines(BMenu* menu, BSize size) : BMenuItem(menu), size_(size) {}
    void GetContentSize(float* width, float* height) override {
      *width = size_.Width();
      *height = size_.Height();
    }
    bool Open() const { return IsSelected(); }
    void Draw() override {}
    void Highlight(bool) override { Menu()->Invalidate(); }

   private:
    BSize size_;
  };

  BSize size_;
  Lines* lines_ = nullptr;
  bool over_ = false;
};

class Details : public BGridView {
 public:
  Details(float width, float least_names) : least_names_(least_names) {
    float em = be_plain_font->Size();
    SetLayout(new Held<Unbound<BGridLayout>>(em, roundf(em * 0.5f)));
    BSize size(width * em, B_SIZE_UNSET);
    own_size(this, size, kUnset, size);
    own_align(this, B_ALIGN_RIGHT, B_ALIGN_TOP);
    GridLayout()->SetColumnWeight(0, 0);
    GridLayout()->SetColumnWeight(1, 1);
  }

  void AttachedToWindow() override {
    BGridView::AttachedToWindow();
    adopt_background(this);
  }

  void Add(Label* name, BView* value) {
    float em = be_plain_font->Size();
    auto text = dynamic_cast<BTextView*>(value);
    name->Mute();
    own_align(name, B_ALIGN_LEFT, text != nullptr ? B_ALIGN_TOP : B_ALIGN_MIDDLE);
    if (text == nullptr) own_align(value, B_ALIGN_LEFT, B_ALIGN_MIDDLE);
    names_ = std::max({names_, least_names_ * em, name->StringWidth(name->Text())});
    GridLayout()->SetMinColumnWidth(0, names_);
    rows_.push_back({name, value});
    if (text != nullptr) Reveal(rows_.back());
    Arrange();
  }

  void Follow(BTextView* value) {
    for (const Line& line : rows_)
      if (line.value == value && Reveal(line)) return Arrange();
  }

 private:
  struct Line {
    BView *name, *value;
  };

  static bool Reveal(const Line& line) {
    auto text = dynamic_cast<BTextView*>(line.value);
    bool known = text == nullptr || text->TextLength() > 0;
    if (known != line.value->IsHidden(line.value)) return false;
    for (BView* view : {line.name, line.value}) known ? view->Show() : view->Hide();
    return true;
  }

  void Arrange() {
    BGridLayout* layout = GridLayout();
    for (const Line& line : rows_)
      for (BView* view : {line.name, line.value}) layout->RemoveView(view);
    int32 row = 0;
    for (bool hidden : {false, true})
      for (const Line& line : rows_) {
        if (line.value->IsHidden(line.value) != hidden) continue;
        layout->AddView(line.name, 0, row);
        layout->AddView(line.value, 1, row);
        row++;
      }
  }

  float least_names_, names_ = 0;
  std::vector<Line> rows_;
};

class Paragraph : public BTextView, public Placed {
 public:
  enum Selection { kUsual, kAlways, kNever };

  explicit Paragraph(int32 selection) : BTextView("paragraph"), selection_(selection) {
    SetStylable(true);
    MakeEditable(false);
    SetWordWrap(true);
    SetInsets(0, 0, 0, 0);
    own_size(this, kUnset, kUnset, BSize(B_SIZE_UNLIMITED, B_SIZE_UNSET));
  }

  void AttachedToWindow() override {
    BTextView::AttachedToWindow();
    adopt_background(this);
    MakeSelectable(selection_ == kAlways || (selection_ == kUsual && !shows_backdrop(this)));
    Light(false);
  }

  void MouseDown(BPoint where) override {
    if (IsSelectable())
      BTextView::MouseDown(where);
    else
      pass_click(this, where);
  }

  void Light(bool on) {
    lit_ = on;
    rgb_color text = HighColor();
    SetFontAndColor(be_plain_font, B_FONT_ALL, &text);
    Restyle();
  }

  void SetSpans(int32 size, const std::vector<Op::Span>& spans) {
    size_ = size;
    spans_ = spans;
    Restyle();
  }

  void Restyle() {
    if (spans_.empty() || size_ != TextLength() || Window() == nullptr) return;
    for (const Op::Span& span : spans_) {
      BFont font = TextArea::Font(span);
      rgb_color color =
          lit_ ? ui_color(B_LIST_SELECTED_ITEM_TEXT_COLOR) : TextArea::Color(span);
      SetFontAndColor(span.from, span.upto, &font, B_FONT_ALL, &color);
    }
    InvalidateLayout();
  }

  void Draw(BRect update) override {
    if (!shows_backdrop(this)) return BTextView::Draw(update);
    SetDrawingMode(B_OP_OVER);
    for (int32 line = 0; line < CountLines(); line++) {
      int32 from = OffsetAt(line);
      int32 upto = line + 1 < CountLines() ? OffsetAt(line + 1) : TextLength();
      while (upto > from && ByteAt(upto - 1) == '\n') upto--;
      if (upto <= from) continue;
      text_run_array* runs = RunArray(from, upto);
      if (runs == nullptr) continue;
      float ascent = 0;
      for (int32 r = 0; r < runs->count; r++) {
        font_height each;
        runs->runs[r].font.GetHeight(&each);
        ascent = std::max(ascent, each.ascent);
      }
      for (int32 r = 0; r < runs->count; r++) {
        int32 start = from + runs->runs[r].offset;
        int32 end = r + 1 < runs->count ? from + runs->runs[r + 1].offset : upto;
        if (end <= start) continue;
        SetFont(&runs->runs[r].font);
        SetHighColor(runs->runs[r].color);
        DrawString(Text() + start, end - start, PointAt(start) + BPoint(0, ceilf(ascent)));
      }
      FreeRunArray(runs);
    }
    int32 from, upto;
    GetSelection(&from, &upto);
    if (IsSelectable() && from < upto) {
      BRegion selected;
      GetTextRegion(from, upto, &selected);
      SetDrawingMode(B_OP_INVERT);
      FillRegion(&selected, B_SOLID_HIGH);
    }
    SetDrawingMode(B_OP_COPY);
  }

  BAlignment Placing() override { return BTextView::LayoutAlignment(); }

  BAlignment LayoutAlignment() override { return uncentred(Placing()); }

  void DoLayout() override {
    float most = MaxSize().width, over = Bounds().Width() - most;
    if (Placing().horizontal == B_ALIGN_HORIZONTAL_CENTER && over > 0) {
      MoveBy(floorf(over / 2), 0);
      ResizeTo(most, Bounds().Height());
    }
    BTextView::DoLayout();
  }

  void GetHeightForWidth(float width, float* min, float* max, float* preferred) override {
    float lo, hi, pref;
    BTextView::GetHeightForWidth(held_width(Placing(), width, MaxSize().width), &lo, &hi, &pref);
    if (min != nullptr) *min = lo;
    if (max != nullptr) *max = pref;
    if (preferred != nullptr) *preferred = pref;
  }

 private:
  int32 selection_;
  int32 size_ = -1;
  std::vector<Op::Span> spans_;
  bool lit_ = false;
};

bool is_paragraph(BView* view) { return dynamic_cast<Paragraph*>(view) != nullptr; }

void light_paragraph(BView* view, bool on) { static_cast<Paragraph*>(view)->Light(on); }

class Glue : public BView {
 public:
  Glue() : BView(nullptr, 0) {
    own_size(this, BSize(0, 0), BSize(0, 0), BSize(B_SIZE_UNLIMITED, B_SIZE_UNLIMITED));
  }

  void AttachedToWindow() override {
    BView::AttachedToWindow();
    adopt_background(this);
  }
};

constexpr float kGlueWeight = 0.0001f;

class PagesLayout : public BCardLayout {
 public:
  BSize BaseMinSize() override {
    BSize least(0, 0);
    for (int32 i = 0; i < CountItems(); i++) {
      BSize size = ItemAt(i)->MinSize();
      least.width = std::max(least.width, size.width);
      least.height = std::max(least.height, size.height);
    }
    return least;
  }

  BSize BaseMaxSize() override {
    BSize most(0, 0);
    bool wide = false, tall = false;
    for (int32 i = 0; i < CountItems(); i++) {
      BSize size = ItemAt(i)->MaxSize();
      if (size.width < B_SIZE_UNLIMITED) {
        most.width = std::max(most.width, size.width);
        wide = true;
      }
      if (size.height < B_SIZE_UNLIMITED) {
        most.height = std::max(most.height, size.height);
        tall = true;
      }
    }
    BSize least = BaseMinSize();
    return BSize(wide ? std::max(most.width, least.width) : B_SIZE_UNLIMITED,
                 tall ? std::max(most.height, least.height) : B_SIZE_UNLIMITED);
  }

  BSize BasePreferredSize() override {
    BSize least = BaseMinSize(), most = BaseMaxSize(), preferred = least;
    for (int32 i = 0; i < CountItems(); i++) {
      BSize size = ItemAt(i)->PreferredSize();
      preferred.width = std::max(preferred.width, size.width);
      preferred.height = std::max(preferred.height, size.height);
    }
    return BSize(std::min(preferred.width, most.width), std::min(preferred.height, most.height));
  }

  void DoLayout() override {
    if (BLayoutItem* item = VisibleItem()) item->SetFrame(LayoutArea());
  }
};

class Pages : public BView {
 public:
  Pages() : BView(nullptr, 0), layout_(new PagesLayout()) { SetLayout(layout_); }

  BCardLayout* CardLayout() const { return layout_; }

  void AttachedToWindow() override {
    BView::AttachedToWindow();
    adopt_background(this);
  }

 private:
  PagesLayout* layout_;
};

BFont font_of(int32 font) {
  switch (font) {
    case 1:
      return BFont(be_bold_font);
    case 2:
      return BFont(be_fixed_font);
    case 3: {
      BFont heading(be_bold_font);
      heading.SetSize(be_bold_font->Size() * 1.2f);
      return heading;
    }
    case 4: {
      BFont title(be_bold_font);
      title.SetSize(be_bold_font->Size() * 1.8f);
      return title;
    }
    default:
      return BFont(be_plain_font);
  }
}

alignment alignment_of(int32 a) {
  switch (a) {
    case 1:
      return B_ALIGN_CENTER;
    case 2:
      return B_ALIGN_RIGHT;
    default:
      return B_ALIGN_LEFT;
  }
}

float spacing_of(value v) {
  if (Is_block(v)) return roundf(Double_val(Field(v, 0)) * be_plain_font->Size());
  static const float kSpacings[] = {B_USE_DEFAULT_SPACING, B_USE_SMALL_SPACING,
                                    B_USE_HALF_ITEM_SPACING, 0, B_USE_WINDOW_SPACING};
  return kSpacings[Int_val(v)];
}

// A signal, as of a program it started that has ended, ends a wait early.
void wait_for_the_end(thread_id thread) {
  status_t exit_value;
  while (wait_for_thread(thread, &exit_value) == B_INTERRUPTED) {
  }
}

int32 app_main(void*) {
  App* app = new App(app_signature.c_str(), &app_status);
  if (app_status != B_OK) {
    delete app;
    release_sem(app_ready);
    return 1;
  }
  release_sem(app_ready);
  app->Run();
  delete app;
  return 0;
}

void keep(int32 id, BView* view) {
  views[id] = view;
  ids[view] = id;
}

void forget_menu(BMenu* menu);

void forget(BView* view) {
  sizings.erase(view);
  if (auto bar = dynamic_cast<BMenuBar*>(view)) forget_menu(bar);
  for (int32 i = 0; i < view->CountChildren(); i++) forget(view->ChildAt(i));
  if (auto tabs = dynamic_cast<BTabView*>(view))
    for (int32 i = 0; i < tabs->CountTabs(); i++)
      if (BView* page = tabs->TabAt(i)->View()) forget(page);
  auto found = ids.find(view);
  if (found == ids.end()) return;
  views.erase(found->second);
  layouts.erase(found->second);
  ids.erase(found);
}

void forget_menu(BMenu* menu) {
  for (int32 i = 0; i < menu->CountItems(); i++) {
    BMenuItem* item = menu->ItemAt(i);
    if (BMenu* submenu = item->Submenu()) forget_menu(submenu);
    for (auto it = menu_items.begin(); it != menu_items.end();)
      it = it->second == item ? menu_items.erase(it) : std::next(it);
  }
  for (auto it = menus.begin(); it != menus.end();)
    it = it->second == menu ? menus.erase(it) : std::next(it);
}

BView* view_of(int32 id) {
  auto found = views.find(id);
  return found == views.end() ? nullptr : found->second;
}

TextArea* text_area_of(int32 id) { return dynamic_cast<TextArea*>(scroll_target(view_of(id))); }

SideList* side_list_of(int32 id) {
  if (auto pane = dynamic_cast<SidePane*>(view_of(id))) return pane->List();
  return dynamic_cast<SideList*>(scroll_target(view_of(id)));
}

void frame(BView* view, const Op& op) {
  float em = be_plain_font->Size();
  auto length = [em](float ems) {
    if (ems < 0) return B_SIZE_UNSET + 0.0f;
    return std::isinf(ems) ? B_SIZE_UNLIMITED + 0.0f : roundf(ems * em) - 1;
  };
  static const alignment kAcross[] = {B_ALIGN_HORIZONTAL_UNSET, B_ALIGN_LEFT, B_ALIGN_CENTER,
                                      B_ALIGN_RIGHT};
  static const vertical_alignment kDown[] = {B_ALIGN_VERTICAL_UNSET, B_ALIGN_TOP, B_ALIGN_MIDDLE,
                                             B_ALIGN_BOTTOM};
  Sizings& kept = sizings[view];
  kept.framed = true;
  kept.wanted.least = BSize(length(op.place[0]), length(op.place[2]));
  kept.wanted.most = BSize(length(op.place[1]), length(op.place[3]));
  kept.wanted.align = BAlignment(kAcross[op.index], kDown[op.child]);
  apply_size(view);
}

std::vector<BView*> retired;

void retire(BView* view) {
  view->RemoveSelf();
  retired.push_back(view);
}

void retire_choices(BView* view) {
  for (int32 i = view->CountChildren() - 1; i >= 0; i--) {
    BView* child = view->ChildAt(i);
    if (dynamic_cast<BMenuField*>(child) != nullptr)
      retire(child);
    else
      retire_choices(child);
  }
}

void close_window(BWindow* window) {
  for (int32 i = 0; i < window->CountChildren(); i++) retire_choices(window->ChildAt(i));
  window->Quit();
}

void delete_retired() {
  std::vector<BView*> gone;
  gone.swap(retired);
  for (BView* view : gone) delete view;
}

void fit(BView* view) {
  if (auto group = dynamic_cast<Group*>(view)) group->Fit();
}

BWindow* window_of(int32 id) {
  std::lock_guard<std::mutex> guard(shared);
  auto found = windows.find(id);
  return found == windows.end() ? nullptr : found->second;
}

BPoint point_of(value v) { return BPoint(Double_flat_field(v, 0), Double_flat_field(v, 1)); }

rgb_color rgb_of(value v) {
  int packed = Int_val(v);
  return make_color((packed >> 16) & 0xff, (packed >> 8) & 0xff, packed & 0xff);
}

Color color_of(value v) {
  if (Is_long(v)) {
    if (Int_val(v) == 0)
      return behind;
    static const color_which kColors[] = {
        B_PANEL_BACKGROUND_COLOR,    B_PANEL_TEXT_COLOR,         B_DOCUMENT_BACKGROUND_COLOR,
        B_DOCUMENT_TEXT_COLOR,       B_LINK_TEXT_COLOR,          B_LIST_SELECTED_BACKGROUND_COLOR,
        B_LIST_SELECTED_ITEM_TEXT_COLOR, B_CONTROL_HIGHLIGHT_COLOR,
    };
    color_which which = kColors[Int_val(v)];
    return [which](const BView* view) { return shade(view, which); };
  }
  if (Tag_val(v) == 0) {
    rgb_color color = rgb_of(Field(v, 0));
    return [color](const BView*) { return color; };
  }
  if (Tag_val(v) == 2) {
    Color ground = color_of(Field(v, 0));
    return [ground](const BView* view) {
      return ground(view).IsLight() ? make_color(0, 0, 0) : make_color(255, 255, 255);
    };
  }
  if (Tag_val(v) == 3) {
    Color whole = color_of(Field(v, 0));
    uint8 alpha = static_cast<uint8>(std::clamp(Double_val(Field(v, 1)), 0.0, 1.0) * 255);
    return [whole, alpha](const BView* view) {
      rgb_color color = whole(view);
      color.alpha = alpha;
      return color;
    };
  }
  Color one = color_of(Field(v, 0)), other = color_of(Field(v, 1));
  uint8 part = static_cast<uint8>(std::clamp(Double_val(Field(v, 2)), 0.0, 1.0) * 255);
  return [one, other, part](const BView* view) {
    return mix_color(one(view), other(view), part);
  };
}

BRect rect_of(value v) {
  return BRect(Double_flat_field(v, 0), Double_flat_field(v, 1), Double_flat_field(v, 2) - 1,
               Double_flat_field(v, 3) - 1);
}

std::shared_ptr<BShape> path_of(value v) {
  auto path = std::make_shared<BShape>();
  for (value l = v; l != Val_emptylist; l = Field(l, 1)) {
    value step = Field(l, 0);
    if (Is_long(step)) {
      path->Close();
    } else if (Tag_val(step) == 0) {
      path->MoveTo(point_of(Field(step, 0)));
    } else if (Tag_val(step) == 1) {
      path->LineTo(point_of(Field(step, 0)));
    } else {
      BPoint curve[3];
      for (int i = 0; i < 3; i++) curve[i] = point_of(Field(step, i));
      path->BezierTo(curve);
    }
  }
  return path;
}

std::shared_ptr<std::string> spare_pixels() {
  static std::vector<std::shared_ptr<std::string>> buffers;
  for (auto& buffer : buffers)
    if (buffer.use_count() == 1) return buffer;
  return buffers.emplace_back(std::make_shared<std::string>());
}

Shape shape_of(value v) {
  Shape shape;
  switch (Tag_val(v)) {
    case 0:
      shape.kind = Shape::kFill;
      shape.color = color_of(Field(v, 0));
      shape.path = path_of(Field(v, 1));
      break;
    case 1:
      shape.kind = Shape::kStroke;
      shape.color = color_of(Field(v, 0));
      shape.width = Double_val(Field(v, 1));
      shape.round = Int_val(Field(v, 2)) == 1;
      shape.path = path_of(Field(v, 3));
      break;
    case 2: {
      value text = Field(v, 0);
      shape.kind = Shape::kText;
      shape.text = String_val(Field(text, 0));
      shape.at = point_of(Field(text, 1));
      shape.align = Int_val(Field(text, 2));
      shape.color = color_of(Field(text, 3));
      shape.size = Double_val(Field(text, 4));
      shape.bold = Bool_val(Field(text, 5));
      if (Is_block(Field(text, 6))) shape.within = Double_val(Field(Field(text, 6), 0));
      shape.cut_middle = Int_val(Field(text, 7)) == 1;
      shape.face = Int_val(Field(text, 8));
      shape.angle = Double_val(Field(text, 9));
      break;
    }
    case 3:
      shape.kind = Shape::kField;
      shape.color = color_of(Field(v, 0));
      shape.frame = rect_of(Field(v, 1));
      shape.focused = Bool_val(Field(v, 2));
      shape.enabled = Bool_val(Field(v, 3));
      break;
    case 4:
      shape.kind = Shape::kButton;
      shape.frame = rect_of(Field(v, 0));
      shape.pressed = Bool_val(Field(v, 1));
      shape.borders = BControlLook::B_TOP_BORDER | BControlLook::B_BOTTOM_BORDER |
                      (Bool_val(Field(v, 2)) ? BControlLook::B_LEFT_BORDER : 0) |
                      (Bool_val(Field(v, 3)) ? BControlLook::B_RIGHT_BORDER : 0);
      break;
    case 5: {
      value picture = Field(v, 0);
      shape.kind = Shape::kImage;
      shape.text = String_val(Field(picture, 0));
      shape.kept = Double_val(Field(picture, 1));
      shape.part = rect_of(Field(v, 1));
      shape.frame = rect_of(Field(v, 2));
      break;
    }
    case 6:
      shape.kind = Shape::kIcon;
      shape.icon = Tag_val(Field(v, 0));
      shape.text = String_val(Field(Field(v, 0), 0));
      shape.frame = rect_of(Field(v, 1));
      break;
    case 8: {
      value picture = Field(v, 0);
      shape.kind = Shape::kPixels;
      shape.picture = Int_val(Field(picture, 0));
      shape.frame = rect_of(Field(v, 1));
      break;
    }
    case 9:
      shape.kind = Shape::kTabs;
      shape.frame = rect_of(Field(v, 0));
      for (value tabs = Field(v, 1); Is_block(tabs); tabs = Field(tabs, 1))
        shape.tabs.push_back(rect_of(Field(tabs, 0)));
      if (Is_block(Field(v, 2))) shape.front = Int_val(Field(Field(v, 2), 0));
      break;
    default:
      shape.kind = Shape::kGradient;
      shape.frame = rect_of(Field(v, 0));
      shape.at = point_of(Field(Field(v, 1), 0));
      shape.color = color_of(Field(Field(v, 1), 1));
      shape.to = point_of(Field(Field(v, 2), 0));
      shape.to_color = color_of(Field(Field(v, 2), 1));
  }
  if (shape.kind != Shape::kPixels) shape.print = fingerprint(v);
  return shape;
}

char key_byte(value key) {
  if (Is_long(key)) return kKeyBytes[Int_val(key)];
  if (Tag_val(key) == 0) return tolower(Int_val(Field(key, 0)));
  return key_byte(Field(key, 0));
}

Shortcut shortcut_of(value shortcut) {
  if (Is_long(shortcut)) return {B_ESCAPE, false, false};
  return {key_byte(Field(shortcut, 0)), true, Tag_val(shortcut) == 1};
}

Op decode(value v) {
  Op op{static_cast<int>(Tag_val(v)), Int_val(Field(v, 0)), 0, 0, 0, 0, false, 0, 0, 0, {}};
  switch (op.tag) {
    case kWindowSetTitle:
    case kButtonCreate:
    case kSetText:
      op.text = String_val(Field(v, 1));
      break;
    case kTextFieldCreate:
      op.text = String_val(Field(v, 1));
      op.flag = Bool_val(Field(v, 2));
      op.child = Bool_val(Field(v, 3));
      op.index = Is_block(Field(v, 4));
      if (op.index) {
        value search = Field(Field(v, 4), 0);
        op.label = String_val(Field(search, 0));
        op.sign = path_of(Field(search, 1));
      }
      break;
    case kSearchFieldCreate:
      op.text = String_val(Field(v, 1));
      op.width = Double_val(Field(v, 2));
      op.flag = Bool_val(Field(v, 3));
      op.child = Bool_val(Field(v, 4));
      op.from = Is_block(Field(v, 5)) ? Int_val(Field(Field(v, 5), 0)) : -1;
      op.upto = Is_block(Field(v, 6)) ? Int_val(Field(Field(v, 6), 0)) : -1;
      break;
    case kSetFrame:
      op.place[0] = Double_val(Field(v, 1));
      op.place[1] = Double_val(Field(v, 2));
      op.place[2] = Double_val(Field(v, 3));
      op.place[3] = Double_val(Field(v, 4));
      op.index = Int_val(Field(v, 5));
      op.child = Int_val(Field(v, 6));
      break;
    case kSetMargin:
      op.place[0] = spacing_of(Field(v, 1));
      op.place[1] = spacing_of(Field(v, 2));
      op.place[2] = spacing_of(Field(v, 3));
      op.place[3] = spacing_of(Field(v, 4));
      break;
    case kPopoverCreate:
      op.spacing = spacing_of(Field(v, 1));
      break;
    case kDropdownCreate:
      op.child = Int_val(Field(v, 1));
      op.width = Double_val(Field(v, 2));
      op.flag = Is_block(Field(v, 3));
      if (op.flag) op.colors.push_back(color_of(Field(Field(v, 3), 0)));
      op.height = Double_val(Field(v, 4));
      op.traits[0] = Bool_val(Field(v, 5));
      op.colors.push_back(color_of(Field(v, 6)));
      break;
    case kDropdownShow:
      op.flag = Bool_val(Field(v, 1));
      break;
    case kSetFieldColors:
      op.colors = {color_of(Field(v, 1)), color_of(Field(v, 2)), color_of(Field(v, 3))};
      break;
    case kChoiceCreate:
      op.flag = Bool_val(Field(v, 1));
      break;
    case kListCreate:
      op.flag = Bool_val(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      op.index = Bool_val(Field(v, 3));
      break;
    case kTextAreaCreate:
      op.flag = Bool_val(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      op.index = Bool_val(Field(v, 3));
      op.text = String_val(Field(v, 4));
      op.rows_shown = Int_val(Field(v, 5));
      op.width = Double_val(Field(v, 6));
      break;
    case kWrapCreate:
      op.spacing = spacing_of(Field(v, 1));
      break;
    case kSplitCreate:
      op.flag = Bool_val(Field(v, 1));
      for (value l = Field(v, 2); l != Val_emptylist; l = Field(l, 1))
        op.weights.push_back(Double_val(Field(l, 0)));
      break;
    case kTintedCreate:
      op.shades.push_back(rgb_of(Field(v, 1)));
      op.shades.push_back(rgb_of(Field(v, 2)));
      op.shades.push_back(rgb_of(Field(v, 3)));
      op.shades.push_back(rgb_of(Field(v, 4)));
      break;
    case kGroupCreate:
      op.flag = Bool_val(Field(v, 1));
      op.spacing = spacing_of(Field(v, 2));
      break;
    case kLabelCreate:
      op.font = Int_val(Field(v, 1));
      op.alignment = Int_val(Field(v, 2));
      op.flag = Bool_val(Field(v, 3));
      op.index = Bool_val(Field(v, 4));
      op.width = Is_block(Field(v, 5)) ? Double_val(Field(Field(v, 5), 0)) : 0;
      break;
    case kDetailsCreate:
      op.width = Double_val(Field(v, 1));
      op.height = Double_val(Field(v, 2));
      break;
    case kSetChecked:
    case kSetEnabled:
      op.flag = Bool_val(Field(v, 1));
      break;
    case kCheckboxCreate:
      op.text = String_val(Field(v, 1));
      break;
    case kSetPage:
      op.index = Int_val(Field(v, 1));
      break;
    case kItemCreate:
      op.flag = Bool_val(Field(v, 1));
      break;
    case kWindowCreate:
      op.spacing = spacing_of(Field(v, 1));
      op.index = Bool_val(Field(v, 2));
      op.flag = Bool_val(Field(v, 3));
      op.child = Bool_val(Field(v, 4));
      break;
    case kScrollCreate:
      op.flag = Bool_val(Field(v, 1));
      op.spacing = spacing_of(Field(v, 2));
      op.index = Bool_val(Field(v, 3));
      op.child = Bool_val(Field(v, 4));
      op.from = Bool_val(Field(v, 5));
      break;
    case kSetItems:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1)) {
        value item = Field(l, 0);
        if (Tag_val(item) == 0)
          op.items.push_back({true, 0, "", String_val(Field(item, 0))});
        else
          op.items.push_back({false, Int_val(Field(item, 0)), String_val(Field(item, 1)),
                              String_val(Field(item, 2))});
      }
      break;
    case kSeparatorCreate:
      op.text = String_val(Field(v, 1));
      break;
    case kTableCreate:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1)) {
        value column = Field(l, 0);
        op.columns.push_back(
            {String_val(Field(column, 0)), static_cast<float>(Double_val(Field(column, 1)))});
      }
      break;
    case kSetRows:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1)) {
        std::vector<std::string> cells;
        for (value c = Field(l, 0); c != Val_emptylist; c = Field(c, 1))
          cells.push_back(String_val(Field(c, 0)));
        op.rows.push_back(std::move(cells));
      }
      break;
    case kSetSelected:
      op.index = Int_val(Field(v, 1));
      break;
    case kGridCreate:
      op.width = Double_val(Field(v, 1));
      op.spacing = spacing_of(Field(v, 2));
      break;
    case kIconCreate:
      op.width = Double_val(Field(v, 1));
      break;
    case kSetIcon:
      op.index = Int_val(Field(v, 1));
      op.text = String_val(Field(v, 2));
      break;
    case kAddTab:
      op.text = String_val(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      op.spacing = spacing_of(Field(v, 3));
      break;
    case kToolButtonCreate:
      op.index = Int_val(Field(v, 1));
      break;
    case kSetToolbar:
    case kTakeOut:
    case kAddMenuItem:
    case kAddMenu:
    case kAddSettings:
    case kAddProgramItem:
    case kAcceptDrops:
    case kTellActive:
      op.child = Int_val(Field(v, 1));
      break;
    case kPaletteCreate:
      op.spacing = spacing_of(Field(v, 1));
      op.height = Double_val(Field(v, 2));
      op.width = Double_val(Field(v, 3));
      op.flag = Is_block(Field(v, 4));
      if (op.flag) op.colors.push_back(color_of(Field(Field(v, 4), 0)));
      break;
    case kPaletteShow:
      op.flag = Bool_val(Field(v, 1));
      break;
    case kFormAdd:
      op.child = Int_val(Field(v, 1));
      op.index = Int_val(Field(v, 2));
      op.flag = Bool_val(Field(v, 3));
      break;
    case kDetailsAdd:
      op.child = Int_val(Field(v, 1));
      op.index = Int_val(Field(v, 2));
      break;
    case kPopoverShow:
    case kCarry:
      op.place[0] = Double_val(Field(v, 1));
      op.place[1] = Double_val(Field(v, 2));
      op.place[2] = Double_val(Field(v, 3));
      op.place[3] = Double_val(Field(v, 4));
      break;
    case kBackdropCreate:
    case kCanvasCreate: {
      value canvas = Field(v, 1);
      for (int i = 0; i < 7; i++) op.traits[i] = Bool_val(Field(canvas, i));
      break;
    }
    case kSetCanvasSize:
    case kCanvasScroll:
      op.width = Double_val(Field(v, 1));
      op.height = Double_val(Field(v, 2));
      break;
    case kMenuShow:
      op.child = Int_val(Field(v, 1));
      op.rows_shown = Int_val(Field(v, 2));
      for (value l = Field(v, 3); l != Val_emptylist; l = Field(l, 1))
        op.files.push_back(String_val(Field(l, 0)));
      op.index = Int_val(Field(v, 4));
      break;
    case kSetDrawing:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1))
        op.shapes.push_back(shape_of(Field(l, 0)));
      break;
    case kSetPictures:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1)) {
        value picture = Field(l, 0);
        op.pictures.push_back({String_val(Field(picture, 0)), Double_val(Field(picture, 1))});
      }
      break;
    case kSetChoices:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1))
        op.files.push_back(String_val(Field(l, 0)));
      break;
    case kSavePanelShow:
      op.child = Int_val(Field(v, 1));
      op.text = String_val(Field(v, 2));
      op.files = {String_val(Field(v, 3))};
      op.label = String_val(Field(v, 4));
      break;
    case kWindowFullScreen:
      op.flag = Bool_val(Field(v, 1));
      break;
    case kMenuItemCreate:
      if (Is_block(Field(v, 1))) op.shortcut = shortcut_of(Field(Field(v, 1), 0));
      break;
    case kSetTextArea:
      op.index = Int_val(Field(v, 1));
      op.text.assign(String_val(Field(v, 2)), caml_string_length(Field(v, 2)));
      op.from = Int_val(Field(v, 3));
      op.upto = Int_val(Field(v, 4));
      break;
    case kSetSpans:
      op.index = Int_val(Field(v, 1));
      for (value l = Field(v, 2); l != Val_emptylist; l = Field(l, 1)) {
        value span = Field(l, 0);
        op.spans.push_back({static_cast<int32>(Int_val(Field(span, 0))),
                            static_cast<int32>(Int_val(Field(span, 1))),
                            static_cast<int32>(Int_val(Field(span, 2))),
                            static_cast<bool>(Bool_val(Field(span, 3))),
                            static_cast<bool>(Bool_val(Field(span, 4))),
                            static_cast<bool>(Bool_val(Field(span, 5))),
                            static_cast<int32>(Int_val(Field(span, 6)))});
      }
      break;
    case kTextCommand:
      op.index = Int_val(Field(v, 1));
      break;
    case kSetTips:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1)) {
        value tip = Field(l, 0);
        value rect = Field(tip, 0);
        op.tips.push_back({BRect(Double_flat_field(rect, 0), Double_flat_field(rect, 1),
                                 Double_flat_field(rect, 2), Double_flat_field(rect, 3)),
                           String_val(Field(tip, 1))});
      }
      break;
    case kMenuAsk:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1)) {
        op.files.push_back(String_val(Field(Field(l, 0), 0)));
        op.ticks.push_back(Bool_val(Field(Field(l, 0), 1)));
      }
      break;
    case kAlertShow:
      op.child = Int_val(Field(v, 1));
      op.index = Int_val(Field(v, 2));
      op.text = String_val(Field(v, 3));
      for (value l = Field(v, 4); l != Val_emptylist; l = Field(l, 1))
        op.files.push_back(String_val(Field(l, 0)));
      break;
    case kSkinWindowCreate:
      op.child = Int_val(Field(v, 1));
      break;
    case kSetLive:
      op.index = Int_val(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      op.font = Int_val(Field(v, 3));
      op.alignment = Int_val(Field(v, 4));
      break;
    case kSetCursor:
      op.index = Int_val(Field(v, 1));
      break;
    case kSetPixelCanvas:
      op.index = Int_val(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      op.font = Int_val(Field(v, 3));
      break;
    case kSetPlace:
      op.index = Int_val(Field(v, 1));
      op.place[0] = Int_val(Field(v, 2));
      op.place[1] = Int_val(Field(v, 3));
      op.place[2] = Int_val(Field(v, 4));
      op.place[3] = Int_val(Field(v, 5));
      break;
    case kAddPicture:
      op.index = Int_val(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      op.font = Int_val(Field(v, 3));
      op.pixels = spare_pixels();
      op.pixels->assign(String_val(Field(v, 4)), caml_string_length(Field(v, 4)));
      break;
    case kDropPicture:
      op.index = Int_val(Field(v, 1));
      break;
    case kSetPixels:
      for (value l = Field(v, 1); l != Val_emptylist; l = Field(l, 1)) {
        value m = Field(l, 0);
        Op::Mark mark{};
        mark.kind = static_cast<decltype(mark.kind)>(Tag_val(m));
        mark.picture = Int_val(Field(m, 0));
        if (mark.kind == Op::Mark::kWrite) {
          mark.x = Int_val(Field(m, 1));
          mark.y = Int_val(Field(m, 2));
          mark.width = Int_val(Field(m, 3));
          mark.right = Bool_val(Field(m, 4));
          mark.text = String_val(Field(m, 5));
        } else if (mark.kind == Op::Mark::kPiece) {
          mark.from_x = Int_val(Field(m, 1));
          mark.from_y = Int_val(Field(m, 2));
          mark.width = Int_val(Field(m, 3));
          mark.height = Int_val(Field(m, 4));
          mark.x = Int_val(Field(m, 5));
          mark.y = Int_val(Field(m, 6));
        } else {
          mark.x = Int_val(Field(m, 1));
          mark.y = Int_val(Field(m, 2));
          mark.width = Int_val(Field(m, 3));
          mark.height = Int_val(Field(m, 4));
        }
        op.marks.push_back(mark);
      }
      break;
    case kPanelShow:
      op.child = Int_val(Field(v, 1));
      op.flag = Bool_val(Field(v, 2));
      op.text = String_val(Field(v, 3));
      op.label = String_val(Field(v, 4));
      break;
    case kMenuCreate:
    case kMenuChoiceCreate:
      op.text = String_val(Field(v, 1));
      break;
    case kAddShortcut:
      op.shortcut = shortcut_of(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      break;
    case kSetValue:
      op.width = Double_val(Field(v, 1));
      break;
    case kMediaButtonCreate:
      op.index = Int_val(Field(v, 1));
      for (value l = Field(v, 2); l != Val_emptylist; l = Field(l, 1))
        op.signs.push_back(path_of(Field(l, 0)));
      op.flag = Bool_val(Field(v, 3));
      op.child = Bool_val(Field(v, 4));
      op.from = Int_val(Field(v, 5));
      break;
    case kSetMediaState:
    case kGridColumns:
    case kParagraphCreate:
      op.index = Int_val(Field(v, 1));
      break;
    case kGridPart:
      op.index = Int_val(Field(v, 1));
      for (value l = Field(v, 2); l != Val_emptylist; l = Field(l, 1))
        op.places.push_back(Is_block(Field(l, 0))
                                ? std::optional<int>(Int_val(Field(Field(l, 0), 0)))
                                : std::nullopt);
      op.flag = Bool_val(Field(v, 3));
      break;
    case kSliderCreate:
      op.flag = Bool_val(Field(v, 1));
      op.index = Int_val(Field(v, 2));
      op.height = Double_val(Field(v, 3));
      op.from = Int_val(Field(v, 4));
      break;
    case kWindowShow:
    case kWindowAt:
      op.width = Double_val(Field(v, 1));
      op.height = Double_val(Field(v, 2));
      break;
    case kInsert:
      op.index = Int_val(Field(v, 1));
      op.child = Int_val(Field(v, 2));
      break;
    default:
      break;
  }
  return op;
}

void open_beside(BWindow* window, BRect shown) {
  BRect screen = BScreen(window).Frame(), inner = window->Frame(), outer = window->DecoratorFrame();
  float gap = be_control_look->DefaultItemSpacing();
  BPoint edge = inner.LeftTop() - outer.LeftTop();
  if (shown.right + gap + outer.Width() <= screen.right)
    window->MoveTo(BPoint(shown.right + gap, shown.top) + edge);
  else if (shown.left - gap - outer.Width() >= screen.left)
    window->MoveTo(BPoint(shown.left - gap - outer.Width(), shown.top) + edge);
  else
    window->CenterIn(shown);
  window->MoveOnScreen(B_MOVE_IF_PARTIALLY_OFFSCREEN);
}

int32 window_asking(int32 id) {
  BView* view = view_of(id);
  auto window = view != nullptr ? dynamic_cast<Window*>(view->Window()) : nullptr;
  return window != nullptr ? window->Id() : id;
}

void apply(Op& op, std::vector<BWindow*>& locked) {
  switch (op.tag) {
    case kWindowCreate: {
      Window* window = new Window(op.id, main_window < 0 || op.child != 0, op.spacing, op.index,
                                  op.flag ? B_DOCUMENT_WINDOW_LOOK : B_TITLED_WINDOW_LOOK);
      window->Lock();
      locked.push_back(window);
      {
        std::lock_guard<std::mutex> guard(shared);
        windows[op.id] = window;
      }
      layouts[op.id] = window->Content();
      if (main_window < 0) main_window = op.id;
      break;
    }
    case kCarry:
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id)))
        canvas->Carry(BRect(op.place[0], op.place[1], op.place[2] - 1, op.place[3] - 1));
      break;
    case kWindowAt:
      if (auto window = dynamic_cast<Window*>(window_of(op.id)))
        window->OpenAt(BPoint(op.width, op.height));
      break;
    case kTellActive:
      if (auto window = dynamic_cast<Window*>(window_of(op.id))) window->TellActive(op.child);
      break;
    case kSkinWindowCreate: {
      SkinWindow* window = new SkinWindow(op.id, op.child);
      window->Lock();
      locked.push_back(window);
      {
        std::lock_guard<std::mutex> guard(shared);
        windows[op.id] = window;
      }
      layouts[op.id] = window->Content();
      if (main_window < 0) main_window = op.id;
      break;
    }
    case kLiveCreate:
      keep(op.id, new LiveView(op.id));
      break;
    case kSetLive:
      if (auto live = dynamic_cast<LiveView*>(view_of(op.id)))
        live->Show(op.index, op.child, op.font, op.alignment);
      break;
    case kClearLive:
      if (auto live = dynamic_cast<LiveView*>(view_of(op.id))) live->Clear();
      break;
    case kSetCursor:
      if (auto live = dynamic_cast<LiveView*>(view_of(op.id))) live->SetCursor(op.index);
      break;
    case kPixelCanvasCreate:
      keep(op.id, new PixelCanvas(op.id));
      break;
    case kSetPixelCanvas:
      if (auto canvas = dynamic_cast<PixelCanvas*>(view_of(op.id)))
        canvas->SetShape(op.index, op.child, op.font);
      break;
    case kSetPlace:
      if (auto canvas = dynamic_cast<PixelCanvas*>(view_of(op.id)))
        canvas->SetPlace(op.index, BRect(op.place[0], op.place[1], op.place[0] + op.place[2] - 1,
                                         op.place[1] + op.place[3] - 1));
      break;
    case kAddPicture:
      if (auto canvas = dynamic_cast<PixelCanvas*>(view_of(op.id)))
        canvas->AddPicture(op.index, op.child, op.font, std::string(*op.pixels));
      else if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id)))
        canvas->KeepPicture(op.index, op.child, op.font, *op.pixels);
      break;
    case kDropPicture:
      if (auto canvas = dynamic_cast<PixelCanvas*>(view_of(op.id))) canvas->DropPicture(op.index);
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id))) canvas->DropPicture(op.index);
      break;
    case kSetPixels:
      if (auto canvas = dynamic_cast<PixelCanvas*>(view_of(op.id))) canvas->SetPixels(op.marks);
      break;
    case kWindowSetTitle:
      if (BWindow* window = window_of(op.id)) window->SetTitle(op.text.c_str());
      break;
    case kWindowShow:
      if (BWindow* window = window_of(op.id)) {
        auto skin = dynamic_cast<SkinWindow*>(window);
        if (skin != nullptr) skin->Fit();
        auto ours = dynamic_cast<Window*>(window);
        if (ours != nullptr) ours->NamePlace();
        BRect saved;
        bool kept = ours != nullptr && ours->Keeps() &&
                    saved_frame(&saved, ours->PlaceField().c_str());
        auto last = ours != nullptr && ours->IsMain() && op.id != main_window
                        ? dynamic_cast<Window*>(window_of(main_window))
                        : nullptr;
        bool beside = last != nullptr && last->IsMain() && !last->IsHidden();
        if (beside) {
          saved = last->Windowed();
          kept = true;
        }
        bool sized = kept && skin == nullptr && !(window->Flags() & B_NOT_RESIZABLE);
        if (sized) {
          window->ResizeTo(saved.Width(), saved.Height());
        } else if (skin == nullptr && ours != nullptr && (window->Flags() & B_NOT_RESIZABLE)) {
          float em = be_plain_font->Size();
          ours->FitFrom(BSize(op.width * em - 1, op.height * em - 1));
        } else if (!kept || skin == nullptr) {
          window->ResizeToPreferred();
          float em = be_plain_font->Size();
          BRect frame = window->Frame();
          window->ResizeTo(std::max(frame.Width(), op.width * em - 1),
                           std::max(frame.Height(), op.height * em - 1));
        }
        if (kept) {
          window->MoveTo(saved.LeftTop());
          if (beside) {
            float step = be_plain_font->Size() * 2;
            BRect screen = BScreen(window).Frame();
            BRect frame = saved.OffsetByCopy(step, step);
            window->MoveTo(frame.right > screen.right ? screen.left : frame.left,
                           frame.bottom > screen.bottom ? screen.top : frame.top);
          } else if (op.id == main_window) {
            BList running;
            app_info app;
            if (be_app->GetAppInfo(&app) == B_OK) be_roster->GetAppList(app.signature, &running);
            float step = be_plain_font->Size() * 2 * std::max<int32>(0, running.CountItems() - 1);
            window->MoveBy(step, step);
          }
          window->MoveOnScreen(B_MOVE_IF_PARTIALLY_OFFSCREEN);
        } else {
          BWindow* main = op.id == main_window ? nullptr : window_of(main_window);
          if (skin != nullptr && dynamic_cast<SkinWindow*>(main) != nullptr)
            skin->Stack(static_cast<SkinWindow*>(main));
          else if (main != nullptr && dynamic_cast<SkinWindow*>(main) != nullptr)
            open_beside(window, main->DecoratorFrame());
          else if (main != nullptr && !main->IsHidden())
            window->CenterIn(main->Frame());
          else
            window->CenterOnScreen();
          window->MoveOnScreen(B_MOVE_IF_PARTIALLY_OFFSCREEN);
        }
        if (ours != nullptr && ours->At().has_value()) {
          window->MoveTo(*ours->At());
          window->MoveOnScreen(B_MOVE_IF_PARTIALLY_OFFSCREEN);
        }
        window->Show();
      }
      break;
    case kWindowDestroy: {
      BWindow* window = window_of(op.id);
      if (window == nullptr) break;
      {
        std::lock_guard<std::mutex> guard(shared);
        windows.erase(op.id);
        drop_heard(op.id);
        if (op.id == main_window)
          for (auto& entry : windows)
            if (auto other = dynamic_cast<Window*>(entry.second);
                other != nullptr && other->IsMain())
              main_window = entry.first;
      }
      layouts.erase(op.id);
      for (BWindow* other : locked)
        if (auto ours = dynamic_cast<Window*>(other)) ours->Undrop(op.id);
      if (auto ours = dynamic_cast<Window*>(window); ours != nullptr && ours->Keeps())
        save_frame(window->Frame(), ours->PlaceField().c_str());
      for (int32 i = 0; i < window->CountChildren(); i++) forget(window->ChildAt(i));
      if (BMenuBar* bar = window->KeyMenuBar()) forget_menu(bar);
      if (auto ours = dynamic_cast<Window*>(window); ours != nullptr && ours->Bar() != nullptr)
        forget_menu(ours->Bar());
      if (auto ours = dynamic_cast<Window*>(window); ours != nullptr && ours->Spare() != nullptr)
        forget_menu(ours->Spare()->Submenu());
      if (auto skin = dynamic_cast<SkinWindow*>(window)) forget_menu(skin->Menu());
      locked.erase(std::remove(locked.begin(), locked.end(), window), locked.end());
      close_window(window);
      break;
    }
    case kLabelCreate: {
      Label* label = new Label(op.flag);
      BFont font = font_of(op.font);
      if (op.width > 0) font.SetSize(be_bold_font->Size() * op.width);
      label->SetFont(&font);
      label->SetAlignment(alignment_of(op.alignment));
      if (op.index) own_size(label, kUnset, kUnset, BSize(B_SIZE_UNLIMITED, B_SIZE_UNSET));
      keep(op.id, label);
      break;
    }
    case kButtonCreate:
      keep(op.id, new Button(op.text.c_str(), event_message(op.id, kClick)));
      break;
    case kTextFieldCreate: {
      TextField* field = op.index ? new HintedField(op.label, op.sign)
                                  : new TextField(op.text.empty() ? nullptr : op.text.c_str());
      if (op.flag) field->TextView()->HideTyping(true);
      if (op.child) field->SendKeys(op.id);
      field->SetModificationMessage(event_message(op.id, kChange));
      keep(op.id, field);
      break;
    }
    case kTintedCreate: {
      Tinted* tinted = new Tinted(op.shades);
      keep(op.id, tinted);
      layouts[op.id] = tinted->GroupLayout();
      break;
    }
    case kGroupCreate: {
      Group* group = new Group(op.flag ? B_VERTICAL : B_HORIZONTAL, op.spacing);
      keep(op.id, group);
      layouts[op.id] = group->GroupLayout();
      break;
    }
    case kSetText: {
      BView* view = view_of(op.id);
      const char* s = op.text.c_str();
      if (auto item = menu_items.find(op.id); item != menu_items.end()) {
        item->second->SetLabel(s);
        break;
      }
      if (auto label = dynamic_cast<BStringView*>(view)) {
        label->SetText(s);
      } else if (auto paragraph = dynamic_cast<Paragraph*>(view)) {
        paragraph->SetText(s);
        paragraph->Restyle();
        paragraph->InvalidateLayout();
        if (auto details = dynamic_cast<Details*>(paragraph->Parent())) details->Follow(paragraph);
      } else if (auto field = dynamic_cast<SearchField*>(view)) {
        if (!field->Input()->Sent().Heard(s) && strcmp(field->Input()->Text(), s) != 0)
          field->Input()->SetTextQuietly(s);
      } else if (auto field = dynamic_cast<TextField*>(view)) {
        if (!field->Sent().Heard(s) && strcmp(field->Text(), s) != 0) field->SetTextQuietly(s);
        break;
      } else if (auto control = dynamic_cast<BControl*>(view)) {
        control->SetLabel(s);
      }
      if (auto kept = sizings.find(view); kept != sizings.end() && kept->second.framed) apply_size(view);
      break;
    }
    case kInsert: {
      auto layout = layouts.find(op.id);
      BView* child = view_of(op.child);
      if (layout == layouts.end() || child == nullptr) break;
      BView* old_parent = child->Parent();
      if (old_parent != nullptr) child->RemoveSelf();
      int32 index = std::min(op.index, layout->second->CountItems());
      if (auto line = dynamic_cast<BSeparatorView*>(child)) {
        auto group = dynamic_cast<BGroupLayout*>(layout->second);
        line->SetOrientation(group != nullptr && group->Orientation() == B_HORIZONTAL
                                 ? B_VERTICAL
                                 : B_HORIZONTAL);
      }
      layout->second->AddView(index, child);
      if (auto group = dynamic_cast<BGroupLayout*>(layout->second);
          group != nullptr && dynamic_cast<Glue*>(child) != nullptr)
        group->SetItemWeight(index, kGlueWeight);
      if (auto split = dynamic_cast<Split*>(view_of(op.id))) split->Weigh();
      if (auto pane = dynamic_cast<SidePane*>(view_of(op.id))) pane->ShowFoot();
      fit(old_parent);
      fit(child);
      fit(view_of(op.id));
      break;
    }
    case kTakeOut: {
      auto layout = layouts.find(op.id);
      BView* child = view_of(op.child);
      if (layout == layouts.end() || child == nullptr || layout->second->IndexOfView(child) < 0)
        break;
      child->RemoveSelf();
      fit(view_of(op.id));
      break;
    }
    case kCheckboxCreate:
      keep(op.id, new CheckBox(op.text.c_str(), event_message(op.id, kToggle)));
      break;
    case kSetChecked:
      if (auto box = dynamic_cast<BCheckBox*>(view_of(op.id)))
        box->SetValue(op.flag ? B_CONTROL_ON : B_CONTROL_OFF);
      if (auto item = menu_items.find(op.id); item != menu_items.end())
        item->second->SetMarked(op.flag);
      break;
    case kSetEnabled:
      if (auto control = dynamic_cast<BControl*>(view_of(op.id))) control->SetEnabled(op.flag);
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id))) canvas->SetEnabled(op.flag);
      if (auto item = menu_items.find(op.id); item != menu_items.end())
        item->second->SetEnabled(op.flag);
      break;
    case kScrollCreate: {
      if (op.child) {
        FittedScroll* scroll = new FittedScroll(op.flag, op.spacing, op.from);
        keep(op.id, scroll);
        layouts[op.id] = scroll->Content();
        break;
      }
      ScrollableGroup* group = new ScrollableGroup(op.flag, op.spacing, op.from);
      if (op.flag || op.index)
        keep(op.id, new KnobScrollView(nullptr, group, 0, false, true,
                                    op.index ? B_FANCY_BORDER : B_NO_BORDER));
      else
        keep(op.id, new ScrollPane(group));
      layouts[op.id] = group->Content();
      break;
    }
    case kItemCreate: {
      Item* item = new Item(op.id, op.flag);
      keep(op.id, item);
      layouts[op.id] = item->GroupLayout();
      break;
    }
    case kPagesCreate: {
      Pages* pages = new Pages();
      keep(op.id, pages);
      layouts[op.id] = pages->CardLayout();
      break;
    }
    case kSetPage:
      if (auto tabs = dynamic_cast<Tabs*>(view_of(op.id))) {
        tabs->SelectQuietly(op.index);
      } else if (auto pages = dynamic_cast<Pages*>(view_of(op.id))) {
        BCardLayout* layout = pages->CardLayout();
        if (op.index >= 0 && op.index < layout->CountItems()) layout->SetVisibleItem(op.index);
      }
      break;
    case kProgressCreate: {
      BStatusBar* bar = new BStatusBar("progress");
      bar->SetMaxValue(1);
      keep(op.id, bar);
      break;
    }
    case kSetValue:
      if (auto bar = dynamic_cast<BStatusBar*>(view_of(op.id)))
        bar->SetTo(std::clamp(op.width, 0.0f, 1.0f));
      if (auto slider = dynamic_cast<Slider*>(view_of(op.id))) slider->Move(op.width);
      break;
    case kSliderCreate:
      keep(op.id, new Slider(op.id, op.flag, op.index, op.height, color_of_packed(op.from)));
      break;
    case kMediaButtonCreate: {
      uint32 borders = BControlLook::B_TOP_BORDER | BControlLook::B_BOTTOM_BORDER;
      if (op.flag) borders |= BControlLook::B_LEFT_BORDER;
      if (op.child) borders |= BControlLook::B_RIGHT_BORDER;
      keep(op.id, new MediaButton(op.signs, borders, color_of_packed(op.from),
                                  event_message(op.id, kClick)));
      break;
    }
    case kSetMediaState:
      if (auto button = dynamic_cast<MediaButton*>(view_of(op.id))) button->SetState(op.index);
      break;
    case kParagraphCreate:
      keep(op.id, new Paragraph(op.index));
      break;
    case kGlueCreate:
      keep(op.id, new Glue());
      break;
    case kGridCreate: {
      Grid* grid = new Grid(op.id, op.width, op.spacing);
      keep(op.id, grid);
      layouts[op.id] = grid->Flow();
      break;
    }
    case kIconCreate:
      keep(op.id, new Icon(op.width));
      break;
    case kSetIcon:
      if (auto icon = dynamic_cast<Icon*>(view_of(op.id))) icon->Set(op.index, op.text.c_str());
      break;
    case kTabsCreate:
      keep(op.id, new Tabs(op.id));
      break;
    case kToolbarCreate: {
      Toolbar* bar = new Toolbar();
      keep(op.id, bar);
      layouts[op.id] = bar->GroupLayout();
      break;
    }
    case kToolButtonCreate:
      keep(op.id, new ToolButton(op.id, op.index));
      break;
    case kMenuButtonCreate:
      keep(op.id, new MenuButton());
      break;
    case kSetToolbar: {
      Window* window = nullptr;
      {
        std::lock_guard<std::mutex> guard(shared);
        auto found = windows.find(op.id);
        if (found != windows.end()) window = dynamic_cast<Window*>(found->second);
      }
      BView* bar = view_of(op.child);
      if (window != nullptr && bar != nullptr) window->SetToolbar(bar);
      break;
    }
    case kAddTab: {
      auto tabs = dynamic_cast<Tabs*>(view_of(op.id));
      BView* child = view_of(op.child);
      if (tabs == nullptr || child == nullptr) break;
      if (child->Parent() != nullptr) child->RemoveSelf();
      BGroupView* page = new GroupView(B_VERTICAL, 0);
      page->GroupLayout()->SetInsets(op.spacing);
      page->AddChild(child);
      BTab* tab = new BTab();
      tabs->AddTab(page, tab);
      tab->SetLabel(op.text.c_str());
      break;
    }
    case kAddShortcut: {
      BWindow* window = window_of(op.id);
      if (auto ours = dynamic_cast<Window*>(window))
        ours->Declare({op.shortcut, op.child});
      break;
    }
    case kFocus:
      if (TextArea* area = text_area_of(op.id))
        area->MakeFocus(true);
      else if (auto field = dynamic_cast<SearchField*>(view_of(op.id))) {
        // As a BTextControl does, but though it has it already.
        field->Input()->MakeFocus(true);
        field->Input()->SelectAll();
      }
      else if (SideList* list = side_list_of(op.id))
        list->MakeFocus(true);
      else if (auto group = dynamic_cast<ScrollableGroup*>(scroll_target(view_of(op.id))))
        group->MakeFocus(true);
      else if (BView* view = view_of(op.id))
        view->MakeFocus(true);
      break;
    case kListCreate:
      if (op.flag)
        keep(op.id, new KnobScrollView(nullptr, new SideList(op.id, true, op.child), 0, false,
                                    true, B_FANCY_BORDER));
      else if (!op.index)
        keep(op.id, new ScrollPane(new SideList(op.id, false, op.child)));
      else {
        auto pane = new SidePane(new SideList(op.id, false, op.child));
        keep(op.id, pane);
        layouts[op.id] = pane->Foot();
      }
      break;
    case kSetItems:
      if (SideList* list = side_list_of(op.id)) list->SetItems(op.items);
      if (auto pane = dynamic_cast<SidePane*>(view_of(op.id))) pane->Fit();
      break;
    case kSetSelected:
      if (SideList* list = side_list_of(op.id))
        list->SelectQuietly(op.index);
      else if (auto table = dynamic_cast<Table*>(view_of(op.id)))
        table->SelectQuietly(op.index);
      else if (auto field = dynamic_cast<BMenuField*>(view_of(op.id))) {
        if (BMenuItem* item = field->Menu()->ItemAt(op.index)) {
          item->SetMarked(true);
        } else {
          if (BMenuItem* marked = field->Menu()->FindMarked()) marked->SetMarked(false);
          field->MenuItem()->SetLabel("");
        }
      } else if (auto menu = menus.find(op.id); menu != menus.end()) {
        for (int32 i = 0; i < menu->second->CountItems(); i++)
          menu->second->ItemAt(i)->SetMarked(i == op.index);
      }
      break;
    case kSeparatorCreate:
      if (op.text.empty()) {
        keep(op.id, new BSeparatorView(B_HORIZONTAL));
      } else {
        auto line = new BSeparatorView(nullptr, op.text.c_str(), B_HORIZONTAL, B_FANCY_BORDER,
                                       BAlignment(B_ALIGN_LEFT, B_ALIGN_VERTICAL_CENTER));
        line->SetFont(be_plain_font);
        keep(op.id, line);
      }
      break;
    case kTableCreate:
      keep(op.id, new Table(op.id, op.columns));
      break;
    case kSetRows:
      if (auto table = dynamic_cast<Table*>(view_of(op.id))) table->SetRows(op.rows);
      break;
    case kMenuCreate:
      menus[op.id] = new BMenu(op.text.c_str());
      break;
    case kMenuItemCreate:
      menu_items[op.id] = new BMenuItem("", event_message(op.id, kClick),
                                        toupper(op.shortcut.key),
                                        op.shortcut.shift ? B_SHIFT_KEY : 0);
      break;
    case kMenuSeparatorCreate:
      menu_items[op.id] = new BSeparatorItem();
      break;
    case kMenuChoiceCreate: {
      BMenu* submenu = new BMenu(op.text.c_str());
      menus[op.id] = submenu;
      menu_items[op.id] = new BMenuItem(submenu);
      break;
    }
    case kAddMenuItem: {
      auto menu = menus.find(op.id);
      auto item = menu_items.find(op.child);
      if (menu != menus.end() && item != menu_items.end()) menu->second->AddItem(item->second);
      break;
    }
    case kDetailsCreate:
      keep(op.id, new Details(op.width, op.height));
      break;
    case kAlertShow: {
      const char* buttons[3] = {nullptr, nullptr, nullptr};
      for (size_t i = 0; i < op.files.size() && i < 3; i++) buttons[i] = op.files[i].c_str();
      Alert* alert = new Alert(app_name.c_str(), op.text.c_str(), buttons[0], buttons[1],
                               buttons[2], B_WIDTH_AS_USUAL,
                               static_cast<alert_type>(B_INFO_ALERT + op.index));
      alert->SetShortcut(0, B_ESCAPE);
      alert->Unlock();
      alerts[op.id] = BMessenger(alert);
      {
        std::lock_guard<std::mutex> guard(shared);
        unopened_alerts[op.id] = alert;
      }
      BMessage open(kAlertOpen);
      open.AddInt32("gui:id", op.id);
      if (!ask_window(window_asking(op.child), open)) open_alert(op.id);
      break;
    }
    case kPanelShow: {
      BMessage show(kPanelAsked);
      show.AddInt32("gui:id", op.id);
      show.AddInt32("gui:window", window_asking(op.child));
      show.AddBool("gui:folder", op.flag);
      show.AddString("gui:title", op.text.c_str());
      show.AddString("gui:button", op.label.c_str());
      be_app->PostMessage(&show);
      break;
    }
    case kSavePanelShow: {
      BMessage show(kPanelAsked);
      show.AddInt32("gui:id", op.id);
      show.AddInt32("gui:window", window_asking(op.child));
      show.AddString("gui:title", op.text.c_str());
      show.AddString("gui:name", op.label.c_str());
      if (!op.files.empty()) show.AddString("gui:in", op.files[0].c_str());
      be_app->PostMessage(&show);
      break;
    }
    case kWindowFullScreen:
      if (auto window = dynamic_cast<Window*>(window_of(op.id))) window->SetFullScreen(op.flag);
      break;
    case kWindowFront:
      if (BWindow* window = window_of(op.id)) window->Activate(true);
      break;
    case kWrapCreate: {
      Wrap* wrap = new Wrap(op.spacing);
      keep(op.id, wrap);
      layouts[op.id] = wrap->GroupLayout();
      break;
    }
    case kSplitCreate: {
      Split* split = new Split(op.flag ? B_VERTICAL : B_HORIZONTAL, op.weights);
      keep(op.id, split);
      layouts[op.id] = split->GetLayout();
      break;
    }
    case kGridPart:
      if (auto grid = dynamic_cast<Grid*>(view_of(op.id)))
        grid->SetPart(op.index, op.places, op.flag);
      break;
    case kGridColumns:
      if (auto grid = dynamic_cast<Grid*>(view_of(op.id))) grid->Flow()->SetMost(op.index);
      break;
    case kMenuAsk:
      ask_menu(op.id, op.files, op.ticks);
      break;
    case kDialogDismiss:
      if (auto alert = alerts.find(op.id); alert != alerts.end()) {
        alert->second.SendMessage(B_QUIT_REQUESTED);
        alerts.erase(alert);
      } else if (!dismiss_menu(op.id)) {
        BMessage dismissed(kPanelDismissed);
        dismissed.AddInt32("gui:id", op.id);
        be_app->PostMessage(&dismissed);
      }
      break;
    case kDetailsAdd: {
      auto details = dynamic_cast<Details*>(view_of(op.id));
      auto name = dynamic_cast<Label*>(view_of(op.child));
      BView* value = view_of(op.index);
      if (details != nullptr && name != nullptr && value != nullptr) details->Add(name, value);
      break;
    }
    case kSetMargin:
      if (auto layout = layouts.find(op.id); layout != layouts.end())
        if (auto group = dynamic_cast<BGroupLayout*>(layout->second))
          group->SetInsets(op.place[0], op.place[1], op.place[2], op.place[3]);
      break;
    case kAcceptDrops:
      if (auto window = dynamic_cast<Window*>(window_of(op.id))) window->AcceptDrops(op.child);
      if (auto canvas = dynamic_cast<PixelCanvas*>(view_of(op.id))) canvas->AcceptDrops(op.child);
      break;
    case kPaletteCreate: {
      Palette* palette = new Palette(op.id, op.spacing, op.height, op.width);
      palette->Lock();
      if (op.flag) {
        BWindow* under = window_of(used_window);
        if (under == nullptr) under = window_of(main_window);
        if (under != nullptr) palette->Cover(under, op.colors[0]);
      }
      locked.push_back(palette);
      {
        std::lock_guard<std::mutex> guard(shared);
        windows[op.id] = palette;
      }
      if (main_window < 0) main_window = op.id;
      layouts[op.id] = palette->Content();
      break;
    }
    case kSearchFieldCreate: {
      SearchField* field =
          new SearchField(new Query(op.id, op.text, op.width, op.child != 0), op.flag);
      field->Hold(view_of(op.from), view_of(op.upto));
      keep(op.id, field);
      break;
    }
    case kSetFrame:
      if (BView* view = view_of(op.id)) frame(view, op);
      break;
    case kPaletteShow:
      if (auto palette = dynamic_cast<Palette*>(window_of(op.id))) {
        if (op.flag)
          palette->Present();
        else
          palette->Dismiss();
      }
      break;
    case kPopoverCreate: {
      Popover* popover = new Popover(op.id, op.spacing);
      popover->Lock();
      locked.push_back(popover);
      {
        std::lock_guard<std::mutex> guard(shared);
        windows[op.id] = popover;
      }
      if (main_window < 0) main_window = op.id;
      layouts[op.id] = popover->Content();
      break;
    }
    case kDropdownCreate: {
      Dropdown* dropdown = new Dropdown(op.id, op.child, op.width, op.traits[0]);
      dropdown->Outline(op.flag ? op.colors[0] : Color(), op.height);
      dropdown->Ground(op.colors.back());
      dropdown->Lock();
      locked.push_back(dropdown);
      {
        std::lock_guard<std::mutex> guard(shared);
        windows[op.id] = dropdown;
      }
      layouts[op.id] = dropdown->Content();
      break;
    }
    case kSetFieldColors:
      if (auto field = dynamic_cast<SearchField*>(view_of(op.id)))
        field->Paint(op.colors[0], op.colors[1], op.colors[2]);
      break;
    case kDropdownShow:
      if (auto dropdown = dynamic_cast<Dropdown*>(window_of(op.id))) {
        if (!op.flag) {
          for (BWindow* window : locked)
            if (auto ours = dynamic_cast<Window*>(window)) ours->Undrop(op.id);
          dropdown->Dismiss();
          break;
        }
        BView* under = view_of(dropdown->Under());
        Window* over = under == nullptr ? nullptr : dynamic_cast<Window*>(under->Window());
        if (over == nullptr) break;
        over->Drop(op.id, dropdown->Under(), dropdown->HasKeyboard());
        dropdown->Present(over, under->ConvertToScreen(under->Bounds()));
      }
      break;
    case kPopoverShow:
      if (auto popover = dynamic_cast<Popover*>(window_of(op.id)))
        popover->Present(BRect(op.place[0], op.place[1], op.place[2], op.place[3]));
      break;
    case kPopoverDismiss:
      if (auto popover = dynamic_cast<Popover*>(window_of(op.id))) popover->Dismiss();
      break;
    case kCanvasCreate:
      keep(op.id, new Canvas(op.id, op.traits));
      break;
    case kBackdropCreate: {
      Backdrop* backdrop = new Backdrop(op.id, op.traits);
      keep(op.id, backdrop);
      layouts[op.id] = backdrop->Content();
      break;
    }
    case kSetCanvasSize:
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id))) canvas->SetFit(op.width, op.height);
      break;
    case kCanvasScroll:
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id))) canvas->ScrollInto(op.width, op.height);
      break;
    case kSetPictures:
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id))) canvas->SetPictures(op.pictures);
      break;
    case kMenuShow:
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id)))
        canvas->ShowMenu(op.child, op.rows_shown, op.files, op.index);
      break;
    case kChoiceCreate:
      keep(op.id, op.flag ? new FittedChoice()
                          : new BMenuField("choice", nullptr, new BPopUpMenu("")));
      break;
    case kSetChoices:
      if (auto field = dynamic_cast<BMenuField*>(view_of(op.id))) {
        BMenu* menu = field->Menu();
        menu->RemoveItems(0, menu->CountItems(), true);
        for (size_t i = 0; i < op.files.size(); i++) {
          BMessage* message = event_message(op.id, kSelect);
          message->AddInt32("gui:index", i);
          menu->AddItem(new BMenuItem(op.files[i].c_str(), message));
        }
        field->InvalidateLayout();
        if (BWindow* window = field->Window()) menu->SetTargetForItems(window);
      } else if (auto found = menus.find(op.id); found != menus.end()) {
        BMenu* menu = found->second;
        menu->RemoveItems(0, menu->CountItems(), true);
        for (size_t i = 0; i < op.files.size(); i++) {
          BMessage* message = event_message(op.id, kSelect);
          message->AddInt32("gui:index", i);
          menu->AddItem(new BMenuItem(op.files[i].c_str(), message));
        }
        BMenu* root = menu;
        while (root->Supermenu() != nullptr) root = root->Supermenu();
        if (BWindow* window = root->Window()) menu->SetTargetForItems(window);
      }
      break;
    case kFormCreate:
      keep(op.id, new Form());
      break;
    case kFormAdd: {
      auto form = dynamic_cast<Form*>(view_of(op.id));
      BView* label = view_of(op.child);
      BView* field = view_of(op.index);
      if (form != nullptr && label != nullptr && field != nullptr) form->Add(label, field, op.flag);
      break;
    }
    case kMakeDefault:
      if (auto button = dynamic_cast<BButton*>(view_of(op.id))) button->MakeDefault(true);
      break;
    case kSetDrawing:
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id))) canvas->Set(op.shapes);
      break;
    case kTextAreaCreate:
      keep(op.id,
           new KnobScrollView(nullptr,
                              new TextArea(op.id, op.flag, op.child, op.text, op.rows_shown, op.width), 0,
                              false, !op.flag,
                              op.flag && op.index ? B_FANCY_BORDER : B_NO_BORDER));
      break;
    case kSetTextArea:
      if (TextArea* area = text_area_of(op.id)) area->Set(op.index, op.text, op.from, op.upto);
      break;
    case kSetSpans:
      if (TextArea* area = text_area_of(op.id)) area->SetSpans(op.index, op.spans);
      if (auto paragraph = dynamic_cast<Paragraph*>(view_of(op.id)))
        paragraph->SetSpans(op.index, op.spans);
      break;
    case kTextCommand:
      if (TextArea* area = text_area_of(op.id)) area->Command(op.index);
      break;
    case kSetTips:
      if (auto canvas = dynamic_cast<Canvas*>(view_of(op.id))) canvas->SetTips(op.tips);
      break;
    case kAddSettings:
      if (auto window = dynamic_cast<Window*>(window_of(op.id))) window->AddSettings(op.child);
      break;
    case kAddProgramItem: {
      auto item = menu_items.find(op.child);
      if (auto window = dynamic_cast<Window*>(window_of(op.id));
          window && item != menu_items.end())
        window->AddToProgram(item->second);
      break;
    }
    case kAddMenu: {
      auto menu = menus.find(op.child);
      if (auto window = dynamic_cast<Window*>(window_of(op.id)); window && menu != menus.end())
        window->AddMenu(menu->second);
      break;
    }
    case kRemove:
      if (auto item = menu_items.find(op.id); item != menu_items.end()) {
        BMenuItem* gone = item->second;
        menu_items.erase(item);
        if (BMenu* submenu = gone->Submenu()) forget_menu(submenu);
        if (BMenu* menu = gone->Menu()) menu->RemoveItem(gone);
        delete gone;
        break;
      }
      if (auto menu = menus.find(op.id); menu != menus.end()) {
        BMenu* gone = menu->second;
        forget_menu(gone);
        if (BMenuItem* holder = gone->Superitem())
          delete holder;
        else
          delete gone;
        break;
      }
      if (BView* view = view_of(op.id)) {
        BView* parent = view->Parent();
        retire(view);
        forget(view);
        fit(parent);
      }
      break;
    default:
      break;
  }
}

}

extern "C" {

value gui_start(value fd, value signature, value about) {
  CAMLparam3(fd, signature, about);
  if (app_thread >= 0) caml_invalid_argument("Guitype.App.run: already running");
  wake_fd = Int_val(fd);
  fcntl(wake_fd, F_SETFL, fcntl(wake_fd, F_GETFL) | O_NONBLOCK);
  app_signature = String_val(signature);
  app_name = String_val(Field(about, 0));
  app_version = String_val(Field(about, 1));
  app_description = String_val(Field(about, 2));
  app_maker = String_val(Field(about, 3));
  app_since = Int_val(Field(about, 4));
  main_window = -1;
  used_window = -1;
  pushed_in = -1;
  stopping = false;
  app_ready = create_sem(0, "gui ready");
  app_thread = spawn_thread(app_main, "gui application", B_NORMAL_PRIORITY, nullptr);
  resume_thread(app_thread);
  caml_release_runtime_system();
  while (acquire_sem(app_ready) == B_INTERRUPTED) {
  }
  caml_acquire_runtime_system();
  delete_sem(app_ready);
  if (app_status != B_OK) {
    wait_for_the_end(app_thread);
    app_thread = -1;
  }
  if (app_status == B_OK) CAMLreturn(Val_int(0));
  if (app_status == B_ALREADY_RUNNING) CAMLreturn(Val_int(1));
  CAMLreturn(Val_int(2));
}

value gui_stop(value unit) {
  CAMLparam1(unit);
  if (app_thread < 0) CAMLreturn(Val_unit);
  for (auto& query : queries) query.second->Close();
  queries.clear();
  stopping = true;
  thread_id thread = app_thread;
  caml_release_runtime_system();
  std::unordered_map<int32, BWindow*> left;
  {
    std::lock_guard<std::mutex> guard(shared);
    left.swap(windows);
  }
  for (auto& [id, window] : left)
    if (window->Lock()) close_window(window);
  delete_retired();
  end_menus();
  PictureReader::Finish();
  drop_composed();
  be_app->PostMessage(B_QUIT_REQUESTED);
  wait_for_the_end(thread);
  caml_acquire_runtime_system();
  app_thread = -1;
  {
    std::lock_guard<std::mutex> guard(shared);
    events.clear();
    unopened_alerts.clear();
  }
  views.clear();
  ids.clear();
  layouts.clear();
  menus.clear();
  menu_items.clear();
  alerts.clear();
  sizings.clear();
  CAMLreturn(Val_unit);
}

value gui_query_open(value id, value volumes, value predicate, value limit) {
  if (app_thread < 0) return Val_unit;
  std::vector<std::string> paths;
  for (value l = volumes; l != Val_emptylist; l = Field(l, 1))
    paths.push_back(String_val(Field(l, 0)));
  LiveQuery* query =
      new LiveQuery(Int_val(id), std::move(paths), String_val(predicate), Int_val(limit));
  queries[Int_val(id)] = query;
  query->Run();
  query->PostMessage(LiveQuery::kFetch);
  return Val_unit;
}

value gui_query_close(value id) {
  if (auto query = queries.find(Int_val(id)); query != queries.end()) {
    query->second->Close();
    queries.erase(query);
  }
  return Val_unit;
}

value gui_received_name(BMessage& message);
value gui_received_fields(const BMessage& message);

static value live_held(int32 modifiers) {
  value held = caml_alloc_small(4, 0);
  Field(held, 0) = Val_bool(modifiers & B_SHIFT_KEY);
  Field(held, 1) = Val_bool(modifiers & B_CONTROL_KEY);
  Field(held, 2) = Val_bool(modifiers & B_OPTION_KEY);
  Field(held, 3) = Val_bool(modifiers & B_COMMAND_KEY);
  return held;
}

static value live_key(const Event& e) {
  CAMLparam0();
  CAMLlocal2(key, inner);
  switch (e.live_key) {
    case kLiveTab:
    case kLiveInsert:
      CAMLreturn(Val_int(e.live_key - kLiveTab));
    case kLiveFunction:
      inner = Val_int(e.index);
      break;
    case kLiveNamed:
      inner = Val_int(e.key);
      break;
    case kLiveText:
      inner = caml_alloc_initialized_string(e.text.size(), e.text.data());
      break;
  }
  key = caml_alloc_small(1, e.live_key);
  Field(key, 0) = inner;
  CAMLreturn(key);
}

static value live_event(const Event& e) {
  CAMLparam0();
  CAMLlocal2(event, held);
  if (e.live == kLiveShown || e.live == kLiveLeft) CAMLreturn(Val_int(e.live - kLiveShown));
  static const int kFields[] = {3, 1, 3, 5, 4, 5, 3, 2};
  int fields = kFields[e.live];
  event = caml_alloc(fields, e.live);
  held = live_held(e.held);
  int next = 0;
  switch (e.live) {
    case kLiveResized:
      Store_field(event, 0, Val_int((int)e.x));
      Store_field(event, 1, Val_int((int)e.y));
      Store_field(event, 2, caml_copy_double(e.em));
      CAMLreturn(event);
    case kLiveFocused:
      Store_field(event, 0, Val_bool(e.checked));
      CAMLreturn(event);
    case kLivePressed:
    case kLiveReleased:
      Store_field(event, next++, Val_int(e.index));
      break;
    case kLiveScrolled:
      Store_field(event, next++, caml_copy_double(e.em));
      Store_field(event, next++, caml_copy_double(e.by));
      break;
    case kLiveKeyDown:
    case kLiveKeyUp:
      Store_field(event, next++, live_key(e));
      if (e.live == kLiveKeyDown) Store_field(event, next++, Val_bool(e.checked));
      break;
    case kLiveMoved:
    case kLiveShown:
    case kLiveLeft:
      break;
  }
  if (e.live != kLiveKeyDown && e.live != kLiveKeyUp) {
    Store_field(event, next++, Val_int((int)e.x));
    Store_field(event, next++, Val_int((int)e.y));
  }
  if (e.live == kLivePressed) Store_field(event, next++, Val_int(e.presses));
  Store_field(event, next, held);
  CAMLreturn(event);
}

value gui_poll(value unit) {
  CAMLparam1(unit);
  CAMLlocal4(list, cell, event, text);
  CAMLlocal3(files, file, fields);
  std::deque<Event> taken;
  {
    std::lock_guard<std::mutex> guard(shared);
    taken.swap(events);
  }
  list = Val_emptylist;
  for (auto e = taken.rbegin(); e != taken.rend(); ++e) {
    if (e->kind == kApplied) {
      event = Val_int(0);
    } else if (e->kind == kReceived) {
      text = gui_received_name(*e->message);
      fields = gui_received_fields(*e->message);
      file = caml_alloc(4, 0);
      Store_field(file, 0, caml_alloc_initialized_string(e->sender.size(), e->sender.data()));
      Store_field(file, 1, caml_copy_string(e->signature.c_str()));
      Store_field(file, 2, text);
      Store_field(file, 3, fields);
      event = caml_alloc(2, e->kind);
      Store_field(event, 0, Val_int(e->id));
      Store_field(event, 1, file);
    } else if (e->kind == kChange) {
      text = caml_copy_string(e->text.c_str());
      event = caml_alloc_small(2, e->kind);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = text;
    } else if (e->kind == kToggle) {
      event = caml_alloc_small(2, e->kind);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = Val_bool(e->checked);
    } else if (e->kind == kSelect) {
      event = caml_alloc_small(2, e->kind);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = Val_int(e->index);
    } else if (e->kind == kAnswer) {
      event = caml_alloc_small(2, e->kind);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = Val_int(e->index);
    } else if (e->kind == kChosen) {
      files = Val_emptylist;
      for (auto f = e->files.rbegin(); f != e->files.rend(); ++f) {
        text = caml_copy_string(f->c_str());
        file = caml_alloc_small(2, 0);
        Field(file, 0) = text;
        Field(file, 1) = files;
        files = file;
      }
      event = caml_alloc_small(2, e->kind);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = files;
    } else if (e->kind == kPointer) {
      event = caml_alloc_small(4, e->kind);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = Val_int(e->index);
      Field(event, 2) = Val_int((int)e->place.left);
      Field(event, 3) = Val_int((int)e->place.top);
    } else if (e->kind == kEdited) {
      text = caml_alloc_initialized_string(e->text.size(), e->text.data());
      event = caml_alloc_small(5, e->kind);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = Val_int(e->index);
      Field(event, 2) = text;
      Field(event, 3) = Val_int(e->from);
      Field(event, 4) = Val_int(e->upto);
    } else if (e->kind == kPlaced) {
      event = caml_alloc(5, e->kind);
      Store_field(event, 0, Val_int(e->id));
      Store_field(event, 1, caml_copy_double(e->place.left));
      Store_field(event, 2, caml_copy_double(e->place.top));
      Store_field(event, 3, caml_copy_double(e->place.right));
      Store_field(event, 4, caml_copy_double(e->place.bottom));
    } else if (e->kind == kCanvas) {
      switch (e->canvas) {
        case kSized:
        case kPressed:
        case kMoved:
        case kSeen:
        case kPressedSecondary:
        case kCarried:
        case kTaken:
        case kPutDown:
          file = caml_alloc(e->canvas == kSized || e->canvas == kPressed ? 3 : 2, e->canvas);
          Store_field(file, 0, caml_copy_double(e->x));
          Store_field(file, 1, caml_copy_double(e->y));
          if (e->canvas == kSized) Store_field(file, 2, caml_copy_double(e->em));
          if (e->canvas == kPressed) Store_field(file, 2, Val_int(e->presses));
          break;
        case kKey:
          file = Val_int(e->key);
          if (e->key == kKeyChar) {
            file = caml_alloc_small(1, 0);
            Field(file, 0) = Val_int(e->typed);
          }
          for (int tag : {1, static_cast<int>(kKey)}) {
            if (tag == 1 && !e->command) continue;
            value around = caml_alloc(1, tag);
            Store_field(around, 0, file);
            file = around;
          }
          break;
        case kFocused:
          file = caml_alloc_small(1, kFocused);
          Field(file, 0) = Val_bool(e->checked);
          break;
        case kScrolled:
          file = caml_alloc(3, kScrolled);
          Store_field(file, 0, caml_copy_double(e->x));
          Store_field(file, 1, caml_copy_double(e->y));
          Store_field(file, 2, caml_copy_double(e->by));
          break;
        case kRead:
          file = caml_alloc(4, kRead);
          Store_field(file, 0, caml_copy_string(e->text.c_str()));
          Store_field(file, 1, caml_copy_double(e->kept));
          Store_field(file, 2, caml_copy_double(e->x));
          Store_field(file, 3, caml_copy_double(e->y));
          break;
        case kLeftIt:
        case kLetGo:
        case kCarriedOff:
          file = Val_int(e->canvas - kLeftIt);
          break;
      }
      event = caml_alloc_small(2, kCanvas);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = file;
    } else if (e->kind == kInView) {
      files = Val_emptylist;
      for (auto part = e->parts.rbegin(); part != e->parts.rend(); ++part) {
        text = caml_alloc_small(2, 0);
        Field(text, 0) = Val_int(part->first);
        Field(text, 1) = Val_int(part->upto);
        file = caml_alloc_small(2, 0);
        Field(file, 0) = text;
        Field(file, 1) = files;
        files = file;
      }
      event = caml_alloc_small(2, kInView);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = files;
    } else if (e->kind == kLive) {
      file = live_event(*e);
      event = caml_alloc_small(2, kLive);
      Field(event, 0) = Val_int(e->id);
      Field(event, 1) = file;
    } else {
      event = caml_alloc_small(1, e->kind);
      Field(event, 0) = Val_int(e->id);
    }
    cell = caml_alloc_small(2, 0);
    Field(cell, 0) = event;
    Field(cell, 1) = list;
    list = cell;
  }
  CAMLreturn(list);
}

value gui_clipboard_copy(value text) {
  CAMLparam1(text);
  if (be_clipboard->Lock()) {
    be_clipboard->Clear();
    if (BMessage* clip = be_clipboard->Data()) {
      clip->AddData("text/plain", B_MIME_TYPE, String_val(text), caml_string_length(text));
      be_clipboard->Commit();
    }
    be_clipboard->Unlock();
  }
  CAMLreturn(Val_unit);
}

value gui_setting_get(value name, value fallback) {
  CAMLparam2(name, fallback);
  bool answer = Bool_val(fallback), saved;
  BMessage settings;
  if (read_settings(&settings) == B_OK && settings.FindBool(String_val(name), &saved) == B_OK)
    answer = saved;
  CAMLreturn(Val_bool(answer));
}

value gui_setting_get_text(value name, value fallback) {
  CAMLparam2(name, fallback);
  BMessage settings;
  const char* saved;
  if (read_settings(&settings) == B_OK && settings.FindString(String_val(name), &saved) == B_OK)
    CAMLreturn(caml_copy_string(saved));
  CAMLreturn(fallback);
}

value gui_setting_set(value name, value answer) {
  CAMLparam2(name, answer);
  CAMLreturn(written(write_setting([&](BMessage* settings) {
    settings->RemoveName(String_val(name));
    settings->AddBool(String_val(name), Bool_val(answer));
  })));
}

value gui_setting_set_text(value name, value text) {
  CAMLparam2(name, text);
  CAMLreturn(written(write_setting([&](BMessage* settings) {
    settings->RemoveName(String_val(name));
    settings->AddString(String_val(name), String_val(text));
  })));
}

value gui_font_size(value unit) {
  return caml_copy_double(be_app == nullptr ? 10 : be_plain_font->Size());
}

value gui_field_height(value unit) {
  if (be_app == nullptr) return caml_copy_double(2);
  BTextControl like(nullptr, "", nullptr);
  return caml_copy_double((like.MinSize().height + 1) / be_plain_font->Size());
}

value gui_field_border(value unit) {
  if (be_app == nullptr) return caml_copy_double(0);
  float left, top, right, bottom;
  be_control_look->GetFrameInsets(BControlLook::B_TEXT_CONTROL_FRAME, 0, left, top, right, bottom);
  return caml_copy_double(left);
}

value gui_text_width(value text, value size, value bold, value face) {
  if (be_app == nullptr) return caml_copy_double(caml_string_length(text) * Double_val(size) / 2);
  BFont font = faced(Bool_val(bold), Int_val(face));
  font.SetSize(Double_val(size));
  font.SetSpacing(kSpacing);
  return caml_copy_double(font.StringWidth(String_val(text)));
}

value gui_font_height(value size, value bold, value face) {
  CAMLparam0();
  CAMLlocal1(r);
  float tall = Double_val(size);
  font_height height = {tall, 0, 0};
  float capitals = tall;
  if (be_app != nullptr) {
    BFont font = faced(Bool_val(bold), Int_val(face));
    font.SetSize(tall);
    font.GetHeight(&height);
    capitals = capital_height(font);
  }
  r = caml_alloc(3 * Double_wosize, Double_array_tag);
  Store_double_flat_field(r, 0, height.ascent);
  Store_double_flat_field(r, 1, height.descent);
  Store_double_flat_field(r, 2, capitals);
  CAMLreturn(r);
}

value gui_picture(value width_value, value height_value, value list) {
  CAMLparam3(width_value, height_value, list);
  CAMLlocal2(text, r);
  float width = Double_val(width_value), height = Double_val(height_value);
  std::vector<Shape> shapes;
  for (value l = list; l != Val_emptylist; l = Field(l, 1))
    shapes.push_back(shape_of(Field(l, 0)));
  caml_release_runtime_system();
  std::unique_ptr<BBitmap> bitmap;
  float density = screen_density();
  int32 across = std::max(1.0f, ceilf(width * density));
  int32 down = std::max(1.0f, ceilf(height * density));
  if (be_app != nullptr) {
    bitmap.reset(new BBitmap(BRect(0, 0, across - 1, down - 1), B_BITMAP_ACCEPTS_VIEWS, B_RGB32));
    if (bitmap->InitCheck() == B_OK && bitmap->Lock()) {
      Canvas* canvas = new Offscreen();
      canvas->ResizeTo(across - 1, down - 1);
      bitmap->AddChild(canvas);
      canvas->SetHighUIColor(B_PANEL_BACKGROUND_COLOR);
      canvas->FillRect(canvas->Bounds());
      canvas->SetScale(density);
      canvas->Set(shapes);
      canvas->Draw(BRect(0, 0, width, height));
      canvas->Sync();
      bitmap->Unlock();
    } else {
      bitmap.reset();
    }
  }
  caml_acquire_runtime_system();
  size_t size = static_cast<size_t>(across) * down * 4;
  text = caml_alloc_string(size);
  if (bitmap != nullptr)
    for (int32 y = 0; y < down; y++)
      memcpy(Bytes_val(text) + static_cast<size_t>(y) * across * 4,
             static_cast<uint8*>(bitmap->Bits()) + static_cast<size_t>(y) * bitmap->BytesPerRow(),
             across * 4);
  else
    memset(Bytes_val(text), 0xff, size);
  caml_release_runtime_system();
  bitmap.reset();
  caml_acquire_runtime_system();
  r = caml_alloc_small(3, 0);
  Field(r, 0) = Val_int(across);
  Field(r, 1) = Val_int(down);
  Field(r, 2) = text;
  CAMLreturn(r);
}

value gui_apply(value list) {
  CAMLparam1(list);
  std::vector<Op> ops;
  for (value l = list; l != Val_emptylist; l = Field(l, 1)) ops.push_back(decode(Field(l, 0)));
  caml_release_runtime_system();
  std::vector<BWindow*> locked;
  {
    std::lock_guard<std::mutex> guard(shared);
    for (auto& entry : windows) locked.push_back(entry.second);
  }
  for (BWindow* window : locked) window->Lock();
  push({kApplied, -1, {}, false});
  for (Op& op : ops) apply(op, locked);
  for (BWindow* window : locked)
    if (auto menued = dynamic_cast<MenuedWindow*>(window)) menued->SettleMenus();
  for (BWindow* window : locked) {
    if (auto popover = dynamic_cast<Popover*>(window)) popover->Fit();
    if (auto ours = dynamic_cast<Window*>(window)) ours->LeadDrops();
    if (auto palette = dynamic_cast<Palette*>(window)) palette->Fit();
    if (auto skin = dynamic_cast<SkinWindow*>(window)) skin->Fit();
  }
  for (BWindow* window : locked) window->Unlock();
  delete_retired();
  caml_acquire_runtime_system();
  CAMLreturn(Val_unit);
}

}
