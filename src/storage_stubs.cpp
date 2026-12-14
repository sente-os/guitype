#include "picture.h"
#include <AppFileInfo.h>
#include <Bitmap.h>
#include <BitmapStream.h>
#include <DataIO.h>
#include <TranslationUtils.h>
#include <TranslatorFormats.h>
#include <TranslatorRoster.h>
#include <View.h>
#include <Deskbar.h>
#include <Directory.h>
#include <Entry.h>
#include <File.h>
#include <FindDirectory.h>
#include <Font.h>
#include <InterfaceDefs.h>
#include <Mime.h>
#include <Messenger.h>
#include <OS.h>
#include <Node.h>
#include <Notification.h>
#include <Beep.h>
#include <MediaFiles.h>
#include <NodeInfo.h>
#include <Path.h>
#include <Rect.h>
#include <Roster.h>
#include <String.h>
#include <TypeConstants.h>
#include <Volume.h>
#include <fs_attr.h>
#include <fs_index.h>
#include <string>
#include <thread>
#include <fs_info.h>

#include <errno.h>
#include <string.h>
#include <time.h>

#include <algorithm>
#include <string>
#include <vector>

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

namespace {

enum Raw { kString, kInt32, kInt64, kTime };

value ok_unit() {
  value r = caml_alloc_small(1, 0);
  Field(r, 0) = Val_unit;
  return r;
}

value ok(value v) {
  CAMLparam1(v);
  CAMLlocal1(r);
  r = caml_alloc_small(1, 0);
  Field(r, 0) = v;
  CAMLreturn(r);
}

value failure(const std::string& what, status_t status) {
  CAMLparam0();
  CAMLlocal2(r, text);
  text = caml_copy_string((what + ": " + strerror(status)).c_str());
  r = caml_alloc_small(1, 1);
  Field(r, 0) = text;
  CAMLreturn(r);
}

type_code index_type(int32 kind) {
  return kind == kString ? B_STRING_TYPE : kind == kInt32 ? B_INT32_TYPE : B_INT64_TYPE;
}

type_code attribute_type(int32 kind) {
  return kind == kString ? B_STRING_TYPE
         : kind == kInt32 ? B_INT32_TYPE
         : kind == kInt64 ? B_INT64_TYPE
                          : B_TIME_TYPE;
}

enum Field_kind { kFieldString, kFieldInt32, kFieldInt64, kFieldBool, kFieldFloat, kFieldRect,
                  kFieldMessage };

value message_to_ocaml(const BMessage& message) {
  CAMLparam0();
  CAMLlocal5(list, cell, pair, field, payload);
  CAMLlocal1(name_value);
  list = Val_emptylist;
  int32 count = message.CountNames(B_ANY_TYPE);
  for (int32 i = count - 1; i >= 0; i--) {
    char* name;
    type_code type;
    int32 values;
    if (message.GetInfo(B_ANY_TYPE, i, &name, &type, &values) != B_OK) continue;
    for (int32 j = values - 1; j >= 0; j--) {
      int tag;
      switch (type) {
        case B_STRING_TYPE: {
          const char* text;
          if (message.FindString(name, j, &text) != B_OK) continue;
          payload = caml_copy_string(text);
          tag = kFieldString;
          break;
        }
        case B_INT32_TYPE: {
          int32 n;
          if (message.FindInt32(name, j, &n) != B_OK) continue;
          payload = caml_copy_int32(n);
          tag = kFieldInt32;
          break;
        }
        case B_INT64_TYPE: {
          int64 n;
          if (message.FindInt64(name, j, &n) != B_OK) continue;
          payload = caml_copy_int64(n);
          tag = kFieldInt64;
          break;
        }
        case B_BOOL_TYPE: {
          bool b;
          if (message.FindBool(name, j, &b) != B_OK) continue;
          payload = Val_bool(b);
          tag = kFieldBool;
          break;
        }
        case B_FLOAT_TYPE: {
          float f;
          if (message.FindFloat(name, j, &f) != B_OK) continue;
          payload = caml_copy_double(f);
          tag = kFieldFloat;
          break;
        }
        case B_RECT_TYPE: {
          BRect r;
          if (message.FindRect(name, j, &r) != B_OK) continue;
          field = caml_alloc(4, kFieldRect);
          Store_field(field, 0, caml_copy_double(r.left));
          Store_field(field, 1, caml_copy_double(r.top));
          Store_field(field, 2, caml_copy_double(r.right));
          Store_field(field, 3, caml_copy_double(r.bottom));
          tag = -1;
          break;
        }
        case B_MESSAGE_TYPE: {
          BMessage inner;
          if (message.FindMessage(name, j, &inner) != B_OK) continue;
          payload = message_to_ocaml(inner);
          tag = kFieldMessage;
          break;
        }
        default:
          continue;
      }
      if (tag >= 0) {
        field = caml_alloc(1, tag);
        Store_field(field, 0, payload);
      }
      name_value = caml_copy_string(name);
      pair = caml_alloc_tuple(2);
      Store_field(pair, 0, name_value);
      Store_field(pair, 1, field);
      cell = caml_alloc(2, 0);
      Store_field(cell, 0, pair);
      Store_field(cell, 1, list);
      list = cell;
    }
  }
  CAMLreturn(list);
}

void message_of_ocaml(value list, BMessage& message) {
  for (value l = list; l != Val_emptylist; l = Field(l, 1)) {
    value pair = Field(l, 0);
    const char* name = String_val(Field(pair, 0));
    value field = Field(pair, 1);
    switch (Tag_val(field)) {
      case kFieldString:
        message.AddString(name, String_val(Field(field, 0)));
        break;
      case kFieldInt32:
        message.AddInt32(name, Int32_val(Field(field, 0)));
        break;
      case kFieldInt64:
        message.AddInt64(name, Int64_val(Field(field, 0)));
        break;
      case kFieldBool:
        message.AddBool(name, Bool_val(Field(field, 0)));
        break;
      case kFieldFloat:
        message.AddFloat(name, Double_val(Field(field, 0)));
        break;
      case kFieldRect:
        message.AddRect(name, BRect(Double_val(Field(field, 0)), Double_val(Field(field, 1)),
                                    Double_val(Field(field, 2)), Double_val(Field(field, 3))));
        break;
      default: {
        BMessage inner;
        message_of_ocaml(Field(field, 0), inner);
        message.AddMessage(name, &inner);
        break;
      }
    }
  }
}

}

extern "C" {

value gui_folder_find(value kind) {
  CAMLparam1(kind);
  static const directory_which folders[] = {B_USER_SETTINGS_DIRECTORY, B_USER_CACHE_DIRECTORY,
                                            B_USER_NONPACKAGED_DATA_DIRECTORY,
                                            B_SYSTEM_DATA_DIRECTORY, B_USER_DIRECTORY};
  int which = Int_val(kind);
  BPath path;
  find_directory(folders[which], &path, which < 3);
  CAMLreturn(caml_copy_string(path.Path() != nullptr ? path.Path() : ""));
}

value gui_trash_move(value path) {
  CAMLparam1(path);
  BString original(String_val(path));
  BEntry entry(original.String());
  entry_ref ref;
  BPath trash;
  status_t status = entry.GetRef(&ref);
  if (status == B_OK) {
    BVolume volume(ref.device);
    status = find_directory(B_TRASH_DIRECTORY, &trash, true, &volume);
  }
  if (status == B_OK) {
    BNode(&entry).WriteAttrString("_trk/original_path", &original);
    BDirectory folder(trash.Path());
    status = entry.MoveTo(&folder);
    if (status == B_FILE_EXISTS) {
      BString name;
      name.SetToFormat("%s %ld", ref.name, (long)real_time_clock());
      status = entry.MoveTo(&folder, name.String());
    }
  }
  if (status != B_OK) CAMLreturn(failure(original.String(), status));
  CAMLreturn(ok_unit());
}

value gui_tracker_show(value path) {
  CAMLparam1(path);
  BEntry entry(String_val(path));
  BEntry folder;
  entry_ref folder_ref;
  node_ref node;
  status_t status = entry.GetParent(&folder);
  if (status == B_OK) status = folder.GetRef(&folder_ref);
  if (status == B_OK) status = entry.GetNodeRef(&node);
  if (status == B_OK) {
    BMessage reveal(B_REFS_RECEIVED);
    reveal.AddRef("refs", &folder_ref);
    reveal.AddData("nodeRefToSelect", B_RAW_TYPE, &node, sizeof(node));
    status = BMessenger("application/x-vnd.Be-TRAK").SendMessage(&reveal);
  }
  if (status != B_OK) CAMLreturn(failure(String_val(path), status));
  CAMLreturn(ok_unit());
}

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

value gui_deskbar_add(value name, value path) {
  CAMLparam2(name, path);
  BDeskbar deskbar;
  if (deskbar.HasItem(String_val(name))) CAMLreturn(ok_unit());
  entry_ref ref;
  status_t status = get_ref_for_path(String_val(path), &ref);
  if (status == B_OK) status = deskbar.AddItem(&ref);
  if (status != B_OK) CAMLreturn(failure(String_val(path), status));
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

value gui_notification_show(value id, value title, value text, value opens) {
  CAMLparam4(id, title, text, opens);
  BNotification notification(B_INFORMATION_NOTIFICATION);
  notification.SetGroup(notification.SourceName());
  notification.SetTitle(String_val(title));
  notification.SetContent(String_val(text));
  if (caml_string_length(id) > 0) notification.SetMessageID(String_val(id));
  entry_ref ref;
  if (caml_string_length(opens) > 0 && get_ref_for_path(String_val(opens), &ref) == B_OK)
    notification.SetOnClickFile(&ref);
  status_t status = notification.Send();
  if (status != B_OK) CAMLreturn(failure(String_val(title), status));
  CAMLreturn(ok_unit());
}

value gui_sound_add(value name, value file) {
  CAMLparam2(name, file);
  // An event listed already keeps its sound, the person's choice, a file or
  // none: only a new one is given the program's.
  BMediaFiles files;
  status_t status = files.RewindRefs(BMediaFiles::B_SOUNDS);
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  BString listed;
  while (files.GetNextRef(&listed) == B_OK)
    if (listed == String_val(name)) CAMLreturn(ok_unit());
  // The media server lists the event but never replies, so this says
  // B_BAD_REPLY when it worked: Mail and the notification server pay it no
  // heed either.
  add_system_beep_event(String_val(name));
  entry_ref ref;
  status = get_ref_for_path(String_val(file), &ref);
  if (status == B_OK)
    status = files.SetRefFor(BMediaFiles::B_SOUNDS, String_val(name), ref);
  if (status != B_OK) CAMLreturn(failure(String_val(file), status));
  CAMLreturn(ok_unit());
}

value gui_sound_play(value name) {
  CAMLparam1(name);
  // system_beep waits for the add-on server, which makes a player the first
  // time an event plays: on a thread of its own it never holds up a window.
  // Its answer is not worth waiting for either, since the server replies
  // without the field it looks for, B_BAD_REPLY even when it played.
  std::thread([event = std::string(String_val(name))] {
    system_beep(event.c_str());
  }).detach();
  CAMLreturn(ok_unit());
}

value gui_deskbar_remove(value name) {
  CAMLparam1(name);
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
  dev_t device = dev_for_path("/boot/home");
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

value gui_program_activate(value signature) {
  CAMLparam1(signature);
  team_id team = be_roster->TeamFor(String_val(signature));
  CAMLreturn(Val_bool(team >= 0 && be_roster->ActivateApp(team) == B_OK));
}

value gui_program_start(value path, value arguments) {
  CAMLparam2(path, arguments);
  entry_ref ref;
  status_t status = get_ref_for_path(String_val(path), &ref);
  if (status == B_OK) {
    std::vector<std::string> strings;
    for (value l = arguments; l != Val_emptylist; l = Field(l, 1))
      strings.push_back(String_val(Field(l, 0)));
    std::vector<const char*> argv;
    for (const std::string& s : strings) argv.push_back(s.c_str());
    status = be_roster->Launch(&ref, (int)argv.size(), argv.empty() ? nullptr : argv.data());
  }
  if (status != B_OK && status != B_ALREADY_RUNNING)
    CAMLreturn(failure(String_val(path), status));
  CAMLreturn(ok_unit());
}

}
