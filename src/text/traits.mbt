///|
/// Affinity indicating whether a hit-tested UTF-16 offset associates with the
/// leading edge of the following cluster or the trailing edge of the preceding
/// cluster.
#derive(Eq, Hash, Debug)
pub(all) enum TextAffinity {
  Leading
  Trailing
}

///|
/// Result of hit-testing a local 2D point against a shaped text paragraph.
///
/// `utf16_offset` and `line_index` are guaranteed non-negative (`>= 0`).
#derive(Eq, Hash, Debug)
pub struct TextHitResult {
  priv utf16_offset : Int32
  priv affinity : TextAffinity
  priv line_index : Int32
}

///|
/// Constructs a sanitized `TextHitResult`, clamping negative `utf16_offset` or
/// `line_index` to `0`.
pub fn TextHitResult::new(
  utf16_offset : Int32,
  affinity : TextAffinity,
  line_index : Int32,
) -> TextHitResult {
  {
    utf16_offset: if utf16_offset < 0 {
      0
    } else {
      utf16_offset
    },
    affinity,
    line_index: if line_index < 0 {
      0
    } else {
      line_index
    },
  }
}

///|
/// UTF-16 code-unit offset (`Int32`, `>= 0`).
pub fn TextHitResult::utf16_offset(self : TextHitResult) -> Int32 {
  self.utf16_offset
}

///|
/// Edge affinity (`Leading` or `Trailing`).
pub fn TextHitResult::affinity(self : TextHitResult) -> TextAffinity {
  self.affinity
}

///|
/// Zero-based visual line index (`Int32`, `>= 0`).
pub fn TextHitResult::line_index(self : TextHitResult) -> Int32 {
  self.line_index
}

///|
/// Synchronous host-injectable text measurement and shaped-paragraph release
/// contract.
///
/// Implementations decouple the layout kernel from platform font engines
/// (CoreText / DirectWrite / HarfBuzz / StaticLayout) while returning opaque
/// `ShapedTextId` handles for single-shape reuse across layout and rendering.
///
/// A tree's measurers and queries must share one resource pool. The same ID
/// may appear in multiple caches and frames. `release` reports that this tree
/// has dropped its last local reference. The host can reclaim it only after
/// commit and after all other consumers, including in-flight frames, let go.
pub(open) trait TextMeasurer {
  fn measure(
    Self,
    String,
    TextStyle,
    @style.AvailableSpace,
    @style.AvailableSpace,
  ) -> TextMeasureResult
  fn release(Self, @geom.ShapedTextId) -> Unit
}

///|
/// Synchronous UTF-16 text geometry query contract for caret placement,
/// multi-line selection highlighting, and local-point hit testing.
///
/// All text indices are UTF-16 code-unit offsets (`Int32`), matching MoonBit
/// `String`, JS, Apple `NSRange`, DirectWrite, and Android `CharSequence`.
pub(open) trait TextLayoutQuery {
  fn caret_rect(Self, @geom.ShapedTextId, Int32) -> @geom.Rect?
  fn selection_rects(Self, @geom.ShapedTextId, Int32, Int32) -> Array[@geom.Rect]
  fn hit_test_point(Self, @geom.ShapedTextId, @geom.Point) -> TextHitResult?
}
