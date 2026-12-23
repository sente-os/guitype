#pragma once

#include <vector>

namespace runs {

template <class Same>
std::vector<int> differing(const std::vector<int>& had, const std::vector<int>& wanted, int size,
                           Same same) {
  std::vector<int> found;
  auto end = [size](const std::vector<int>& starts, size_t i) {
    return i + 1 < starts.size() ? starts[i + 1] : size;
  };
  size_t at = 0;
  for (size_t i = 0; i < wanted.size(); i++) {
    while (at < had.size() && end(had, at) <= wanted[i]) at++;
    bool alike = at < had.size() && had[at] <= wanted[i];
    for (size_t j = at; alike && j < had.size() && had[j] < end(wanted, i); j++)
      alike = same(j, i);
    if (!alike) found.push_back(i);
  }
  return found;
}

}
