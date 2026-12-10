#pragma once

#include <Bitmap.h>
#include <View.h>

inline bool has_alpha(BBitmap* picture) {
  if (picture->ColorSpace() != B_RGBA32) return false;
  const uint8* bits = static_cast<const uint8*>(picture->Bits());
  int32 rows = picture->Bounds().IntegerHeight() + 1, row = picture->BytesPerRow();
  int32 columns = picture->Bounds().IntegerWidth() + 1;
  for (int32 y = 0; y < rows; y++)
    for (int32 x = 0; x < columns; x++)
      if (bits[y * row + x * 4 + 3] != 0) return true;
  return false;
}

inline void draw_picture(BView* view, BBitmap* into, BBitmap* picture, BRect where) {
  bool alpha = has_alpha(picture);
  if (alpha) {
    view->SetDrawingMode(B_OP_ALPHA);
    view->SetBlendingMode(B_PIXEL_ALPHA, B_ALPHA_COMPOSITE);
  } else {
    view->SetDrawingMode(B_OP_COPY);
  }
  view->DrawBitmap(picture, picture->Bounds(), where, B_FILTER_BITMAP_BILINEAR);
  view->Sync();
  if (alpha) return;
  uint8* bits = static_cast<uint8*>(into->Bits());
  int32 row = into->BytesPerRow();
  BRect bounds = into->Bounds() & where;
  for (int32 y = (int32)bounds.top; y <= (int32)bounds.bottom; y++)
    for (int32 x = (int32)bounds.left; x <= (int32)bounds.right; x++) bits[y * row + x * 4 + 3] = 255;
}
