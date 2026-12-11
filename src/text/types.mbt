///|
/// Line-height specification for text measurement.
///
/// Read-only `pub enum` so external callers can pattern-match on variants while
/// all numeric payloads are guaranteed finite and non-negative (`>= 0.0`, with
/// `-0.0` normalized to `+0.0`).
#derive(Eq, Hash, Debug)
pub enum LineHeight {
  Normal
  Multiple(Double)
  Px(Double)
}

///|
/// Default line height (`LineHeight::Normal`).
pub fn LineHeight::normal() -> LineHeight {
  Normal
}

///|
/// Constructs `LineHeight::Multiple` with a finite non-negative multiplier.
/// Non-finite (`NaN`, `±Inf`), negative, or `-0.0` inputs are sanitized to `0.0`.
pub fn LineHeight::multiple(factor : Double) -> LineHeight {
  Multiple(@geom.sanitize_non_negative(factor))
}

///|
/// Constructs `LineHeight::Px` with a finite non-negative logical pixel height.
/// Non-finite (`NaN`, `±Inf`), negative, or `-0.0` inputs are sanitized to `0.0`.
pub fn LineHeight::px(value : Double) -> LineHeight {
  Px(@geom.sanitize_non_negative(value))
}

///|
/// Strictly constructs `Some(LineHeight::Multiple(v))` iff `v` is finite and
/// `>= 0.0` (normalizing `-0.0` to `+0.0`); otherwise returns `None`.
pub fn LineHeight::try_multiple(factor : Double) -> LineHeight? {
  match @geom.try_finite(factor) {
    Some(v) if v >= 0.0 => Some(Multiple(v))
    _ => None
  }
}

///|
/// Strictly constructs `Some(LineHeight::Px(v))` iff `v` is finite and
/// `>= 0.0` (normalizing `-0.0` to `+0.0`); otherwise returns `None`.
pub fn LineHeight::try_px(value : Double) -> LineHeight? {
  match @geom.try_finite(value) {
    Some(v) if v >= 0.0 => Some(Px(v))
    _ => None
  }
}

///|
/// Resolves this line height to logical pixels for a given `font_size`.
/// `Normal` resolves to `font_size * 1.25`. The result is guaranteed finite
/// and non-negative.
pub fn LineHeight::resolve(self : LineHeight, font_size : Double) -> Double {
  let fs = @geom.sanitize_non_negative(font_size)
  match self {
    Normal => @geom.sanitize_non_negative(fs * 1.25)
    Multiple(m) => @geom.sanitize_non_negative(fs * m)
    Px(p) => @geom.sanitize_non_negative(p)
  }
}

///|
/// CSS font weight value clamped to the valid range `1..=1000`.
#valtype
#derive(Eq, Hash, Debug)
pub struct FontWeight {
  priv value : Int32
}

///|
/// Standard regular font weight (`400`).
pub fn FontWeight::normal() -> FontWeight {
  { value: 400 }
}

///|
/// Standard bold font weight (`700`).
pub fn FontWeight::bold() -> FontWeight {
  { value: 700 }
}

///|
/// Constructs a `FontWeight`, clamping out-of-range inputs into `1..=1000`.
pub fn FontWeight::new(weight : Int32) -> FontWeight {
  let clamped = if weight < 1 {
    1
  } else if weight > 1000 {
    1000
  } else {
    weight
  }
  { value: clamped }
}

///|
/// Strictly constructs `Some(FontWeight)` iff `weight` is in `1..=1000`;
/// otherwise returns `None`.
pub fn FontWeight::try_new(weight : Int32) -> FontWeight? {
  if weight >= 1 && weight <= 1000 {
    Some({ value: weight })
  } else {
    None
  }
}

///|
/// Returns the numeric CSS weight (`1..=1000`).
pub fn FontWeight::value(self : FontWeight) -> Int32 {
  self.value
}

///|
/// Font slant style (`Normal` or `Italic`).
#derive(Eq, Hash, Debug)
pub(all) enum FontStyle {
  Normal
  Italic
}

///|
/// Default font style (`FontStyle::Normal`).
pub fn FontStyle::default() -> FontStyle {
  Normal
}

///|
/// Text soft-wrapping strategy.
#derive(Eq, Hash, Debug)
pub(all) enum TextWrap {
  Wrap
  NoWrap
  BreakWord
}

///|
/// Default text wrapping strategy (`TextWrap::Wrap`).
pub fn TextWrap::default() -> TextWrap {
  Wrap
}

///|
fn sanitize_max_lines(max_lines : Int32?) -> Int32? {
  match max_lines {
    Some(n) if n > 0 => Some(n)
    _ => None
  }
}

///|
/// Immutable, NaN-free text styling descriptor used as part of measurement and
/// cache keys.
///
/// All fields are private and sanitized at construction/mutation boundaries so
/// `Eq` reflexivity and `Hash` consistency always hold.
#derive(Eq, Hash, Debug)
pub struct TextStyle {
  priv font_family : String
  priv font_size : Double
  priv line_height : LineHeight
  priv font_weight : FontWeight
  priv font_style : FontStyle
  priv wrap : TextWrap
  priv max_lines : Int32?
}

///|
/// Default `TextStyle`:
/// - `font_family = "system"`
/// - `font_size = 16.0`
/// - `line_height = LineHeight::Normal`
/// - `font_weight = FontWeight::normal()` (`400`)
/// - `font_style = FontStyle::Normal`
/// - `wrap = TextWrap::Wrap`
/// - `max_lines = None`
pub fn TextStyle::default() -> TextStyle {
  {
    font_family: "system",
    font_size: 16.0,
    line_height: Normal,
    font_weight: FontWeight::normal(),
    font_style: Normal,
    wrap: Wrap,
    max_lines: None,
  }
}

///|
/// Constructs a `TextStyle` with optional field overrides, sanitizing
/// `font_size` via `@geom.sanitize_non_negative` and normalizing `max_lines <= 0`
/// to `None`.
pub fn TextStyle::new(
  font_family? : String = "system",
  font_size? : Double = 16.0,
  line_height? : LineHeight = LineHeight::Normal,
  font_weight? : FontWeight = FontWeight::normal(),
  font_style? : FontStyle = FontStyle::Normal,
  wrap? : TextWrap = TextWrap::Wrap,
  max_lines? : Int32? = None,
) -> TextStyle {
  {
    font_family,
    font_size: @geom.sanitize_non_negative(font_size),
    line_height,
    font_weight,
    font_style,
    wrap,
    max_lines: sanitize_max_lines(max_lines),
  }
}

///|
pub fn TextStyle::font_family(self : TextStyle) -> String {
  self.font_family
}

///|
pub fn TextStyle::font_size(self : TextStyle) -> Double {
  self.font_size
}

///|
pub fn TextStyle::line_height(self : TextStyle) -> LineHeight {
  self.line_height
}

///|
pub fn TextStyle::font_weight(self : TextStyle) -> FontWeight {
  self.font_weight
}

///|
pub fn TextStyle::font_style(self : TextStyle) -> FontStyle {
  self.font_style
}

///|
pub fn TextStyle::is_italic(self : TextStyle) -> Bool {
  match self.font_style {
    Italic => true
    Normal => false
  }
}

///|
pub fn TextStyle::wrap(self : TextStyle) -> TextWrap {
  self.wrap
}

///|
pub fn TextStyle::max_lines(self : TextStyle) -> Int32? {
  self.max_lines
}

///|
pub fn TextStyle::with_font_family(
  self : TextStyle,
  font_family : String,
) -> TextStyle {
  { ..self, font_family, }
}

///|
pub fn TextStyle::with_font_size(
  self : TextStyle,
  font_size : Double,
) -> TextStyle {
  { ..self, font_size: @geom.sanitize_non_negative(font_size) }
}

///|
/// Strictly updates `font_size`, returning `None` for non-finite or negative
/// inputs and normalizing `-0.0` to `+0.0`.
pub fn TextStyle::try_with_font_size(
  self : TextStyle,
  font_size : Double,
) -> TextStyle? {
  match @geom.try_finite(font_size) {
    Some(v) if v >= 0.0 => Some({ ..self, font_size: v })
    _ => None
  }
}

///|
pub fn TextStyle::with_line_height(
  self : TextStyle,
  line_height : LineHeight,
) -> TextStyle {
  { ..self, line_height, }
}

///|
pub fn TextStyle::with_font_weight(
  self : TextStyle,
  font_weight : FontWeight,
) -> TextStyle {
  { ..self, font_weight, }
}

///|
pub fn TextStyle::with_font_style(
  self : TextStyle,
  font_style : FontStyle,
) -> TextStyle {
  { ..self, font_style, }
}

///|
pub fn TextStyle::with_italic(self : TextStyle, italic : Bool) -> TextStyle {
  let font_style = if italic { FontStyle::Italic } else { FontStyle::Normal }
  { ..self, font_style, }
}

///|
pub fn TextStyle::with_wrap(self : TextStyle, wrap : TextWrap) -> TextStyle {
  { ..self, wrap, }
}

///|
/// Updates `max_lines`, normalizing `Some(n)` with `n <= 0` to `None`.
pub fn TextStyle::with_max_lines(
  self : TextStyle,
  max_lines : Int32?,
) -> TextStyle {
  { ..self, max_lines: sanitize_max_lines(max_lines) }
}

///|
/// Result of measuring a shaped text paragraph under a given constraint.
///
/// All floating-point fields are guaranteed finite and non-negative (`>= 0.0`,
/// with `-0.0` normalized to `+0.0`) and `line_count` is guaranteed `>= 0`.
#derive(Eq, Hash, Debug)
pub struct TextMeasureResult {
  priv size : @geom.Size
  priv first_baseline : Double
  priv last_baseline : Double
  priv line_count : Int32
  priv shaped_text_id : @geom.ShapedTextId
}

///|
/// Constructs a sanitized `TextMeasureResult`.
pub fn TextMeasureResult::new(
  size~ : @geom.Size,
  first_baseline? : Double = 0.0,
  last_baseline? : Double = 0.0,
  line_count? : Int32 = 0,
  shaped_text_id? : @geom.ShapedTextId = @geom.ShapedTextId::none(),
) -> TextMeasureResult {
  {
    size,
    first_baseline: @geom.sanitize_non_negative(first_baseline),
    last_baseline: @geom.sanitize_non_negative(last_baseline),
    line_count: if line_count < 0 {
      0
    } else {
      line_count
    },
    shaped_text_id,
  }
}

///|
/// Empty measurement result with zero size, zero baselines, `line_count = 0`,
/// and `ShapedTextId::none()`.
pub fn TextMeasureResult::empty() -> TextMeasureResult {
  {
    size: @geom.Size::zero(),
    first_baseline: 0.0,
    last_baseline: 0.0,
    line_count: 0,
    shaped_text_id: @geom.ShapedTextId::none(),
  }
}

///|
pub fn TextMeasureResult::size(self : TextMeasureResult) -> @geom.Size {
  self.size
}

///|
pub fn TextMeasureResult::first_baseline(self : TextMeasureResult) -> Double {
  self.first_baseline
}

///|
pub fn TextMeasureResult::last_baseline(self : TextMeasureResult) -> Double {
  self.last_baseline
}

///|
pub fn TextMeasureResult::line_count(self : TextMeasureResult) -> Int32 {
  self.line_count
}

///|
pub fn TextMeasureResult::shaped_text_id(
  self : TextMeasureResult,
) -> @geom.ShapedTextId {
  self.shaped_text_id
}

///|
pub fn TextMeasureResult::with_shaped_text_id(
  self : TextMeasureResult,
  shaped_text_id : @geom.ShapedTextId,
) -> TextMeasureResult {
  { ..self, shaped_text_id, }
}
