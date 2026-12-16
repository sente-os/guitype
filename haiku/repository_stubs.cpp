#include <package/AddRepositoryRequest.h>
#include <package/Context.h>
#include <package/DropRepositoryRequest.h>
#include <package/PackageRoster.h>
#include <package/RefreshRepositoryRequest.h>
#include <package/RepositoryConfig.h>

#include <string>

#include "answer.h"

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

namespace {

using namespace BPackageKit;

struct Yes : BDecisionProvider {
  bool YesNoDecisionNeeded(const BString&, const BString&, const BString&, const BString&,
                           const BString&) override {
    return true;
  }
};

struct Unheard : BSupportKit::BJobStateListener {};

std::string run(BRequest& request, const std::string& what) {
  status_t status = request.InitCheck();
  if (status == B_OK) status = request.Process();
  return status == B_OK ? "" : reason(what, status);
}

std::string refresh(const BContext& context, const BString& name) {
  BPackageRoster roster;
  BRepositoryConfig config;
  status_t status = roster.GetRepositoryConfig(name, &config);
  if (status != B_OK) return reason(std::string("reading ") + name.String(), status);
  BRefreshRepositoryRequest request(context, config);
  return run(request, std::string("refreshing ") + name.String());
}

}

extern "C" {

value package_kit_refresh(value name) {
  CAMLparam1(name);
  BString repository(String_val(name));
  caml_release_runtime_system();
  std::string error;
  {
    Yes yes;
    Unheard unheard;
    BContext context(yes, unheard);
    error = refresh(context, repository);
  }
  caml_acquire_runtime_system();
  CAMLreturn(error.empty() ? ok_unit() : refused(error));
}

value package_kit_add_repository(value url) {
  CAMLparam1(url);
  CAMLlocal1(name);
  BString base_url(String_val(url));
  caml_release_runtime_system();
  std::string error;
  BString added;
  {
    Yes yes;
    Unheard unheard;
    BContext context(yes, unheard);
    AddRepositoryRequest request(context, base_url, false);
    error = run(request, std::string("adding ") + base_url.String());
    if (error.empty()) {
      added = request.RepositoryName();
      error = refresh(context, added);
    }
  }
  caml_acquire_runtime_system();
  if (!error.empty()) CAMLreturn(refused(error));
  name = caml_copy_string(added.String());
  CAMLreturn(ok(name));
}

value package_kit_drop_repository(value name) {
  CAMLparam1(name);
  BString repository(String_val(name));
  caml_release_runtime_system();
  std::string error;
  {
    Yes yes;
    Unheard unheard;
    BContext context(yes, unheard);
    DropRepositoryRequest request(context, repository);
    error = run(request, std::string("removing ") + repository.String());
  }
  caml_acquire_runtime_system();
  CAMLreturn(error.empty() ? ok_unit() : refused(error));
}

}
