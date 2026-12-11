#pragma once

#include <algorithm>
#include <cmath>

namespace columns {

struct Columns {
  int count;
  float width, spacing;
  int wider;

  float Width(int i) const { return width + (i < wider ? 1 : 0); }
  float Left(int i) const { return i * (width + spacing) + std::min(i, wider); }
};

inline Columns fit(float room, float least, float spacing) {
  room = std::floor(room);
  spacing = std::round(spacing);
  int count = std::max(1, static_cast<int>((room + spacing) / (least + spacing)));
  float shared = std::max(0.0f, room - spacing * (count - 1));
  float width = std::floor(shared / count);
  return {count, width, spacing, static_cast<int>(shared - width * count)};
}

}
