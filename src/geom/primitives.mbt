///|
/// 2D point in logical pixels (`+X` right, `+Y` down, top-left origin).
/// Guaranteed free of `NaN`, `±Inf`, and `-0.0`.
#derive(Eq, Hash, Debug)
pub struct Point {
  priv x : Double
  priv y : Double
}

///|
/// Creates a `Point`, sanitizing non-finite inputs and `-0.0` to `0.0`.
pub fn Point::new(x : Double, y : Double) -> Point {
  { x: sanitize_finite(x), y: sanitize_finite(y) }
}

///|
/// Creates a `Point` if both coordinates are finite; otherwise returns `None`.
pub fn Point::try_new(x : Double, y : Double) -> Point? {
  match (try_finite(x), try_finite(y)) {
    (Some(sx), Some(sy)) => Some({ x: sx, y: sy })
    _ => None
  }
}

///|
/// Origin point `(0.0, 0.0)`.
pub fn Point::zero() -> Point {
  { x: 0.0, y: 0.0 }
}

///|
pub fn Point::x(self : Point) -> Double {
  self.x
}

///|
pub fn Point::y(self : Point) -> Double {
  self.y
}

///|
/// Translates this point by `(dx, dy)`, sanitizing the result to finite values.
pub fn Point::translate(self : Point, dx : Double, dy : Double) -> Point {
  Point::new(self.x + sanitize_finite(dx), self.y + sanitize_finite(dy))
}

///|
/// 2D non-negative logical size (`width >= 0.0`, `height >= 0.0`).
/// Guaranteed free of `NaN`, `±Inf`, negative values, and `-0.0`.
#derive(Eq, Hash, Debug)
pub struct Size {
  priv width : Double
  priv height : Double
}

///|
/// Creates a `Size`, mapping non-finite or negative values to `0.0`.
pub fn Size::new(width : Double, height : Double) -> Size {
  {
    width: sanitize_non_negative(width),
    height: sanitize_non_negative(height),
  }
}

///|
/// Creates a `Size` if both dimensions are finite and non-negative;
/// otherwise returns `None`.
pub fn Size::try_new(width : Double, height : Double) -> Size? {
  match (try_finite(width), try_finite(height)) {
    (Some(w), Some(h)) if w >= 0.0 && h >= 0.0 => Some({ width: w, height: h })
    _ => None
  }
}

///|
/// Zero size `(0.0, 0.0)`.
pub fn Size::zero() -> Size {
  { width: 0.0, height: 0.0 }
}

///|
pub fn Size::width(self : Size) -> Double {
  self.width
}

///|
pub fn Size::height(self : Size) -> Double {
  self.height
}

///|
/// Returns `true` iff either dimension is non-positive.
pub fn Size::is_empty(self : Size) -> Bool {
  self.width <= 0.0 || self.height <= 0.0
}

///|
/// Four-sided logical edge measurements (`top`, `right`, `bottom`, `left`).
/// Finite values are permitted (including negative edges for negative margins).
#derive(Eq, Hash, Debug)
pub struct Edges {
  priv top : Double
  priv right : Double
  priv bottom : Double
  priv left : Double
}

///|
/// Creates `Edges` in CSS order (`top`, `right`, `bottom`, `left`), sanitizing
/// non-finite values and `-0.0` to `0.0`.
pub fn Edges::new(
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
) -> Edges {
  {
    top: sanitize_finite(top),
    right: sanitize_finite(right),
    bottom: sanitize_finite(bottom),
    left: sanitize_finite(left),
  }
}

///|
/// Creates `Edges` if all four sides are finite; otherwise returns `None`.
pub fn Edges::try_new(
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
) -> Edges? {
  match
    (try_finite(top), try_finite(right), try_finite(bottom), try_finite(left)) {
    (Some(t), Some(r), Some(b), Some(l)) =>
      Some({ top: t, right: r, bottom: b, left: l })
    _ => None
  }
}

///|
/// Creates `Edges` clamping non-finite or negative values to `0.0`.
pub fn Edges::non_negative(
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
) -> Edges {
  {
    top: sanitize_non_negative(top),
    right: sanitize_non_negative(right),
    bottom: sanitize_non_negative(bottom),
    left: sanitize_non_negative(left),
  }
}

///|
/// All-zero edges.
pub fn Edges::zero() -> Edges {
  { top: 0.0, right: 0.0, bottom: 0.0, left: 0.0 }
}

///|
/// Uniform edges on all four sides.
pub fn Edges::uniform(value : Double) -> Edges {
  let v = sanitize_finite(value)
  { top: v, right: v, bottom: v, left: v }
}

///|
/// Symmetric horizontal (`left`/`right`) and vertical (`top`/`bottom`) edges.
pub fn Edges::xy(horizontal : Double, vertical : Double) -> Edges {
  let h = sanitize_finite(horizontal)
  let v = sanitize_finite(vertical)
  { top: v, right: h, bottom: v, left: h }
}

///|
pub fn Edges::top(self : Edges) -> Double {
  self.top
}

///|
pub fn Edges::right(self : Edges) -> Double {
  self.right
}

///|
pub fn Edges::bottom(self : Edges) -> Double {
  self.bottom
}

///|
pub fn Edges::left(self : Edges) -> Double {
  self.left
}

///|
/// Sum of `left + right`, sanitized to a finite value.
pub fn Edges::horizontal_sum(self : Edges) -> Double {
  sanitize_finite(self.left + self.right)
}

///|
/// Sum of `top + bottom`, sanitized to a finite value.
pub fn Edges::vertical_sum(self : Edges) -> Double {
  sanitize_finite(self.top + self.bottom)
}

///|
/// Non-negative `Size` formed from `(horizontal_sum(), vertical_sum())`.
pub fn Edges::sum_size(self : Edges) -> Size {
  Size::new(self.horizontal_sum(), self.vertical_sum())
}

///|
/// Axis-aligned logical rectangle with top-left origin `(x, y)` and
/// non-negative `(width, height)`.
///
/// Empty rectangles (`width <= 0.0 || height <= 0.0`) act as the identity
/// element for `union` and never contain any point.
#derive(Eq, Hash, Debug)
pub struct Rect {
  priv x : Double
  priv y : Double
  priv width : Double
  priv height : Double
}

///|
/// Creates a `Rect`, sanitizing `x`/`y` to finite values and `width`/`height`
/// to finite non-negative values.
pub fn Rect::new(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Rect {
  {
    x: sanitize_finite(x),
    y: sanitize_finite(y),
    width: sanitize_non_negative(width),
    height: sanitize_non_negative(height),
  }
}

///|
/// Creates a `Rect` if all inputs are finite and `width`/`height` are
/// non-negative; otherwise returns `None`.
pub fn Rect::try_new(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Rect? {
  match
    (try_finite(x), try_finite(y), try_finite(width), try_finite(height)) {
    (Some(sx), Some(sy), Some(sw), Some(sh)) if sw >= 0.0 && sh >= 0.0 =>
      Some({ x: sx, y: sy, width: sw, height: sh })
    _ => None
  }
}

///|
/// Creates a `Rect` from an already-sanitized `Point` origin and `Size`.
pub fn Rect::from_origin_size(origin : Point, size : Size) -> Rect {
  { x: origin.x, y: origin.y, width: size.width, height: size.height }
}

///|
/// Canonical empty rectangle `(0.0, 0.0, 0.0, 0.0)`.
pub fn Rect::empty() -> Rect {
  { x: 0.0, y: 0.0, width: 0.0, height: 0.0 }
}

///|
/// Alias for `Rect::empty()`.
pub fn Rect::zero() -> Rect {
  Rect::empty()
}

///|
pub fn Rect::x(self : Rect) -> Double {
  self.x
}

///|
pub fn Rect::y(self : Rect) -> Double {
  self.y
}

///|
pub fn Rect::width(self : Rect) -> Double {
  self.width
}

///|
pub fn Rect::height(self : Rect) -> Double {
  self.height
}

///|
pub fn Rect::origin(self : Rect) -> Point {
  { x: self.x, y: self.y }
}

///|
pub fn Rect::size(self : Rect) -> Size {
  { width: self.width, height: self.height }
}

///|
/// Right edge `x + width`, sanitized to a finite value.
pub fn Rect::right(self : Rect) -> Double {
  sanitize_finite(self.x + self.width)
}

///|
/// Bottom edge `y + height`, sanitized to a finite value.
pub fn Rect::bottom(self : Rect) -> Double {
  sanitize_finite(self.y + self.height)
}

///|
/// Returns `true` iff `width <= 0.0 || height <= 0.0`.
pub fn Rect::is_empty(self : Rect) -> Bool {
  self.width <= 0.0 || self.height <= 0.0
}

///|
/// Half-open point containment: `x <= p.x < x + width && y <= p.y < y + height`.
/// Always returns `false` when `self.is_empty()`.
pub fn Rect::contains(self : Rect, point : Point) -> Bool {
  if self.is_empty() {
    return false
  }
  self.x <= point.x &&
  point.x < self.x + self.width &&
  self.y <= point.y &&
  point.y < self.y + self.height
}

///|
/// Bounding-box union of two rectangles.
/// Any empty rectangle (`width <= 0.0 || height <= 0.0`) acts as the identity
/// element and never pulls the union toward `(0.0, 0.0)`.
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
  if self.is_empty() {
    if other.is_empty() {
      Rect::empty()
    } else {
      other
    }
  } else if other.is_empty() {
    self
  } else {
    let min_x = if self.x <= other.x { self.x } else { other.x }
    let min_y = if self.y <= other.y { self.y } else { other.y }
    let self_r = self.x + self.width
    let other_r = other.x + other.width
    let max_x = if self_r >= other_r { self_r } else { other_r }
    let self_b = self.y + self.height
    let other_b = other.y + other.height
    let max_y = if self_b >= other_b { self_b } else { other_b }
    Rect::new(min_x, min_y, max_x - min_x, max_y - min_y)
  }
}

///|
/// Insets this rectangle by `edges`, clamping resulting negative dimensions
/// to `0.0`.
pub fn Rect::inset(self : Rect, edges : Edges) -> Rect {
  let nx = sanitize_finite(self.x + edges.left)
  let ny = sanitize_finite(self.y + edges.top)
  let nw = sanitize_non_negative(self.width - (edges.left + edges.right))
  let nh = sanitize_non_negative(self.height - (edges.top + edges.bottom))
  { x: nx, y: ny, width: nw, height: nh }
}
