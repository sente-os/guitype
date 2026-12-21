#include <AppFileInfo.h>
#include <Autolock.h>
#include <Bitmap.h>
#include <BitmapStream.h>
#include <DataIO.h>
#include <Deskbar.h>
#include <Entry.h>
#include <File.h>
#include <FindDirectory.h>
#include <Font.h>
#include <InterfaceDefs.h>
#include <Looper.h>
#include <Mime.h>
#include <Node.h>
#include <NodeInfo.h>
#include <NodeMonitor.h>
#include <OS.h>
#include <Path.h>
#include <Roster.h>
#include <String.h>
#include <TranslationUtils.h>
#include <TranslatorFormats.h>
#include <TranslatorRoster.h>
#include <TypeConstants.h>
#include <View.h>
#include <errno.h>
#include <fs_attr.h>
#include <fs_index.h>
#include <fs_info.h>
#include <math.h>
#include <time.h>

#include <algorithm>
#include <map>
#include <string>
#include <vector>

#include <storage/PathMonitor.h>

#include "answer.h"
#include "fields.h"
#include "picture.h"

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

namespace {

enum Raw { kString, kInt32, kInt64, kTime };

type_code index_type(int32 kind) {
  return kind == kString ? B_STRING_TYPE : kind == kInt32 ? B_INT32_TYPE : B_INT64_TYPE;
}

type_code attribute_type(int32 kind) {
  return kind == kString ? B_STRING_TYPE
         : kind == kInt32 ? B_INT32_TYPE
         : kind == kInt64 ? B_INT64_TYPE
                          : B_TIME_TYPE;
}

}

extern "C" {

value gui_app_file_set_signature(value path, value signature) {
  CAMLparam2(path, signature);
  BFile file(String_val(path), B_READ_WRITE);
  status_t status = file.InitCheck();
  if (status == B_OK) {
    BAppFileInfo info(&file);
    status = info.InitCheck();
    if (status == B_OK) status = info.SetSignature(String_val(signature));
  }
  if (status != B_OK) CAMLreturn(failure(String_val(path), status));
  CAMLreturn(ok_unit());
}

value gui_app_file_is_background(value path) {
  CAMLparam1(path);
  BFile file(String_val(path), B_READ_ONLY);
  BAppFileInfo info(&file);
  uint32 flags = 0;
  bool background = file.InitCheck() == B_OK && info.InitCheck() == B_OK &&
                    info.GetAppFlags(&flags) == B_OK && (flags & B_BACKGROUND_APP) != 0;
  CAMLreturn(Val_bool(background));
}

static const char* kThumbnail = "Media:Thumbnail";
static const char* kThumbnailTime = "Media:Thumbnail:CreationTime";
static const float kThumbnailPixels = 128;

value gui_thumbnail_valid(value path) {
  CAMLparam1(path);
  BNode node(String_val(path));
  time_t modified;
  int64 created;
  attr_info info;
  bool valid = node.InitCheck() == B_OK && node.GetModificationTime(&modified) == B_OK &&
               node.ReadAttr(kThumbnailTime, B_TIME_TYPE, 0, &created, sizeof(created)) ==
                   sizeof(created) &&
               created > modified && node.GetAttrInfo(kThumbnail, &info) == B_OK;
  CAMLreturn(Val_bool(valid));
}

static status_t set_thumbnail(const std::string& path, const std::string& picture,
                              std::string* failed) {
  *failed = path;
  BNode node(path.c_str());
  status_t status = node.InitCheck();
  if (status != B_OK) return status;
  BBitmap* image = BTranslationUtils::GetBitmapFile(picture.c_str());
  if (image == nullptr) {
    *failed = picture;
    return B_NO_TRANSLATOR;
  }
  BRect source = image->Bounds();
  float scale = std::min(kThumbnailPixels / (source.Width() + 1),
                         kThumbnailPixels / (source.Height() + 1));
  BRect bounds(0, 0, roundf((source.Width() + 1) * scale) - 1,
               roundf((source.Height() + 1) * scale) - 1);
  BBitmap* thumb = new BBitmap(bounds, B_BITMAP_ACCEPTS_VIEWS, B_RGBA32);
  BView* view = new BView(bounds, "thumbnail", 0, 0);
  thumb->AddChild(view);
  if (thumb->Lock()) {
    view->SetHighColor(0, 0, 0, 0);
    view->FillRect(bounds);
    draw_picture(view, thumb, image, bounds);
    thumb->RemoveChild(view);
    thumb->Unlock();
  }
  delete view;
  delete image;
  BBitmapStream stream(thumb);
  BMallocIO webp;
  status = BTranslatorRoster::Default()->Translate(&stream, nullptr, nullptr, &webp,
                                                   B_WEBP_FORMAT);
  BBitmap* back = nullptr;
  stream.DetachBitmap(&back);
  delete back;
  if (status != B_OK) {
    *failed = "WebP of " + picture;
    return status;
  }
  ssize_t written = node.WriteAttr(kThumbnail, B_RAW_TYPE, 0, webp.Buffer(), webp.BufferLength());
  if (written < 0) return written;
  time_t modified = 0;
  node.GetModificationTime(&modified);
  int64 created = std::max<int64>(real_time_clock(), (int64)modified + 1);
  written = node.WriteAttr(kThumbnailTime, B_TIME_TYPE, 0, &created, sizeof(created));
  if (written < 0) return written;
  return B_OK;
}

value gui_thumbnail_set(value path, value picture) {
  CAMLparam2(path, picture);
  std::string file = String_val(path), from = String_val(picture), failed;
  caml_release_runtime_system();
  status_t status = set_thumbnail(file, from, &failed);
  caml_acquire_runtime_system();
  if (status != B_OK) CAMLreturn(failure(failed, status));
  CAMLreturn(ok_unit());
}

// The tray's items added, each kept while its program runs. Deskbar drops an
// item when the add-on it was made from is replaced, as an update of the
// program's package replaces it, and the program runs on without it: when the
// file at an item's path is another, the item is made again from it, the old
// one first taken out by name, so the end is the same whichever of the two
// Deskbar hears of first.
class TrayKeeper : public BLooper {
 public:
  static TrayKeeper* Get() {
    static TrayKeeper* keeper = [] {
      TrayKeeper* made = new TrayKeeper();
      made->Run();
      return made;
    }();
    return keeper;
  }

  void Keep(const std::string& name, const std::string& path, const node_ref& node) {
    BAutolock lock(this);
    auto known = items_.find(name);
    if (known != items_.end() && known->second.path != path)
      BPrivate::BPathMonitor::StopWatching(known->second.path.c_str(), BMessenger(this));
    items_[name] = {path, node};
    BPrivate::BPathMonitor::StartWatching(path.c_str(), B_WATCH_NAME, BMessenger(this));
  }

  void Forget(const std::string& name) {
    BAutolock lock(this);
    auto known = items_.find(name);
    if (known == items_.end()) return;
    BPrivate::BPathMonitor::StopWatching(known->second.path.c_str(), BMessenger(this));
    items_.erase(known);
  }

  void MessageReceived(BMessage* message) override {
    if (message->what != B_PATH_MONITOR) return BLooper::MessageReceived(message);
    for (auto& [name, item] : items_) {
      node_ref now;
      if (BEntry(item.path.c_str()).GetNodeRef(&now) != B_OK || now == item.node) continue;
      BDeskbar deskbar;
      if (deskbar.HasItem(name.c_str())) deskbar.RemoveItem(name.c_str());
      entry_ref ref;
      if (get_ref_for_path(item.path.c_str(), &ref) == B_OK && deskbar.AddItem(&ref) == B_OK)
        item.node = now;
    }
  }

 private:
  TrayKeeper() : BLooper("Deskbar items") {}

  struct Item {
    std::string path;
    node_ref node;
  };
  std::map<std::string, Item> items_;
};

value gui_deskbar_add(value name, value path) {
  CAMLparam2(name, path);
  std::string item = String_val(name), file = String_val(path);
  BDeskbar deskbar;
  entry_ref ref;
  node_ref node;
  status_t status = get_ref_for_path(file.c_str(), &ref);
  if (status == B_OK) status = BEntry(&ref).GetNodeRef(&node);
  if (status == B_OK && !deskbar.HasItem(item.c_str())) status = deskbar.AddItem(&ref);
  if (status != B_OK) CAMLreturn(failure(file, status));
  TrayKeeper::Get()->Keep(item, file, node);
  CAMLreturn(ok_unit());
}

value gui_attribute_remove(value path, value name) {
  CAMLparam2(path, name);
  BNode node(String_val(path));
  status_t status = node.InitCheck();
  if (status == B_OK) status = node.RemoveAttr(String_val(name));
  if (status != B_OK && status != B_ENTRY_NOT_FOUND)
    CAMLreturn(failure(String_val(path), status));
  CAMLreturn(ok_unit());
}

value gui_deskbar_remove(value name) {
  CAMLparam1(name);
  TrayKeeper::Get()->Forget(String_val(name));
  BDeskbar deskbar;
  if (!deskbar.HasItem(String_val(name))) CAMLreturn(ok_unit());
  status_t status = deskbar.RemoveItem(String_val(name));
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  CAMLreturn(ok_unit());
}

value gui_deskbar_frame(value unit) {
  CAMLparam1(unit);
  CAMLlocal1(frame);
  BRect rect = BDeskbar().Frame();
  frame = caml_alloc(4, 0);
  Store_field(frame, 0, caml_copy_double(rect.left));
  Store_field(frame, 1, caml_copy_double(rect.top));
  Store_field(frame, 2, caml_copy_double(rect.right));
  Store_field(frame, 3, caml_copy_double(rect.bottom));
  CAMLreturn(frame);
}

value gui_message_read(value path) {
  CAMLparam1(path);
  CAMLlocal1(fields);
  BFile file(String_val(path), B_READ_ONLY);
  BMessage message;
  status_t status = file.InitCheck();
  if (status == B_OK) status = message.Unflatten(&file);
  if (status != B_OK) CAMLreturn(failure(String_val(path), status));
  fields = message_to_ocaml(message);
  CAMLreturn(ok(fields));
}

value gui_message_write(value path, value fields) {
  CAMLparam2(path, fields);
  BMessage message;
  message_of_ocaml(fields, message);
  BFile file(String_val(path), B_WRITE_ONLY | B_CREATE_FILE | B_ERASE_FILE);
  status_t status = file.InitCheck();
  if (status == B_OK) status = message.Flatten(&file);
  if (status != B_OK) CAMLreturn(failure(String_val(path), status));
  CAMLreturn(ok_unit());
}

value gui_attribute_read(value path, value name) {
  CAMLparam2(path, name);
  CAMLlocal3(some, raw, field);
  BNode node(String_val(path));
  attr_info info;
  if (node.InitCheck() != B_OK || node.GetAttrInfo(String_val(name), &info) != B_OK)
    CAMLreturn(Val_none);
  switch (info.type) {
    case B_STRING_TYPE:
    case B_MIME_STRING_TYPE: {
      BString text;
      if (node.ReadAttrString(String_val(name), &text) != B_OK) CAMLreturn(Val_none);
      field = caml_copy_string(text.String());
      raw = caml_alloc_small(1, kString);
      break;
    }
    case B_INT32_TYPE: {
      int32 n;
      if (node.ReadAttr(String_val(name), B_INT32_TYPE, 0, &n, sizeof(n)) != sizeof(n))
        CAMLreturn(Val_none);
      field = caml_copy_int32(n);
      raw = caml_alloc_small(1, kInt32);
      break;
    }
    case B_INT64_TYPE:
    case B_TIME_TYPE: {
      int64 n = 0;
      if (info.type == B_TIME_TYPE) {
        time_t t;
        if (node.ReadAttr(String_val(name), B_TIME_TYPE, 0, &t, sizeof(t)) != sizeof(t))
          CAMLreturn(Val_none);
        n = t;
      } else if (node.ReadAttr(String_val(name), B_INT64_TYPE, 0, &n, sizeof(n)) != sizeof(n)) {
        CAMLreturn(Val_none);
      }
      field = caml_copy_int64(n);
      raw = caml_alloc_small(1, info.type == B_TIME_TYPE ? kTime : kInt64);
      break;
    }
    default:
      CAMLreturn(Val_none);
  }
  Field(raw, 0) = field;
  some = caml_alloc_some(raw);
  CAMLreturn(some);
}

value gui_attribute_copy(value from, value into, value name) {
  CAMLparam3(from, into, name);
  BNode source(String_val(from)), target(String_val(into));
  status_t status = source.InitCheck();
  if (status != B_OK) CAMLreturn(failure(String_val(from), status));
  if ((status = target.InitCheck()) != B_OK) CAMLreturn(failure(String_val(into), status));
  attr_info info;
  if ((status = source.GetAttrInfo(String_val(name), &info)) != B_OK)
    CAMLreturn(failure(std::string(String_val(name)) + " of " + String_val(from), status));
  std::vector<char> bytes(info.size);
  ssize_t n = source.ReadAttr(String_val(name), info.type, 0, bytes.data(), bytes.size());
  if (n < 0) CAMLreturn(failure(std::string(String_val(name)) + " of " + String_val(from), n));
  n = target.WriteAttr(String_val(name), info.type, 0, bytes.data(), n);
  if (n < 0) CAMLreturn(failure(std::string(String_val(name)) + " of " + String_val(into), n));
  CAMLreturn(ok_unit());
}

value gui_attribute_write(value path, value name, value raw) {
  CAMLparam3(path, name, raw);
  BNode node(String_val(path));
  status_t status = node.InitCheck();
  if (status != B_OK) CAMLreturn(failure(String_val(path), status));
  ssize_t written;
  value field = Field(raw, 0);
  switch (Tag_val(raw)) {
    case kString: {
      BString text(String_val(field));
      written = node.WriteAttrString(String_val(name), &text);
      break;
    }
    case kInt32: {
      int32 n = Int32_val(field);
      written = node.WriteAttr(String_val(name), B_INT32_TYPE, 0, &n, sizeof(n));
      break;
    }
    case kInt64: {
      int64 n = Int64_val(field);
      written = node.WriteAttr(String_val(name), B_INT64_TYPE, 0, &n, sizeof(n));
      break;
    }
    default: {
      time_t t = Int64_val(field);
      written = node.WriteAttr(String_val(name), B_TIME_TYPE, 0, &t, sizeof(t));
      break;
    }
  }
  if (written < 0)
    CAMLreturn(failure(std::string(String_val(name)) + " of " + String_val(path), written));
  CAMLreturn(ok_unit());
}

value gui_type_install(value name, value description, value long_description, value app,
                       value attributes) {
  CAMLparam5(name, description, long_description, app, attributes);
  BMimeType type(String_val(name));
  status_t status = type.InitCheck();
  if (status == B_OK && !type.IsInstalled()) status = type.Install();
  if (status == B_OK) status = type.SetShortDescription(String_val(description));
  if (status == B_OK && caml_string_length(long_description) > 0)
    status = type.SetLongDescription(String_val(long_description));
  if (status == B_OK) status = type.SetPreferredApp(String_val(app));
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  float em = be_plain_font != nullptr ? be_plain_font->Size() : 12;
  BMessage info;
  mlsize_t count = Wosize_val(attributes);
  for (mlsize_t i = 0; i < count; i++) {
    value a = Field(attributes, i);
    int32 kind = Int_val(Field(a, 2));
    info.AddString("attr:name", String_val(Field(a, 0)));
    info.AddString("attr:public_name", String_val(Field(a, 1)));
    info.AddInt32("attr:type", attribute_type(kind));
    info.AddBool("attr:viewable", Bool_val(Field(a, 3)));
    info.AddBool("attr:editable", false);
    info.AddBool("attr:extra", false);
    info.AddInt32("attr:width", (int32)(Double_val(Field(a, 4)) * em));
    info.AddInt32("attr:alignment", kind == kString ? B_ALIGN_LEFT : B_ALIGN_RIGHT);
  }
  status = type.SetAttrInfo(&info);
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  BPath home;
  status = find_directory(B_USER_DIRECTORY, &home);
  if (status != B_OK) CAMLreturn(failure("the home folder", status));
  dev_t device = dev_for_path(home.Path());
  for (mlsize_t i = 0; i < count; i++) {
    value a = Field(attributes, i);
    if (!Bool_val(Field(a, 5))) continue;
    if (fs_create_index(device, String_val(Field(a, 0)), index_type(Int_val(Field(a, 2))), 0) != 0 &&
        errno != B_FILE_EXISTS)
      CAMLreturn(failure(std::string("the index of ") + String_val(Field(a, 0)), errno));
  }
  CAMLreturn(ok_unit());
}

value gui_type_install_bytecode(value* argv, int argc) {
  return gui_type_install(argv[0], argv[1], argv[2], argv[3], argv[4]);
}

value gui_type_set_rule(value name, value rule) {
  CAMLparam2(name, rule);
  status_t status = BMimeType(String_val(name)).SetSnifferRule(String_val(rule));
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  CAMLreturn(ok_unit());
}

value gui_type_claim(value name, value app) {
  CAMLparam2(name, app);
  BMimeType type(String_val(name));
  status_t status = type.InitCheck();
  if (status == B_OK && !type.IsInstalled()) status = type.Install();
  char opener[B_MIME_TYPE_LENGTH];
  entry_ref program;
  if (status == B_OK && (type.GetPreferredApp(opener) != B_OK ||
                         be_roster->FindApp(opener, &program) != B_OK))
    status = type.SetPreferredApp(String_val(app));
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  CAMLreturn(ok_unit());
}

value gui_type_opener(value name) {
  CAMLparam1(name);
  char opener[B_MIME_TYPE_LENGTH];
  if (BMimeType(String_val(name)).GetPreferredApp(opener) != B_OK) CAMLreturn(Val_none);
  CAMLreturn(caml_alloc_some(caml_copy_string(opener)));
}

value gui_type_set_opener(value name, value app) {
  CAMLparam2(name, app);
  BMimeType type(String_val(name));
  status_t status = type.InitCheck();
  if (status == B_OK && !type.IsInstalled()) status = type.Install();
  if (status == B_OK) status = type.SetPreferredApp(String_val(app));
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  CAMLreturn(ok_unit());
}

value gui_type_of_file(value path) {
  CAMLparam1(path);
  BNode node(String_val(path));
  char name[B_MIME_TYPE_LENGTH];
  if (node.InitCheck() != B_OK) CAMLreturn(Val_none);
  if (BNodeInfo(&node).GetType(name) == B_OK)
    CAMLreturn(caml_alloc_some(caml_copy_string(name)));
  entry_ref ref;
  BMimeType type;
  if (get_ref_for_path(String_val(path), &ref) != B_OK ||
      BMimeType::GuessMimeType(&ref, &type) != B_OK)
    CAMLreturn(Val_none);
  CAMLreturn(caml_alloc_some(caml_copy_string(type.Type())));
}

value gui_type_set(value path, value name) {
  CAMLparam2(path, name);
  BNode node(String_val(path));
  status_t status = node.InitCheck();
  if (status == B_OK) status = BNodeInfo(&node).SetType(String_val(name));
  if (status != B_OK) CAMLreturn(failure(String_val(path), status));
  CAMLreturn(ok_unit());
}

}
