
#include <View.h>

extern "C" _EXPORT BView* instantiate_deskbar_item(float, float maxHeight) {
  return new BView(BRect(0, 0, maxHeight - 1, maxHeight - 1), "guitype test item",
                   B_FOLLOW_NONE, 0);
}
