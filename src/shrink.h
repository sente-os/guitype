#pragma once

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>

namespace shrink {

struct Share {
  int first;
  std::vector<double> weights;
};

inline std::vector<Share> shares(int from, int to) {
  std::vector<Share> all;
  double step = (double)from / to;
  for (int i = 0; i < to; i++) {
    double start = i * step, end = std::min<double>(from, (i + 1) * step);
    Share share{(int)start, {}};
    for (int at = share.first; at < from && at < end; at++)
      share.weights.push_back(std::min<double>(end, at + 1) - std::max<double>(start, at));
    all.push_back(share);
  }
  return all;
}

inline void average(const uint8_t* from, int width, int height, int row, uint8_t* to, int to_width,
                    int to_height, int to_row, bool alpha) {
  std::vector<Share> across = shares(width, to_width), down = shares(height, to_height);
  for (int y = 0; y < to_height; y++) {
    for (int x = 0; x < to_width; x++) {
      double sums[3] = {0, 0, 0}, opaque = 0, whole = 0;
      for (size_t j = 0; j < down[y].weights.size(); j++) {
        const uint8_t* line = from + (size_t)(down[y].first + j) * row;
        for (size_t i = 0; i < across[x].weights.size(); i++) {
          const uint8_t* pixel = line + (across[x].first + i) * 4;
          double weight = down[y].weights[j] * across[x].weights[i];
          double seen = weight * (alpha ? pixel[3] / 255.0 : 1);
          for (int c = 0; c < 3; c++) sums[c] += pixel[c] * seen;
          opaque += seen;
          whole += weight;
        }
      }
      uint8_t* pixel = to + (size_t)y * to_row + x * 4;
      for (int c = 0; c < 3; c++)
        pixel[c] = opaque > 0 ? (uint8_t)std::lround(std::min(255.0, sums[c] / opaque)) : 0;
      pixel[3] = (uint8_t)std::lround(std::min(255.0, 255 * opaque / whole));
    }
  }
}

}
