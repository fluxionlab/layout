///|
/// Generational Arena handle for a node inside a `LayoutTree`.
#valtype
#derive(Eq, Hash, Debug)
pub struct LayoutNodeId {
  priv index : Int32
  priv gen : Int32
}

///|
pub fn LayoutNodeId::new(index : Int32, gen : Int32) -> LayoutNodeId {
  { index, gen }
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
  { raw, }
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
/// Axis-aligned rectangle in logical pixels (`(x, y)` top-left origin).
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
/// Four-sided box edges (`top`, `right`, `bottom`, `left`) in logical pixels.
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
/// Complete solved geometry for a node, carrying viewport rect, scrollable
/// overflow content size, optional first baseline, and host shaped-text ID.
#derive(Eq, Debug)
pub struct LayoutFrame {
  rect : Rect
  content_size : Size
  first_baseline : Double?
  shaped_text : ShapedTextId
}

///|
pub fn LayoutFrame::empty() -> LayoutFrame {
  {
    rect: Rect::zero(),
    content_size: Size::zero(),
    first_baseline: None,
    shaped_text: ShapedTextId::none(),
  }
}

///|
pub fn LayoutFrame::new(
  rect : Rect,
  content_size? : Size = Size::new(rect.width, rect.height),
  first_baseline? : Double? = None,
  shaped_text? : ShapedTextId = ShapedTextId::none(),
) -> LayoutFrame {
  { rect, content_size, first_baseline, shaped_text }
}

///|
/// Incremental `O(|Δ_layout|)` output delta emitted when a node's solved frame
/// is created, changed, or removed.
#derive(Eq, Debug)
pub(all) enum LayoutPatch {
  Upsert(node~ : LayoutNodeId, user_tag~ : Int32, frame~ : LayoutFrame)
  Remove(node~ : LayoutNodeId, user_tag~ : Int32)
}

///|
/// Snaps a logical-pixel coordinate `value` onto the physical pixel grid for
/// `scale_factor` (e.g. `2.0` on Retina). Falls back to `value` when
/// `scale_factor <= 0.0`.
pub fn snap_to_pixel_grid(value : Double, scale_factor : Double) -> Double {
  if scale_factor <= 0.0 {
    value
  } else {
    (value * scale_factor).round() / scale_factor
  }
}
