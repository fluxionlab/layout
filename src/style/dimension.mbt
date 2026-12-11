///|
/// Available space constraint passed along an axis during layout negotiation.
///
/// Read-only `pub enum` so external callers can pattern-match on variants while
/// all `Definite` payloads are guaranteed finite and non-negative (`>= 0.0`,
/// with `-0.0` normalized to `+0.0`).
#derive(Eq, Hash, Debug)
pub enum AvailableSpace {
  Definite(Double)
  MinContent
  MaxContent
}

///|
/// Constructs an `AvailableSpace` from a candidate numeric limit:
/// - `+Inf` maps to `MaxContent`
/// - `NaN`, `-Inf`, and values `<= 0.0` map to `Definite(0.0)`
/// - finite values `> 0.0` map to `Definite(v)`
pub fn AvailableSpace::definite(v : Double) -> AvailableSpace {
  if v.is_nan() {
    Definite(0.0)
  } else if v.is_inf() && v > 0.0 {
    MaxContent
  } else if v.is_inf() || v <= 0.0 {
    Definite(0.0)
  } else {
    Definite(v)
  }
}

///|
/// Constructs `Some(Definite(v))` if `v` is finite and `>= 0.0` (normalizing
/// `-0.0` to `0.0`); otherwise returns `None`.
pub fn AvailableSpace::try_definite(v : Double) -> AvailableSpace? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Definite(x))
    _ => None
  }
}

///|
/// Intrinsic minimum-content available space.
pub fn AvailableSpace::min_content() -> AvailableSpace {
  MinContent
}

///|
/// Intrinsic maximum-content available space.
pub fn AvailableSpace::max_content() -> AvailableSpace {
  MaxContent
}

///|
/// Returns `true` iff this constraint is `Definite(_)`.
pub fn AvailableSpace::is_definite(self : AvailableSpace) -> Bool {
  match self {
    Definite(_) => true
    MinContent | MaxContent => false
  }
}

///|
/// Extracts the definite length if `Definite(v)`, or `None` for intrinsic modes.
pub fn AvailableSpace::into_option(self : AvailableSpace) -> Double? {
  match self {
    Definite(v) => Some(v)
    MinContent | MaxContent => None
  }
}

///|
/// CSS dimension supporting `Auto`, logical pixels `Px(Double)`, and
/// proportional percentage `Percent(Double)` (`0.0..1.0` corresponds to
/// `0%..100%`).
///
/// Read-only `pub enum`: finite values (including negative values for negative
/// `margin` and `inset`) are permitted, while `NaN`, `±Inf`, and `-0.0` are
/// sanitized at construction boundaries.
#derive(Eq, Hash, Debug)
pub enum Dimension {
  Auto
  Px(Double)
  Percent(Double)
}

///|
/// `Dimension::Auto`.
pub fn Dimension::auto() -> Dimension {
  Auto
}

///|
/// `Dimension::Px(0.0)`.
pub fn Dimension::zero() -> Dimension {
  Px(0.0)
}

///|
/// Constructs `Dimension::Px`, allowing negative finite values and sanitizing
/// `NaN`, `±Inf`, and `-0.0` to `0.0`.
pub fn Dimension::px(v : Double) -> Dimension {
  Px(@geom.sanitize_finite(v))
}

///|
/// Constructs `Dimension::Percent` using the repository-wide proportion
/// convention (`0.5` = `50%`, `1.0` = `100%`), allowing negative finite values
/// and sanitizing `NaN`, `±Inf`, and `-0.0` to `0.0`.
pub fn Dimension::percent(v : Double) -> Dimension {
  Percent(@geom.sanitize_finite(v))
}

///|
/// Constructs `Some(Dimension::Px(v))` iff `v` is finite; otherwise `None`.
pub fn Dimension::try_px(v : Double) -> Dimension? {
  match @geom.try_finite(v) {
    Some(x) => Some(Px(x))
    None => None
  }
}

///|
/// Constructs `Some(Dimension::Percent(v))` iff `v` is finite; otherwise `None`.
pub fn Dimension::try_percent(v : Double) -> Dimension? {
  match @geom.try_finite(v) {
    Some(x) => Some(Percent(x))
    None => None
  }
}

///|
/// Returns `true` iff this dimension is `Auto`.
pub fn Dimension::is_auto(self : Dimension) -> Bool {
  match self {
    Auto => true
    Px(_) | Percent(_) => false
  }
}

///|
/// Resolves this dimension against `basis` (in logical pixels):
/// - `Auto => None`
/// - `Px(v) => Some(v)`
/// - `Percent(p) => Some(sanitize_finite(sanitize_non_negative(basis) * p))`
///
/// Non-finite or negative `basis` values are treated as `0.0`, and product
/// overflow is sanitized to a finite value.
pub fn Dimension::resolve(self : Dimension, basis : Double) -> Double? {
  match self {
    Auto => None
    Px(v) => Some(v)
    Percent(p) =>
      Some(@geom.sanitize_finite(@geom.sanitize_non_negative(basis) * p))
  }
}

///|
/// Non-negative CSS length or proportional percentage (`0.0..1.0` = `0%..100%`),
/// used for `padding`, `border`, and `gap`.
///
/// Read-only `pub enum`: all payloads are guaranteed finite and `>= 0.0`.
#derive(Eq, Hash, Debug)
pub enum LengthPercentage {
  Px(Double)
  Percent(Double)
}

///|
/// `LengthPercentage::Px(0.0)`.
pub fn LengthPercentage::zero() -> LengthPercentage {
  Px(0.0)
}

///|
/// Constructs `LengthPercentage::Px`, clamping `NaN`, `±Inf`, and negative
/// inputs to `0.0`.
pub fn LengthPercentage::px(v : Double) -> LengthPercentage {
  Px(@geom.sanitize_non_negative(v))
}

///|
/// Constructs `LengthPercentage::Percent` in proportion convention
/// (`0.5` = `50%`, `1.0` = `100%`), clamping `NaN`, `±Inf`, and negative inputs
/// to `0.0`.
pub fn LengthPercentage::percent(v : Double) -> LengthPercentage {
  Percent(@geom.sanitize_non_negative(v))
}

///|
/// Constructs `Some(LengthPercentage::Px(v))` iff `v` is finite and `>= 0.0`.
pub fn LengthPercentage::try_px(v : Double) -> LengthPercentage? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Px(x))
    _ => None
  }
}

///|
/// Constructs `Some(LengthPercentage::Percent(v))` iff `v` is finite and
/// `>= 0.0`.
pub fn LengthPercentage::try_percent(v : Double) -> LengthPercentage? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Percent(x))
    _ => None
  }
}

///|
/// Resolves this length/percentage against `basis`:
/// - `Px(v) => v`
/// - `Percent(p) => sanitize_non_negative(sanitize_non_negative(basis) * p)`
///
/// Non-finite or negative `basis` values resolve to `0.0`, and product overflow
/// is sanitized to a finite non-negative value.
pub fn LengthPercentage::resolve(
  self : LengthPercentage,
  basis : Double,
) -> Double {
  match self {
    Px(v) => v
    Percent(p) =>
      @geom.sanitize_non_negative(@geom.sanitize_non_negative(basis) * p)
  }
}

///|
/// Four-sided `Dimension` edges (`top`, `right`, `bottom`, `left`) supporting
/// per-side `Auto` (used for `margin` and `inset`).
#derive(Eq, Hash, Debug)
pub(all) struct DimensionEdges {
  top : Dimension
  right : Dimension
  bottom : Dimension
  left : Dimension
}

///|
/// Creates `DimensionEdges` in CSS order (`top`, `right`, `bottom`, `left`).
pub fn DimensionEdges::new(
  top : Dimension,
  right : Dimension,
  bottom : Dimension,
  left : Dimension,
) -> DimensionEdges {
  { top, right, bottom, left }
}

///|
/// All-zero `DimensionEdges` (`Dimension::Px(0.0)` on all four sides).
pub fn DimensionEdges::zero() -> DimensionEdges {
  let z = Dimension::zero()
  { top: z, right: z, bottom: z, left: z }
}

///|
/// All-auto `DimensionEdges` (`Dimension::Auto` on all four sides).
pub fn DimensionEdges::auto() -> DimensionEdges {
  { top: Auto, right: Auto, bottom: Auto, left: Auto }
}

///|
/// Uniform `DimensionEdges` on all four sides.
pub fn DimensionEdges::uniform(value : Dimension) -> DimensionEdges {
  { top: value, right: value, bottom: value, left: value }
}

///|
/// Symmetric horizontal (`left`/`right`) and vertical (`top`/`bottom`)
/// `DimensionEdges`.
pub fn DimensionEdges::xy(
  horizontal : Dimension,
  vertical : Dimension,
) -> DimensionEdges {
  { top: vertical, right: horizontal, bottom: vertical, left: horizontal }
}

///|
/// Four-sided non-negative `LengthPercentage` edges (`top`, `right`, `bottom`,
/// `left`), used for `padding` and `border`.
#derive(Eq, Hash, Debug)
pub(all) struct LengthPercentageEdges {
  top : LengthPercentage
  right : LengthPercentage
  bottom : LengthPercentage
  left : LengthPercentage
}

///|
/// Creates `LengthPercentageEdges` in CSS order (`top`, `right`, `bottom`,
/// `left`).
pub fn LengthPercentageEdges::new(
  top : LengthPercentage,
  right : LengthPercentage,
  bottom : LengthPercentage,
  left : LengthPercentage,
) -> LengthPercentageEdges {
  { top, right, bottom, left }
}

///|
/// All-zero `LengthPercentageEdges` (`LengthPercentage::Px(0.0)` on all sides).
pub fn LengthPercentageEdges::zero() -> LengthPercentageEdges {
  let z = LengthPercentage::zero()
  { top: z, right: z, bottom: z, left: z }
}

///|
/// Uniform `LengthPercentageEdges` on all four sides.
pub fn LengthPercentageEdges::uniform(
  value : LengthPercentage,
) -> LengthPercentageEdges {
  { top: value, right: value, bottom: value, left: value }
}

///|
/// Symmetric horizontal (`left`/`right`) and vertical (`top`/`bottom`)
/// `LengthPercentageEdges`.
pub fn LengthPercentageEdges::xy(
  horizontal : LengthPercentage,
  vertical : LengthPercentage,
) -> LengthPercentageEdges {
  { top: vertical, right: horizontal, bottom: vertical, left: horizontal }
}

///|
/// Box-sizing model (`BorderBox` default, or `ContentBox`).
#derive(Eq, Hash, Debug)
pub(all) enum BoxSizing {
  BorderBox
  ContentBox
}

///|
/// Default `BoxSizing` (`BorderBox`).
pub fn BoxSizing::default() -> BoxSizing {
  BorderBox
}

///|
/// Layout container display mode.
#derive(Eq, Hash, Debug)
pub(all) enum Display {
  Flex
  Grid
  Block
  None
}

///|
/// Default `Display` (`Flex`).
pub fn Display::default() -> Display {
  Flex
}

///|
/// Positioning scheme of a box.
#derive(Eq, Hash, Debug)
pub(all) enum Position {
  Relative
  Absolute
}

///|
/// Default `Position` (`Relative`).
pub fn Position::default() -> Position {
  Relative
}

///|
/// Single-axis overflow behavior.
#derive(Eq, Hash, Debug)
pub(all) enum Overflow {
  Visible
  Hidden
  Scroll
  Clip
}

///|
/// Default `Overflow` (`Visible`).
pub fn Overflow::default() -> Overflow {
  Visible
}

///|
/// Dual-axis overflow configuration (`x` and `y`).
#derive(Eq, Hash, Debug)
pub(all) struct OverflowAxes {
  x : Overflow
  y : Overflow
}

///|
/// Default `OverflowAxes` (`Visible` on both `x` and `y`).
pub fn OverflowAxes::visible() -> OverflowAxes {
  { x: Visible, y: Visible }
}

///|
/// Default `OverflowAxes` (`Visible` on both axes).
pub fn OverflowAxes::default() -> OverflowAxes {
  OverflowAxes::visible()
}

///|
/// Applies the same `Overflow` value to both `x` and `y`.
pub fn OverflowAxes::both(overflow : Overflow) -> OverflowAxes {
  { x: overflow, y: overflow }
}

///|
/// Constructs `OverflowAxes` from explicit `x` and `y` modes.
pub fn OverflowAxes::xy(x : Overflow, y : Overflow) -> OverflowAxes {
  { x, y }
}
