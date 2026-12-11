///|
/// Result returned by a host `TextMeasurer`, bundling intrinsic dimensions,
/// first/last baselines, and a pinned host shaped-paragraph ID (`ShapedTextId`)
/// passed straight through to rendering so text is never shaped twice.
#derive(Eq, Debug)
pub struct TextMeasureResult {
  width : Double
  height : Double
  first_baseline : Double
  last_baseline : Double
  shaped_text : @geom.ShapedTextId
}

///|
pub fn TextMeasureResult::new(
  width : Double,
  height : Double,
  first_baseline : Double,
  last_baseline? : Double = first_baseline,
  shaped_text? : @geom.ShapedTextId = @geom.ShapedTextId::none(),
) -> TextMeasureResult {
  { width, height, first_baseline, last_baseline, shaped_text }
}

///|
/// Pure synchronous text-measurement and handle-release contract injected by
/// L3/L4 hosts (`CoreText`, `DirectWrite`, `StaticLayout`, Canvas, or test
/// fixtures). L4 must keep any returned `ShapedTextId` pinned until `release`
/// is invoked.
pub(open) trait TextMeasurer {
  measure(
    Self,
    text_id : Int32,
    max_width : @style.AvailableSpace,
    max_height : @style.AvailableSpace,
  ) -> TextMeasureResult
  release(Self, shaped_text : @geom.ShapedTextId) -> Unit
}

///|
/// UTF-16 code-unit caret, multi-line selection, and point hit-test query
/// contract over a pinned `ShapedTextId` (powering Desktop L3 IME candidate
/// windows and custom text editing).
pub(open) trait TextLayoutQuery {
  caret_rect(
    Self,
    shaped_text : @geom.ShapedTextId,
    utf16_offset : Int32,
    affinity_upstream : Bool,
  ) -> @geom.Rect
  selection_rects(
    Self,
    shaped_text : @geom.ShapedTextId,
    start_utf16 : Int32,
    end_utf16 : Int32,
  ) -> Array[@geom.Rect]
  hit_test_point(
    Self,
    shaped_text : @geom.ShapedTextId,
    local_x : Double,
    local_y : Double,
  ) -> (Int32, Bool)
}

///|
/// Deterministic monospace measurer for pure-memory unit & conformance tests,
/// tracking UTF-16 character counts per `text_id` and recording released
/// `ShapedTextId` handles.
pub struct MonospaceTestMeasurer {
  glyph_width : Double
  line_height : Double
  baseline_ratio : Double
  priv lengths : Map[Int32, Int32]
  priv released : Array[@geom.ShapedTextId]
}

///|
pub fn MonospaceTestMeasurer::new(
  glyph_width? : Double = 8.0,
  line_height? : Double = 16.0,
  baseline_ratio? : Double = 0.8,
) -> MonospaceTestMeasurer {
  {
    glyph_width,
    line_height,
    baseline_ratio,
    lengths: {},
    released: [],
  }
}

///|
pub fn MonospaceTestMeasurer::set_text_length(
  self : MonospaceTestMeasurer,
  text_id : Int32,
  utf16_len : Int32,
) -> Unit {
  self.lengths[text_id] = if utf16_len < 0 { 0 } else { utf16_len }
}

///|
pub fn MonospaceTestMeasurer::released_handles(
  self : MonospaceTestMeasurer,
) -> Array[@geom.ShapedTextId] {
  self.released
}

///|
pub impl TextMeasurer for MonospaceTestMeasurer with measure(
  self,
  text_id,
  max_width,
  _max_height,
) {
  let char_count = self.lengths.get(text_id).unwrap_or(0)
  if char_count <= 0 || !(self.glyph_width > 0.0) || !(self.line_height > 0.0) {
    return TextMeasureResult::new(0.0, 0.0, 0.0)
  }
  let total_w = char_count.to_double() * self.glyph_width
  let (w, lines) = match max_width {
    MaxContent => (total_w, 1.0)
    MinContent => (self.glyph_width, char_count.to_double())
    Definite(limit) =>
      if !(limit > 0.0) || limit.is_nan() {
        (self.glyph_width, char_count.to_double())
      } else if limit.is_inf() || total_w <= limit {
        (total_w, 1.0)
      } else if limit <= self.glyph_width {
        (self.glyph_width, char_count.to_double())
      } else {
        let per_line = (limit / self.glyph_width).floor()
        let line_count = (char_count.to_double() / per_line).ceil()
        (per_line * self.glyph_width, line_count)
      }
  }
  let first_base = self.line_height * self.baseline_ratio
  let last_base = (lines - 1.0) * self.line_height + first_base
  TextMeasureResult::new(
    w,
    lines * self.line_height,
    first_base,
    last_baseline=last_base,
    shaped_text=@geom.ShapedTextId::from_raw(text_id),
  )
}

///|
pub impl TextMeasurer for MonospaceTestMeasurer with release(self, shaped_text) {
  if shaped_text.is_present() {
    self.released.push(shaped_text)
  }
}
