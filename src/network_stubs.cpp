#include <curl/curl.h>
#include <stdio.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <vector>

#include "download.h"

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

namespace {

size_t write_to_file(char* data, size_t size, size_t count, void* file) {
  return fwrite(data, size, count, static_cast<FILE*>(file)) * size;
}

std::mutex shared;
std::map<int, std::shared_ptr<std::atomic<bool>>> downloads;
int last_download = 0;
std::string program = "guitype";

std::vector<CURL*> idle;

CURL* take_curl() {
  std::lock_guard<std::mutex> guard(shared);
  if (idle.empty()) return curl_easy_init();
  CURL* curl = idle.back();
  idle.pop_back();
  return curl;
}

void leave_curl(CURL* curl) {
  constexpr size_t kMostIdle = 8;
  curl_easy_reset(curl);
  std::lock_guard<std::mutex> guard(shared);
  if (idle.size() < kMostIdle)
    idle.push_back(curl);
  else
    curl_easy_cleanup(curl);
}

int stop_if_cancelled(void* cancelled, curl_off_t, curl_off_t, curl_off_t, curl_off_t) {
  return static_cast<std::atomic<bool>*>(cancelled)->load();
}

constexpr int kTries = 3;

enum Outcome { kFetched, kNotFound };

}

void name_downloads(std::string agent) {
  std::replace(agent.begin(), agent.end(), ' ', '-');
  std::lock_guard<std::mutex> guard(shared);
  program = std::move(agent);
}

extern "C" {

value gui_download_begin(value unit) {
  std::lock_guard<std::mutex> guard(shared);
  downloads[++last_download] = std::make_shared<std::atomic<bool>>(false);
  return Val_int(last_download);
}

value gui_download_cancel(value id) {
  std::lock_guard<std::mutex> guard(shared);
  auto found = downloads.find(Int_val(id));
  if (found != downloads.end()) found->second->store(true);
  return Val_unit;
}

value gui_download(value id_value, value url_value, value path_value, value timeout_value) {
  CAMLparam4(id_value, url_value, path_value, timeout_value);
  CAMLlocal2(r, text);
  std::string url = String_val(url_value), path = String_val(path_value);
  long timeout = Long_val(timeout_value);
  int id = Int_val(id_value);
  std::shared_ptr<std::atomic<bool>> cancelled;
  std::string agent;
  {
    std::lock_guard<std::mutex> guard(shared);
    cancelled = downloads[id];
    agent = program;
  }
  caml_release_runtime_system();
  static std::once_flag initialized;
  std::call_once(initialized, [] { curl_global_init(CURL_GLOBAL_DEFAULT); });
  std::string partial = path + "." + std::to_string(id) + ".part", error;
  int outcome = kFetched;
  FILE* file = fopen(partial.c_str(), "wb");
  if (file == nullptr) {
    error = partial + ": cannot be written";
  } else {
    CURL* curl = take_curl();
    curl_easy_setopt(curl, CURLOPT_URL, url.c_str());
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, write_to_file);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, file);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(curl, CURLOPT_USERAGENT, agent.c_str());
    curl_easy_setopt(curl, CURLOPT_NOPROGRESS, 0L);
    curl_easy_setopt(curl, CURLOPT_XFERINFOFUNCTION, stop_if_cancelled);
    curl_easy_setopt(curl, CURLOPT_XFERINFODATA, cancelled.get());
    auto started = std::chrono::steady_clock::now();
    CURLcode result = CURLE_OK;
    for (int tries = 0; tries < kTries; tries++) {
      auto since = std::chrono::steady_clock::now() - started;
      long left = timeout - std::chrono::duration_cast<std::chrono::seconds>(since).count();
      if (left <= 0) break;
      curl_easy_setopt(curl, CURLOPT_TIMEOUT, left);
      if (tries > 0) curl_easy_setopt(curl, CURLOPT_DNS_CACHE_TIMEOUT, 0L);
      result = curl_easy_perform(curl);
      if (result != CURLE_COULDNT_RESOLVE_HOST && result != CURLE_COULDNT_CONNECT) break;
      if (cancelled->load()) break;
    }
    long status = 0;
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status);
    leave_curl(curl);
    fclose(file);
    if (result != CURLE_OK)
      error = curl_easy_strerror(result);
    else if (status == 404 || status == 410)
      outcome = kNotFound;
    else if (status != 200 && !(status == 0 && url.rfind("file:", 0) == 0))
      error = "the server answered " + std::to_string(status);
    if (!error.empty() || outcome == kNotFound)
      remove(partial.c_str());
    else if (rename(partial.c_str(), path.c_str()) != 0)
      error = path + ": cannot be written";
  }
  {
    std::lock_guard<std::mutex> guard(shared);
    downloads.erase(id);
  }
  caml_acquire_runtime_system();
  if (error.empty()) {
    r = caml_alloc_small(1, 0);
    Field(r, 0) = Val_int(outcome);
  } else {
    text = caml_copy_string((url + ": " + error).c_str());
    r = caml_alloc_small(1, 1);
    Field(r, 0) = text;
  }
  CAMLreturn(r);
}

}
