///|
/// Generational Arena handle for a node inside a `LayoutTree`.
/// `gen == 0` is reserved for `LayoutNodeId::invalid()`.
#valtype
#derive(Eq, Hash, Debug)
pub struct LayoutNodeId {
  priv index : Int32
  priv gen : Int32
}

///|
pub fn LayoutNodeId::invalid() -> LayoutNodeId {
  { index: 0, gen: 0 }
}

///|
pub fn LayoutNodeId::is_valid(self : LayoutNodeId) -> Bool {
  self.gen > 0 && self.index >= 0
}

///|
pub fn LayoutNodeId::index(self : LayoutNodeId) -> Int32 {
  self.index
}

///|
pub fn LayoutNodeId::gen(self : LayoutNodeId) -> Int32 {
  self.gen
}

///|
/// Losslessly packs `(gen << 32) | index` into an unboxed `UInt64` for cross-repo
/// `user_tag` storage and FFI transport with full ABA generation protection.
pub fn LayoutNodeId::to_u64(self : LayoutNodeId) -> UInt64 {
  let g = self.gen.reinterpret_as_uint().to_uint64()
  let idx = self.index.reinterpret_as_uint().to_uint64()
  (g << 32) | idx
}

///|
pub fn LayoutNodeId::from_u64(packed : UInt64) -> LayoutNodeId {
  let idx = (packed & 0xFFFF_FFFFUL).to_uint().reinterpret_as_int()
  let g = (packed >> 32).to_uint().reinterpret_as_int()
  if g <= 0 || idx < 0 {
    LayoutNodeId::invalid()
  } else {
    { index: idx, gen: g }
  }
}

///|
/// Opaque host handle for a shaped text paragraph (`<= 0` means none).
#valtype
#derive(Eq, Hash, Debug)
pub struct ShapedTextId {
  raw : Int32
}

///|
pub fn ShapedTextId::none() -> ShapedTextId {
  { raw: 0 }
}

///|
pub fn ShapedTextId::from_raw(raw : Int32) -> ShapedTextId {
  if raw <= 0 {
    { raw: 0 }
  } else {
    { raw, }
  }
}

///|
pub fn ShapedTextId::is_present(self : ShapedTextId) -> Bool {
  self.raw > 0
}

///|
/// 2D point in logical pixels (`+X` right, `+Y` down).
#valtype
#derive(Eq, Debug)
pub struct Point {
  x : Double
  y : Double
}

///|
pub fn Point::new(x : Double, y : Double) -> Point {
  { x, y }
}

///|
pub fn Point::zero() -> Point {
  { x: 0.0, y: 0.0 }
}

///|
/// 2D size in non-negative logical pixels.
#valtype
#derive(Eq, Debug)
pub struct Size {
  width : Double
  height : Double
}

///|
pub fn Size::new(width : Double, height : Double) -> Size {
  { width, height }
}

///|
pub fn Size::zero() -> Size {
  { width: 0.0, height: 0.0 }
}

///|
/// Axis-aligned rectangle in unscrolled parent-relative logical pixels.
#valtype
#derive(Eq, Debug)
pub struct Rect {
  x : Double
  y : Double
  width : Double
  height : Double
}

///|
pub fn Rect::new(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Rect {
  { x, y, width, height }
}

///|
pub fn Rect::zero() -> Rect {
  { x: 0.0, y: 0.0, width: 0.0, height: 0.0 }
}

///|
pub fn Rect::is_empty(self : Rect) -> Bool {
  !(self.width > 0.0 && self.height > 0.0)
}

///|
/// Four-sided scalar box edges (`top`, `right`, `bottom`, `left`) in logical pixels.
#valtype
#derive(Eq, Debug)
pub struct Edges {
  top : Double
  right : Double
  bottom : Double
  left : Double
}

///|
pub fn Edges::all(v : Double) -> Edges {
  { top: v, right: v, bottom: v, left: v }
}

///|
pub fn Edges::zero() -> Edges {
  Edges::all(0.0)
}

///|
/// Complete solved geometry for a node: unscrolled parent-relative `rect`,
/// scrollable overflow `content_size`, optional baselines, and pinned host
/// `shaped_text` handle.
#derive(Eq, Debug)
pub struct LayoutFrame {
  rect : Rect
  content_size : Size
  first_baseline : Double?
  last_baseline : Double?
  shaped_text : ShapedTextId
}

///|
pub fn LayoutFrame::empty() -> LayoutFrame {
  {
    rect: Rect::zero(),
    content_size: Size::zero(),
    first_baseline: None,
    last_baseline: None,
    shaped_text: ShapedTextId::none(),
  }
}

///|
pub fn LayoutFrame::new(
  rect : Rect,
  content_size? : Size = Size::new(rect.width, rect.height),
  first_baseline? : Double? = None,
  last_baseline? : Double? = first_baseline,
  shaped_text? : ShapedTextId = ShapedTextId::none(),
) -> LayoutFrame {
  { rect, content_size, first_baseline, last_baseline, shaped_text }
}

///|
/// Incremental `O(|Δ_layout|)` output delta. Within any batch, all `Remove`
/// patches are guaranteed to precede all `Upsert` patches, and `user_tag` is a
/// 64-bit generational tag (`SceneNodeId::to_u64()` or `NativeViewId`).
#derive(Eq, Debug)
pub(all) enum LayoutPatch {
  Remove(node~ : LayoutNodeId, user_tag~ : UInt64)
  Upsert(node~ : LayoutNodeId, user_tag~ : UInt64, frame~ : LayoutFrame)
}

///|
/// Snaps a single logical-pixel coordinate onto the physical pixel grid for
/// `scale_factor`.
pub fn snap_to_pixel_grid(value : Double, scale_factor : Double) -> Double {
  if !(scale_factor > 0.0) || scale_factor.is_inf() || value.is_nan() {
    value
  } else {
    (value * scale_factor).round() / scale_factor
  }
}

///|
/// Cumulative absolute-edge snapping (Yoga/Taffy convention): snaps cumulative
/// `(abs_left, abs_top, abs_right, abs_bottom)` edges relative to snapped parent
/// origin `(parent_snapped_x, parent_snapped_y)` so adjacent Flex/Grid siblings
/// never develop 1-pixel cracks or rounding overflows.
pub fn snap_rect_edges(
  unrounded_parent_abs : Point,
  snapped_parent_abs : Point,
  local_rect : Rect,
  scale_factor : Double,
) -> Rect {
  if !(scale_factor > 0.0) || scale_factor.is_inf() {
    return local_rect
  }
  let abs_l = unrounded_parent_abs.x + local_rect.x
  let abs_t = unrounded_parent_abs.y + local_rect.y
  let abs_r = abs_l + local_rect.width
  let abs_b = abs_t + local_rect.height
  let snap_l = snap_to_pixel_grid(abs_l, scale_factor)
  let snap_t = snap_to_pixel_grid(abs_t, scale_factor)
  let snap_r = snap_to_pixel_grid(abs_r, scale_factor)
  let snap_b = snap_to_pixel_grid(abs_b, scale_factor)
  let w = if snap_r > snap_l { snap_r - snap_l } else { 0.0 }
  let h = if snap_b > snap_t { snap_b - snap_t } else { 0.0 }
  Rect::new(
    snap_l - snapped_parent_abs.x,
    snap_t - snapped_parent_abs.y,
    w,
    h,
  )
}
