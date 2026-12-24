#pragma once

#include <iterator>
#include <map>
#include <memory>
#include <mutex>

namespace sharing {

template <class Key, class Thing>
class Shared {
 public:
  template <class Make>
  std::shared_ptr<Thing> Get(const Key& key, Make make) {
    std::lock_guard<std::mutex> guard(lock_);
    auto found = held_.find(key);
    if (found != held_.end())
      if (std::shared_ptr<Thing> thing = found->second.lock()) return thing;
    for (auto it = held_.begin(); it != held_.end();)
      it = it->second.expired() ? held_.erase(it) : std::next(it);
    std::shared_ptr<Thing> made = make();
    if (made != nullptr) held_[key] = made;
    return made;
  }

  template <class See>
  void Each(See see) {
    std::lock_guard<std::mutex> guard(lock_);
    for (auto& [key, held] : held_)
      if (std::shared_ptr<Thing> thing = held.lock()) see(key, *thing);
  }

 private:
  std::mutex lock_;
  std::map<Key, std::weak_ptr<Thing>> held_;
};

}
