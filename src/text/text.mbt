///|
/// Result returned by a host `TextMeasurer`, bundling intrinsic dimensions,
/// first baseline offset, and an opaque shaped-paragraph ID (`ShapedTextId`)
/// passed straight through to rendering so text is never shaped twice.
#derive(Eq, Debug)
pub struct TextMeasureResult {
  width : Double
  height : Double
  first_baseline : Double
  shaped_text : @geom.ShapedTextId
}

///|
pub fn TextMeasureResult::new(
  width : Double,
  height : Double,
  first_baseline : Double,
  shaped_text? : @geom.ShapedTextId = @geom.ShapedTextId::none(),
) -> TextMeasureResult {
  { width, height, first_baseline, shaped_text }
}

///|
/// Pure synchronous text-measurement contract injected by L3/L4 hosts
/// (`CoreText`, `DirectWrite`, `StaticLayout`, Canvas, or deterministic test
/// fixtures).
pub(open) trait TextMeasurer {
  measure(
    Self,
    text_key : Int32,
    char_count : Int32,
    max_width : @style.AvailableSpace,
  ) -> TextMeasureResult
}

///|
/// Deterministic monospace measurer for pure-memory unit & conformance tests.
pub struct MonospaceTestMeasurer {
  glyph_width : Double
  line_height : Double
  baseline_ratio : Double
}

///|
pub fn MonospaceTestMeasurer::new(
  glyph_width? : Double = 8.0,
  line_height? : Double = 16.0,
  baseline_ratio? : Double = 0.8,
) -> MonospaceTestMeasurer {
  { glyph_width, line_height, baseline_ratio }
}

///|
pub impl TextMeasurer for MonospaceTestMeasurer with measure(
  self,
  text_key,
  char_count,
  max_width,
) {
  if char_count <= 0 {
    return TextMeasureResult::new(0.0, 0.0, 0.0)
  }
  let total_w = char_count.to_double() * self.glyph_width
  let (w, lines) = match max_width {
    MaxContent => (total_w, 1.0)
    MinContent => (self.glyph_width, char_count.to_double())
    Definite(limit) =>
      if limit <= self.glyph_width {
        (self.glyph_width, char_count.to_double())
      } else if total_w <= limit {
        (total_w, 1.0)
      } else {
        let per_line = (limit / self.glyph_width).floor()
        let line_count = (char_count.to_double() / per_line).ceil()
        (per_line * self.glyph_width, line_count)
      }
  }
  TextMeasureResult::new(
    w,
    lines * self.line_height,
    self.line_height * self.baseline_ratio,
    shaped_text=@geom.ShapedTextId::from_raw(text_key),
  )
}
