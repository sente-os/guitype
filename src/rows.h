#pragma once

#include <algorithm>
#include <map>
#include <optional>
#include <vector>

namespace rows {

struct Range {
  int first, upto;

  bool operator==(const Range& other) const {
    return first == other.first && upto == other.upto;
  }
};

inline std::vector<Range> Together(Range a, Range b) {
  if (a.first >= a.upto) std::swap(a, b);
  if (a.first >= a.upto) return {};
  if (b.first >= b.upto) return {a};
  if (b.first < a.first) std::swap(a, b);
  if (b.first <= a.upto) return {{a.first, std::max(a.upto, b.upto)}};
  return {a, b};
}

class Rows {
 public:
  void Forget() {
    known_.clear();
    shorter_.clear();
  }

  void Learn(int row, float height) {
    bool is_first = known_.empty();
    auto [found, is_new] = known_.emplace(row, height);
    if (!is_new && found->second == height) return;
    bool lowers = !is_new && found->second == usual_;
    found->second = height;
    if (height <= usual_ && !lowers && !is_first) {
      if (height < usual_)
        shorter_[row] = usual_ - height;
      else
        shorter_.erase(row);
      return;
    }
    usual_ = 0;
    for (auto& [at, tall] : known_) usual_ = std::max(usual_, tall);
    shorter_.clear();
    for (auto& [at, tall] : known_)
      if (tall < usual_) shorter_[at] = usual_ - tall;
  }

  float Usual() const { return usual_; }

  float Tall(int row) const {
    auto found = shorter_.find(row);
    return found == shorter_.end() ? usual_ : usual_ - found->second;
  }

  float Top(int row, float spacing) const {
    float top = row * (usual_ + spacing);
    for (auto& [at, by] : shorter_) {
      if (at >= row) break;
      top -= by;
    }
    return top;
  }

  float Height(int count, float spacing) const {
    return count <= 0 ? 0 : Top(count, spacing) - spacing;
  }

  int At(float y, int count, float spacing) const {
    int low = 0, high = std::max(0, count - 1);
    while (low < high) {
      int middle = (low + high + 1) / 2;
      if (Top(middle, spacing) <= y)
        low = middle;
      else
        high = middle - 1;
    }
    return low;
  }

  Range Between(float top, float bottom, int count, float spacing) const {
    if (count <= 0 || bottom < 0 || top > Height(count, spacing)) return {0, 0};
    return {At(top, count, spacing), At(bottom, count, spacing) + 1};
  }

 private:
  std::map<int, float> known_, shorter_;
  float usual_ = 0;
};

class Places {
 public:
  void Set(const std::vector<std::optional<int>>& places) {
    places_ = places;
    laid_out_ = false;
    children_.clear();
    for (size_t child = 0; child < places.size(); child++)
      if (places[child]) children_[*places[child]] = child;
  }

  void LaidOut() { laid_out_ = true; }

  std::optional<int> Of(int child) const {
    return child < static_cast<int>(places_.size()) ? places_[child] : std::nullopt;
  }

  std::optional<int> Child(int index) const {
    auto found = children_.find(index);
    return found == children_.end() ? std::nullopt : std::optional<int>(found->second);
  }

  template <class Drawn>
  bool Shows(const Range& seen, Drawn drawn) const {
    if (seen.first >= seen.upto) return true;
    if (!laid_out_) return false;
    for (int i = seen.first; i < seen.upto; i++) {
      std::optional<int> child = Child(i);
      if (!child || !drawn(*child)) return false;
    }
    return true;
  }

  template <class See>
  void Each(See see) const {
    for (auto& [index, child] : children_) see(index);
  }

 private:
  std::vector<std::optional<int>> places_;
  std::map<int, int> children_;
  bool laid_out_ = false;
};

}
