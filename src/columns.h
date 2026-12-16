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

inline Columns fit(double room, double least, double spacing) {
  room = std::floor(room);
  spacing = std::round(spacing);
  int count = std::max(1, static_cast<int>((room + spacing) / (least + spacing)));
  double shared = std::max(0.0, room - spacing * (count - 1));
  double width = std::floor(shared / count);
  return {count, static_cast<float>(width), static_cast<float>(spacing),
          static_cast<int>(shared - width * count)};
}

inline float widest(int count, double least, double spacing) {
  spacing = std::round(spacing);
  return static_cast<float>(std::ceil((count + 1) * least + count * spacing) - 1);
}

inline float narrowest(int count, double least, double spacing) {
  return fit(widest(count, least, spacing), least, spacing).width;
}

}
