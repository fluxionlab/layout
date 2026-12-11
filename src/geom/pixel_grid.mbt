///|
/// Snaps a scaled physical pixel coordinate to the nearest integer with a tiny
/// relative half-boundary stabilizer (`1e-11 * max(1, |v|)`), so IEEE-754
/// 1-ULP non-associativity around exact `.5` half-pixel cliffs (e.g.
/// `ox + (rx + rw)` vs `(ox + rx) + rw` when `1/3` fractions are scaled by
/// `1.5x` or `3.0x`) never splits a parent edge and its last child edge apart
/// by 1 physical pixel.
fn snap_px(v : Double) -> Double {
  let mag = if v < 0.0 { -v } else { v }
  let scale = if mag > 1.0 { mag } else { 1.0 }
  let r = (v + 1.0e-11 * scale).round()
  if r == 0.0 {
    0.0
  } else {
    r
  }
}

///|
/// Aligns `rect` (in parent-relative logical coordinates) to the physical pixel
/// grid for `scale_factor` using the unrounded cumulative parent origin
/// `parent_origin`.
///
/// Right/bottom edges strictly use right-associated `ox + (rect.x + rect.width)`
/// and `oy + (rect.y + rect.height)` so adjacent siblings with
/// `x_{i+1} = x_i + w_i` evaluate identical IEEE-754 sums and share exact
/// physical edges with zero 1px gaps.
///
/// Returns `rect` unchanged if `scale_factor` is non-finite or `<= 0.0`, or if
/// intermediate scaled coordinates overflow to infinity.
pub fn round_rect_to_pixel_grid(
  parent_origin : Point,
  rect : Rect,
  scale_factor : Double,
) -> Rect {
  if scale_factor.is_nan() || scale_factor.is_inf() || scale_factor <= 0.0 {
    return rect
  }
  let ox = parent_origin.x()
  let oy = parent_origin.y()
  let rx = rect.x()
  let ry = rect.y()
  let rw = rect.width()
  let rh = rect.height()
  let parent_x_px = snap_px(ox * scale_factor)
  let parent_y_px = snap_px(oy * scale_factor)
  let left_px = snap_px((ox + rx) * scale_factor)
  let right_px = snap_px((ox + (rx + rw)) * scale_factor)
  let top_px = snap_px((oy + ry) * scale_factor)
  let bottom_px = snap_px((oy + (ry + rh)) * scale_factor)
  if parent_x_px.is_nan() ||
    parent_x_px.is_inf() ||
    parent_y_px.is_nan() ||
    parent_y_px.is_inf() ||
    left_px.is_nan() ||
    left_px.is_inf() ||
    right_px.is_nan() ||
    right_px.is_inf() ||
    top_px.is_nan() ||
    top_px.is_inf() ||
    bottom_px.is_nan() ||
    bottom_px.is_inf() {
    return rect
  }
  let rel_left = (left_px - parent_x_px) / scale_factor
  let rel_right = (right_px - parent_x_px) / scale_factor
  let rel_top = (top_px - parent_y_px) / scale_factor
  let rel_bottom = (bottom_px - parent_y_px) / scale_factor
  if rel_left.is_nan() ||
    rel_left.is_inf() ||
    rel_right.is_nan() ||
    rel_right.is_inf() ||
    rel_top.is_nan() ||
    rel_top.is_inf() ||
    rel_bottom.is_nan() ||
    rel_bottom.is_inf() {
    return rect
  }
  let width = if rel_right > rel_left { rel_right - rel_left } else { 0.0 }
  let height = if rel_bottom > rel_top { rel_bottom - rel_top } else { 0.0 }
  Rect::new(rel_left, rel_top, width, height)
}

///|
/// Aligns `rect` to the physical pixel grid and also returns the unrounded
/// cumulative child origin `Point::new(ox + rect.x, oy + rect.y)` for recursive
/// descent without double-rounding drift.
pub fn round_rect_with_origin(
  parent_origin : Point,
  rect : Rect,
  scale_factor : Double,
) -> (Rect, Point) {
  let snapped = round_rect_to_pixel_grid(parent_origin, rect, scale_factor)
  let next_origin = Point::new(
    parent_origin.x() + rect.x(),
    parent_origin.y() + rect.y(),
  )
  (snapped, next_origin)
}

///|
/// Aligns `frame.rect()` to the physical pixel grid via
/// `round_rect_to_pixel_grid`, preserving `content_size`, `padding`, `border`,
/// `first_baseline`, and `shaped_text_id` unchanged (D-10).
/// Returns `frame` unchanged when `scale_factor` is non-finite or `<= 0.0`.
pub fn round_layout_frame_to_pixel_grid(
  parent_origin : Point,
  frame : LayoutFrame,
  scale_factor : Double,
) -> LayoutFrame {
  if scale_factor.is_nan() || scale_factor.is_inf() || scale_factor <= 0.0 {
    return frame
  }
  frame.with_rect(
    round_rect_to_pixel_grid(parent_origin, frame.rect(), scale_factor),
  )
}
