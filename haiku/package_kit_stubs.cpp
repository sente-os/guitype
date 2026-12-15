#include <package/PackageInfo.h>
#include <package/PackageInfoSet.h>
#include <package/PackageResolvable.h>
#include <package/PackageRoster.h>
#include <package/PackageVersion.h>
#include <package/RepositoryCache.h>
#include <package/RepositoryConfig.h>
#include <StringList.h>

#include <string>
#include <vector>

#include "answer.h"
#include "lists.h"

extern "C" {
#include <caml/alloc.h>
#include <caml/memory.h>
#include <caml/mlvalues.h>
#include <caml/threads.h>
}

using namespace BPackageKit;

namespace {

struct Package {
  std::string name, version, summary, description;
  std::vector<std::string> urls;
  std::vector<std::string> provides;
  std::vector<std::string> copyrights;
  std::vector<std::string> licenses;
};

struct Repository {
  std::string name, base_url, identifier;
  std::vector<Package> packages;
};

Package package_of(const BPackageInfo& info) {
  Package p{info.Name().String(), info.Version().ToString().String(), info.Summary().String(),
            info.Description().String(), {}, {}};
  const BStringList& urls = info.URLList();
  for (int32 i = 0; i < urls.CountStrings(); i++) p.urls.push_back(urls.StringAt(i).String());
  const auto& provides = info.ProvidesList();
  for (int32 i = 0; i < provides.CountItems(); i++)
    p.provides.push_back(provides.ItemAt(i)->Name().String());
  const BStringList& copyrights = info.CopyrightList();
  for (int32 i = 0; i < copyrights.CountStrings(); i++)
    p.copyrights.push_back(copyrights.StringAt(i).String());
  const BStringList& licenses = info.LicenseList();
  for (int32 i = 0; i < licenses.CountStrings(); i++)
    p.licenses.push_back(licenses.StringAt(i).String());
  return p;
}

bool add_package(void* context, const BPackageInfo& info) {
  static_cast<std::vector<Package>*>(context)->push_back(package_of(info));
  return true;
}

value package_value(const Package& p) {
  CAMLparam0();
  CAMLlocal5(name, version, summary, description, urls);
  CAMLlocal4(provides, copyrights, licenses, record);
  name = caml_copy_string(p.name.c_str());
  version = caml_copy_string(p.version.c_str());
  summary = caml_copy_string(p.summary.c_str());
  description = caml_copy_string(p.description.c_str());
  urls = string_list(p.urls);
  provides = string_list(p.provides);
  copyrights = string_list(p.copyrights);
  licenses = string_list(p.licenses);
  record = caml_alloc_small(8, 0);
  Field(record, 0) = name;
  Field(record, 1) = version;
  Field(record, 2) = summary;
  Field(record, 3) = description;
  Field(record, 4) = urls;
  Field(record, 5) = provides;
  Field(record, 6) = copyrights;
  Field(record, 7) = licenses;
  CAMLreturn(record);
}

value package_list(const std::vector<Package>& packages) {
  CAMLparam0();
  CAMLlocal2(list, item);
  list = Val_emptylist;
  for (auto p = packages.rbegin(); p != packages.rend(); ++p) {
    item = package_value(*p);
    list = cons(item, list);
  }
  CAMLreturn(list);
}

value repository_list(const std::vector<Repository>& repositories) {
  CAMLparam0();
  CAMLlocal5(list, name, base_url, packages, record);
  CAMLlocal1(identifier);
  list = Val_emptylist;
  for (auto r = repositories.rbegin(); r != repositories.rend(); ++r) {
    name = caml_copy_string(r->name.c_str());
    base_url = caml_copy_string(r->base_url.c_str());
    identifier = caml_copy_string(r->identifier.c_str());
    packages = package_list(r->packages);
    record = caml_alloc_small(4, 0);
    Field(record, 0) = name;
    Field(record, 1) = base_url;
    Field(record, 2) = identifier;
    Field(record, 3) = packages;
    list = cons(record, list);
  }
  CAMLreturn(list);
}

}

extern "C" {

value package_kit_repositories(value unit) {
  CAMLparam1(unit);
  CAMLlocal1(v);
  std::vector<Repository> repositories;
  std::string error;
  caml_release_runtime_system();
  BPackageRoster roster;
  BStringList names;
  status_t status = roster.GetRepositoryNames(names);
  if (status != B_OK) error = reason("reading the repositories", status);
  for (int32 i = 0; error.empty() && i < names.CountStrings(); i++) {
    const BString& name = names.StringAt(i);
    Repository repository{name.String(), "", "", {}};
    BRepositoryConfig config;
    if (roster.GetRepositoryConfig(name, &config) == B_OK) {
      repository.base_url = config.BaseURL().String();
      repository.identifier = config.Identifier().String();
    }
    BRepositoryCache cache;
    if (roster.GetRepositoryCache(name, &cache) == B_OK) {
      status = cache.GetPackageInfos(add_package, &repository.packages);
      if (status != B_OK) error = reason("reading the cache of " + repository.name, status);
    }
    repositories.push_back(std::move(repository));
  }
  caml_acquire_runtime_system();
  if (!error.empty()) CAMLreturn(refused(error));
  v = repository_list(repositories);
  CAMLreturn(ok(v));
}

value package_kit_compare_versions(value a, value b) {
  CAMLparam2(a, b);
  BPackageVersion first(BString(String_val(a)));
  BPackageVersion second(BString(String_val(b)));
  int order = first.Compare(second);
  CAMLreturn(Val_int(order < 0 ? -1 : order > 0 ? 1 : 0));
}

value package_kit_files(value files) {
  CAMLparam1(files);
  std::vector<std::string> paths = strings_of(files);
  std::vector<Package> packages;
  caml_release_runtime_system();
  for (auto& path : paths) {
    BPackageInfo info;
    if (info.ReadFromPackageFile(path.c_str()) == B_OK && info.InitCheck() == B_OK)
      packages.push_back(package_of(info));
  }
  caml_acquire_runtime_system();
  CAMLreturn(package_list(packages));
}

value package_kit_installed(value unit) {
  CAMLparam1(unit);
  CAMLlocal1(v);
  std::vector<Package> packages;
  std::string error;
  caml_release_runtime_system();
  BPackageRoster roster;
  for (auto location : {B_PACKAGE_INSTALLATION_LOCATION_SYSTEM, B_PACKAGE_INSTALLATION_LOCATION_HOME}) {
    BPackageInfoSet infos;
    status_t status = roster.GetActivePackages(location, infos);
    if (status != B_OK) {
      error = reason("reading the installed packages", status);
      break;
    }
    BPackageInfoSet::Iterator it = infos.GetIterator();
    while (it.HasNext()) packages.push_back(package_of(*it.Next()));
  }
  caml_acquire_runtime_system();
  if (!error.empty()) CAMLreturn(refused(error));
  v = package_list(packages);
  CAMLreturn(ok(v));
}

}
