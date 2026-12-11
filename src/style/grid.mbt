///|
/// Maximum nesting depth allowed when expanding nested `GridTrackSize::Repeat`
/// entries in `GridTrackSize::expand_tracks`, preventing unbounded recursion.
const MAX_REPEAT_EXPAND_DEPTH : Int = 16

///|
/// Minimum sizing function of a CSS Grid track.
///
/// Read-only `pub enum`: `Px` and proportional `Percent` (`0.0..1.0` =
/// `0%..100%`) payloads are guaranteed finite and non-negative.
#derive(Eq, Hash, Debug)
pub enum GridMinTrack {
  Auto
  MinContent
  MaxContent
  Px(Double)
  Percent(Double)
}

///|
pub fn GridMinTrack::auto() -> GridMinTrack {
  Auto
}

///|
pub fn GridMinTrack::min_content() -> GridMinTrack {
  MinContent
}

///|
pub fn GridMinTrack::max_content() -> GridMinTrack {
  MaxContent
}

///|
pub fn GridMinTrack::px(v : Double) -> GridMinTrack {
  Px(@geom.sanitize_non_negative(v))
}

///|
/// Proportional percentage (`0.5` = `50%`, `1.0` = `100%`), clamped to
/// finite non-negative values.
pub fn GridMinTrack::percent(v : Double) -> GridMinTrack {
  Percent(@geom.sanitize_non_negative(v))
}

///|
pub fn GridMinTrack::try_px(v : Double) -> GridMinTrack? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Px(x))
    _ => None
  }
}

///|
pub fn GridMinTrack::try_percent(v : Double) -> GridMinTrack? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Percent(x))
    _ => None
  }
}

///|
/// Maximum sizing function of a CSS Grid track.
///
/// Read-only `pub enum`: `Px`, proportional `Percent` (`0.0..1.0` = `0%..100%`),
/// and flexible `Fr` payloads are guaranteed finite and non-negative.
#derive(Eq, Hash, Debug)
pub enum GridMaxTrack {
  Auto
  MinContent
  MaxContent
  Px(Double)
  Percent(Double)
  Fr(Double)
}

///|
pub fn GridMaxTrack::auto() -> GridMaxTrack {
  Auto
}

///|
pub fn GridMaxTrack::min_content() -> GridMaxTrack {
  MinContent
}

///|
pub fn GridMaxTrack::max_content() -> GridMaxTrack {
  MaxContent
}

///|
pub fn GridMaxTrack::px(v : Double) -> GridMaxTrack {
  Px(@geom.sanitize_non_negative(v))
}

///|
/// Proportional percentage (`0.5` = `50%`, `1.0` = `100%`), clamped to
/// finite non-negative values.
pub fn GridMaxTrack::percent(v : Double) -> GridMaxTrack {
  Percent(@geom.sanitize_non_negative(v))
}

///|
pub fn GridMaxTrack::fr(v : Double) -> GridMaxTrack {
  Fr(@geom.sanitize_non_negative(v))
}

///|
pub fn GridMaxTrack::try_px(v : Double) -> GridMaxTrack? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Px(x))
    _ => None
  }
}

///|
pub fn GridMaxTrack::try_percent(v : Double) -> GridMaxTrack? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Percent(x))
    _ => None
  }
}

///|
pub fn GridMaxTrack::try_fr(v : Double) -> GridMaxTrack? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Fr(x))
    _ => None
  }
}

///|
/// CSS Grid track sizing entry supporting single tracks, `MinMax(min, max)`,
/// and `Repeat(count, tracks)` repetition descriptors.
///
/// Read-only `pub enum`: all numeric payloads are guaranteed finite and
/// non-negative, and `Repeat` defensively copies its track array on
/// construction.
#derive(Eq, Hash, Debug)
pub enum GridTrackSize {
  Auto
  MinContent
  MaxContent
  Px(Double)
  Percent(Double)
  Fr(Double)
  MinMax(GridMinTrack, GridMaxTrack)
  Repeat(Int32, Array[GridTrackSize])
}

///|
pub fn GridTrackSize::auto() -> GridTrackSize {
  Auto
}

///|
pub fn GridTrackSize::min_content() -> GridTrackSize {
  MinContent
}

///|
pub fn GridTrackSize::max_content() -> GridTrackSize {
  MaxContent
}

///|
pub fn GridTrackSize::px(v : Double) -> GridTrackSize {
  Px(@geom.sanitize_non_negative(v))
}

///|
/// Proportional percentage (`0.5` = `50%`, `1.0` = `100%`), clamped to
/// finite non-negative values.
pub fn GridTrackSize::percent(v : Double) -> GridTrackSize {
  Percent(@geom.sanitize_non_negative(v))
}

///|
pub fn GridTrackSize::fr(v : Double) -> GridTrackSize {
  Fr(@geom.sanitize_non_negative(v))
}

///|
pub fn GridTrackSize::minmax(
  min : GridMinTrack,
  max : GridMaxTrack,
) -> GridTrackSize {
  MinMax(min, max)
}

///|
fn clone_track_depth(track : GridTrackSize, depth : Int) -> GridTrackSize {
  match track {
    Repeat(count, inner) =>
      if depth >= MAX_REPEAT_EXPAND_DEPTH {
        Repeat(0, [])
      } else {
        Repeat(count, clone_tracks_depth(inner, depth + 1))
      }
    other => other
  }
}

///|
fn clone_tracks_depth(
  tracks : Array[GridTrackSize],
  depth : Int,
) -> Array[GridTrackSize] {
  let out : Array[GridTrackSize] = Array(capacity=tracks.length())
  for i = 0; i < tracks.length(); i = i + 1 {
    out.push(clone_track_depth(tracks[i], depth))
  }
  out
}

///|
fn clone_tracks(tracks : Array[GridTrackSize]) -> Array[GridTrackSize] {
  clone_tracks_depth(tracks, 0)
}

///|
/// Constructs a `Repeat(count, tracks)` track template. Negative `count`
/// values are clamped to `0`, and `tracks` is defensively deep-copied.
pub fn GridTrackSize::repeat(
  count : Int32,
  tracks : Array[GridTrackSize],
) -> GridTrackSize {
  let n : Int32 = if count < 0 { 0 } else { count }
  Repeat(n, clone_tracks_depth(tracks, 1))
}

///|
pub fn GridTrackSize::try_px(v : Double) -> GridTrackSize? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Px(x))
    _ => None
  }
}

///|
pub fn GridTrackSize::try_percent(v : Double) -> GridTrackSize? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Percent(x))
    _ => None
  }
}

///|
pub fn GridTrackSize::try_fr(v : Double) -> GridTrackSize? {
  match @geom.try_finite(v) {
    Some(x) if x >= 0.0 => Some(Fr(x))
    _ => None
  }
}

///|
fn expand_tracks_into(
  tracks : Array[GridTrackSize],
  depth : Int,
  out : Array[GridTrackSize],
) -> Unit {
  for i = 0; i < tracks.length(); i = i + 1 {
    match tracks[i] {
      Repeat(count, inner) => {
        if count <= 0 || inner.is_empty() || depth >= MAX_REPEAT_EXPAND_DEPTH {
          continue
        }
        let expanded_inner : Array[GridTrackSize] = []
        expand_tracks_into(inner, depth + 1, expanded_inner)
        if expanded_inner.is_empty() {
          continue
        }
        let mut r : Int32 = 0
        while r < count {
          for j = 0; j < expanded_inner.length(); j = j + 1 {
            out.push(expanded_inner[j])
          }
          r = r + 1
        }
      }
      track => out.push(track)
    }
  }
}

///|
/// Flattens all `GridTrackSize::Repeat` entries into a linear array of concrete
/// track sizing definitions.
///
/// - `Repeat` with `count <= 0` or empty inner tracks expands to zero tracks.
/// - Nested `Repeat` entries are expanded up to `MAX_REPEAT_EXPAND_DEPTH`
///   levels deep; deeper nested repeats are safely dropped to guarantee
///   bounded stack depth and a strictly flat output with no remaining `Repeat`.
pub fn GridTrackSize::expand_tracks(
  tracks : Array[GridTrackSize],
) -> Array[GridTrackSize] {
  let out : Array[GridTrackSize] = []
  expand_tracks_into(tracks, 0, out)
  out
}

///|
/// CSS Grid auto-placement flow algorithm.
#derive(Eq, Hash, Debug)
pub(all) enum GridAutoFlow {
  Row
  Column
  RowDense
  ColumnDense
}

///|
/// Default `GridAutoFlow` (`Row`).
pub fn GridAutoFlow::default() -> GridAutoFlow {
  Row
}

///|
/// CSS Grid placement line specification.
///
/// Read-only `pub enum`: `Index(0)` is normalized to `Auto`, and `Span(n)` is
/// clamped to `n >= 1`. Negative non-zero `Index` values are preserved as valid
/// CSS end-relative grid lines.
#derive(Eq, Hash, Debug)
pub enum GridLine {
  Auto
  Index(Int32)
  Span(Int32)
}

///|
pub fn GridLine::auto() -> GridLine {
  Auto
}

///|
/// Constructs `GridLine::Index(n)` for `n != 0`, or normalizes `0` to `Auto`.
pub fn GridLine::index(n : Int32) -> GridLine {
  if n == 0 {
    Auto
  } else {
    Index(n)
  }
}

///|
/// Constructs `GridLine::Span(n)` clamping `n < 1` to `1`.
pub fn GridLine::span(n : Int32) -> GridLine {
  if n < 1 {
    Span(1)
  } else {
    Span(n)
  }
}

///|
/// Constructs `Some(GridLine::Index(n))` iff `n != 0`; otherwise `None`.
pub fn GridLine::try_index(n : Int32) -> GridLine? {
  if n == 0 {
    None
  } else {
    Some(Index(n))
  }
}

///|
/// Constructs `Some(GridLine::Span(n))` iff `n >= 1`; otherwise `None`.
pub fn GridLine::try_span(n : Int32) -> GridLine? {
  if n < 1 {
    None
  } else {
    Some(Span(n))
  }
}

///|
pub fn GridLine::is_auto(self : GridLine) -> Bool {
  match self {
    Auto => true
    Index(_) | Span(_) => false
  }
}

///|
/// Row and column start/end placement lines for a grid item.
#derive(Eq, Hash, Debug)
pub(all) struct GridPlacement {
  row_start : GridLine
  row_end : GridLine
  column_start : GridLine
  column_end : GridLine
}

///|
/// Default `GridPlacement` with all four lines set to `GridLine::Auto`.
pub fn GridPlacement::auto() -> GridPlacement {
  { row_start: Auto, row_end: Auto, column_start: Auto, column_end: Auto }
}

///|
/// Default `GridPlacement` (`GridPlacement::auto()`).
pub fn GridPlacement::default() -> GridPlacement {
  GridPlacement::auto()
}

///|
/// Constructs a `GridPlacement` with optional labelled start/end lines
/// defaulting to `GridLine::Auto`.
pub fn GridPlacement::new(
  row_start? : GridLine = Auto,
  row_end? : GridLine = Auto,
  column_start? : GridLine = Auto,
  column_end? : GridLine = Auto,
) -> GridPlacement {
  { row_start, row_end, column_start, column_end }
}

///|
/// Convenience constructor specifying only `row_start` and `column_start`.
pub fn GridPlacement::row_col(
  row : GridLine,
  column : GridLine,
) -> GridPlacement {
  { row_start: row, row_end: Auto, column_start: column, column_end: Auto }
}

///|
pub fn GridPlacement::with_row_start(
  self : GridPlacement,
  row_start : GridLine,
) -> GridPlacement {
  { ..self, row_start, }
}

///|
pub fn GridPlacement::with_row_end(
  self : GridPlacement,
  row_end : GridLine,
) -> GridPlacement {
  { ..self, row_end, }
}

///|
pub fn GridPlacement::with_column_start(
  self : GridPlacement,
  column_start : GridLine,
) -> GridPlacement {
  { ..self, column_start, }
}

///|
pub fn GridPlacement::with_column_end(
  self : GridPlacement,
  column_end : GridLine,
) -> GridPlacement {
  { ..self, column_end, }
}

///|
pub fn GridPlacement::with_row(
  self : GridPlacement,
  start : GridLine,
  end : GridLine,
) -> GridPlacement {
  { ..self, row_start: start, row_end: end }
}

///|
pub fn GridPlacement::with_column(
  self : GridPlacement,
  start : GridLine,
  end : GridLine,
) -> GridPlacement {
  { ..self, column_start: start, column_end: end }
}
