#pragma once

#include <algorithm>

namespace sidebar {

constexpr float kNarrowestEms = 9;
constexpr float kOpensAtMostEms = 16;
constexpr float kWidestEms = 28;

struct Width {
  float width;
  bool folded;
};

inline float opens(float natural, float em) {
  return std::clamp(natural, kNarrowestEms * em, kOpensAtMostEms * em);
}

inline float widest(float natural, float em) {
  return std::max(kOpensAtMostEms * em, std::min(kWidestEms * em, natural));
}

inline float held(float width, float natural, float em) {
  return std::clamp(width, kNarrowestEms * em, widest(natural, em));
}

inline Width dragged(float to, float folded, float natural, float room, float em) {
  float least = kNarrowestEms * em;
  if (to < (folded + least) / 2) return {folded, true};
  float most = std::max(least, std::min(widest(natural, em), room));
  return {std::clamp(to, least, most), false};
}

}
