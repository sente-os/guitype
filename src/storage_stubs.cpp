#include <Application.h>
#include <Beep.h>
#include <Directory.h>
#include <Entry.h>
#include <FindDirectory.h>
#include <MediaFiles.h>
#include <Messenger.h>
#include <Node.h>
#include <Notification.h>
#include <OS.h>
#include <Path.h>
#include <Roster.h>
#include <String.h>
#include <Volume.h>
#include <fs_info.h>

#include <string>
#include <thread>
#include <vector>

#include "answer.h"
#include "fields.h"

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

namespace {

const uint32 kNamed = 'GTnm';
const char* const kName = "guitype:name";

void name_message(value name, BMessage& message) {
  if (caml_string_length(name) != 4) {
    message.what = kNamed;
    message.AddString(kName, String_val(name));
    return;
  }
  message.what = 0;
  for (int i = 0; i < 4; i++) message.what = message.what << 8 | Byte_u(name, i);
}

}

extern "C" {

value gui_received_name(BMessage& message) {
  BString name;
  if (message.what == kNamed && message.FindString(kName, &name) == B_OK) {
    message.RemoveName(kName);
    return caml_copy_string(name.String());
  }
  char code[4];
  for (int i = 0; i < 4; i++) code[i] = static_cast<char>(message.what >> (24 - 8 * i));
  return caml_alloc_initialized_string(4, code);
}

value gui_received_fields(const BMessage& message) { return message_to_ocaml(message); }

value gui_message_send(value id, value name, value fields) {
  CAMLparam3(id, name, fields);
  BMessage message;
  message_of_ocaml(fields, message);
  name_message(name, message);
  std::string to(String_val(id));
  caml_release_runtime_system();
  status_t status = B_OK;
  if (!be_roster->IsRunning(to.c_str())) {
    status = be_roster->Launch(to.c_str());
    if (status == B_ALREADY_RUNNING) status = B_OK;
  }
  BMessenger target;
  if (status == B_OK) {
    for (int i = 0; i < 50; i++) {
      target = BMessenger(to.c_str(), -1, &status);
      if (status == B_OK) break;
      snooze(100000);
    }
  }
  if (status == B_OK) status = target.SendMessage(&message, be_app_messenger, 5000000);
  caml_acquire_runtime_system();
  if (status != B_OK) CAMLreturn(failure(to, status));
  CAMLreturn(ok_unit());
}

value gui_message_reply(value sender, value name, value fields) {
  CAMLparam3(sender, name, fields);
  BMessage holder;
  BMessenger target;
  status_t status = holder.Unflatten(String_val(sender));
  if (status == B_OK) status = holder.FindMessenger("to", &target);
  BMessage message;
  message_of_ocaml(fields, message);
  name_message(name, message);
  caml_release_runtime_system();
  if (status == B_OK) status = target.SendMessage(&message, be_app_messenger, 5000000);
  caml_acquire_runtime_system();
  if (status != B_OK) CAMLreturn(failure("the program that asked", status));
  CAMLreturn(ok_unit());
}

value gui_folder_find(value kind) {
  CAMLparam1(kind);
  static const directory_which folders[] = {B_USER_SETTINGS_DIRECTORY, B_USER_CACHE_DIRECTORY,
                                            B_USER_NONPACKAGED_DATA_DIRECTORY,
                                            B_SYSTEM_DATA_DIRECTORY, B_USER_DIRECTORY};
  static const char* const names[] = {"the settings folder", "the cache folder", "the data folder",
                                      "the system's data folder", "the home folder"};
  int which = Int_val(kind);
  BPath path;
  status_t status = find_directory(folders[which], &path, which < 3);
  if (status != B_OK) CAMLreturn(failure(names[which], status));
  CAMLreturn(ok(caml_copy_string(path.Path())));
}

value gui_installation_find(value unit) {
  CAMLparam1(unit);
  char path[B_PATH_NAME_LENGTH];
  status_t status = find_path(B_APP_IMAGE_SYMBOL, B_FIND_PATH_INSTALLATION_LOCATION_DIRECTORY,
                              nullptr, path, sizeof(path));
  if (status != B_OK) CAMLreturn(failure("the folder the program is installed in", status));
  CAMLreturn(ok(caml_copy_string(path)));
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
  BMediaFiles files;
  status_t status = files.RewindRefs(BMediaFiles::B_SOUNDS);
  if (status != B_OK) CAMLreturn(failure(String_val(name), status));
  BString listed;
  while (files.GetNextRef(&listed) == B_OK)
    if (listed == String_val(name)) CAMLreturn(ok_unit());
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
  std::thread([event = std::string(String_val(name))] {
    system_beep(event.c_str());
  }).detach();
  CAMLreturn(ok_unit());
}

value gui_free_space(value path) {
  CAMLparam1(path);
  CAMLlocal1(r);
  fs_info info;
  dev_t device = dev_for_path(String_val(path));
  if (device < 0 || fs_stat_dev(device, &info) != 0) CAMLreturn(Val_int(0));
  r = caml_alloc_small(1, 0);
  Field(r, 0) = Val_long(info.free_blocks * info.block_size);
  CAMLreturn(r);
}

value gui_program_installed(value signature) {
  CAMLparam1(signature);
  entry_ref ref;
  CAMLreturn(Val_bool(be_roster->FindApp(String_val(signature), &ref) == B_OK));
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
