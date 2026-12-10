#pragma once

#include <cmath>
#include <cstddef>
#include <vector>

namespace snap {

struct Box {
  float left, top, right, bottom;
};

struct Offset {
  float x = 0, y = 0;
};

constexpr float kReach = 10;

inline Box moved(const Box& b, float x, float y) {
  return {b.left + x, b.top + y, b.right + x, b.bottom + y};
}

inline bool touch(const Box& a, const Box& b) {
  bool beside = a.right + 1 == b.left || b.right + 1 == a.left;
  bool over = a.bottom + 1 == b.top || b.bottom + 1 == a.top;
  bool level = a.top <= b.bottom && b.top <= a.bottom;
  bool in_line = a.left <= b.right && b.left <= a.right;
  return (beside && level) || (over && in_line);
}

inline bool hangs(const Box& a, const Box& b) {
  return a.bottom + 1 == b.top && a.left <= b.right && b.left <= a.right;
}

inline std::vector<size_t> reached(const std::vector<Box>& boxes, size_t first,
                                   bool (*joined)(const Box&, const Box&)) {
  std::vector<size_t> found;
  if (first >= boxes.size()) return found;
  std::vector<bool> seen(boxes.size());
  found.push_back(first);
  seen[first] = true;
  for (size_t i = 0; i < found.size(); i++)
    for (size_t j = 0; j < boxes.size(); j++)
      if (!seen[j] && joined(boxes[found[i]], boxes[j])) {
        seen[j] = true;
        found.push_back(j);
      }
  return found;
}

inline std::vector<size_t> touching(const std::vector<Box>& boxes, size_t first) {
  return reached(boxes, first, touch);
}

inline std::vector<size_t> hanging(const std::vector<Box>& boxes, size_t first) {
  return reached(boxes, first, hangs);
}

inline Offset nearest(const std::vector<Box>& held, const std::vector<Box>& others,
                      const Box& screen) {
  float x = kReach + 1, y = kReach + 1;
  auto take = [](float* best, float by) {
    if (std::fabs(by) < std::fabs(*best)) *best = by;
  };
  for (const Box& h : held) {
    take(&x, screen.left - h.left);
    take(&x, screen.right - h.right);
    take(&y, screen.top - h.top);
    take(&y, screen.bottom - h.bottom);
    for (const Box& o : others) {
      if (h.top <= o.bottom + kReach && o.top <= h.bottom + kReach) {
        take(&x, o.right + 1 - h.left);
        take(&x, o.left - 1 - h.right);
        take(&x, o.left - h.left);
        take(&x, o.right - h.right);
      }
      if (h.left <= o.right + kReach && o.left <= h.right + kReach) {
        take(&y, o.bottom + 1 - h.top);
        take(&y, o.top - 1 - h.bottom);
        take(&y, o.top - h.top);
        take(&y, o.bottom - h.bottom);
      }
    }
  }
  Offset more;
  if (std::fabs(x) <= kReach) more.x = x;
  if (std::fabs(y) <= kReach) more.y = y;
  return more;
}

inline Offset stretched(const Box& held, const std::vector<Box>& others, const Box& screen) {
  float x = kReach + 1, y = kReach + 1;
  auto take = [](float* best, float by) {
    if (std::fabs(by) < std::fabs(*best)) *best = by;
  };
  take(&x, screen.right - held.right);
  take(&y, screen.bottom - held.bottom);
  for (const Box& o : others) {
    take(&x, o.right - held.right);
    take(&x, o.left - 1 - held.right);
    take(&y, o.bottom - held.bottom);
    take(&y, o.top - 1 - held.bottom);
  }
  Offset more;
  if (std::fabs(x) <= kReach) more.x = x;
  if (std::fabs(y) <= kReach) more.y = y;
  return more;
}

}
