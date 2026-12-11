///|
/// Ergonomic style, dimension, edge, and CSS Grid track builders for downstream
/// consumers importing only `fluxionlab/layout`.

///|
/// Constructs a logical-pixel `Dimension::Px`.
pub fn px(value : Double) -> @style.Dimension {
  @style.Dimension::px(value)
}

///|
/// Constructs a fractional percentage `Dimension::Percent` (`0.5` == 50%).
pub fn percent(value : Double) -> @style.Dimension {
  @style.Dimension::percent(value)
}

///|
/// Constructs `Dimension::Auto`.
pub fn auto_dim() -> @style.Dimension {
  @style.Dimension::auto()
}

///|
/// Constructs a logical-pixel `LengthPercentage::Px`.
pub fn lp_px(value : Double) -> @style.LengthPercentage {
  @style.LengthPercentage::px(value)
}

///|
/// Constructs a fractional percentage `LengthPercentage::Percent`.
pub fn lp_percent(value : Double) -> @style.LengthPercentage {
  @style.LengthPercentage::percent(value)
}

///|
/// Constructs a flexible CSS Grid track `GridTrackSize::Fr`.
pub fn fr(weight : Double) -> @style.GridTrackSize {
  @style.GridTrackSize::fr(weight)
}

///|
/// Constructs a fixed logical-pixel CSS Grid track `GridTrackSize::Px`.
pub fn track_px(value : Double) -> @style.GridTrackSize {
  @style.GridTrackSize::px(value)
}

///|
/// Constructs a percentage CSS Grid track `GridTrackSize::Percent`.
pub fn track_percent(value : Double) -> @style.GridTrackSize {
  @style.GridTrackSize::percent(value)
}

///|
/// Constructs an `Auto` CSS Grid track.
pub fn track_auto() -> @style.GridTrackSize {
  @style.GridTrackSize::auto()
}

///|
/// Constructs a `MinContent` CSS Grid track.
pub fn track_min_content() -> @style.GridTrackSize {
  @style.GridTrackSize::min_content()
}

///|
/// Constructs a `MaxContent` CSS Grid track.
pub fn track_max_content() -> @style.GridTrackSize {
  @style.GridTrackSize::max_content()
}

///|
/// Constructs a `MinMax(min, max)` CSS Grid track.
pub fn track_minmax(
  min_track : @style.GridMinTrack,
  max_track : @style.GridMaxTrack,
) -> @style.GridTrackSize {
  @style.GridTrackSize::minmax(min_track, max_track)
}

///|
/// Constructs a repeated CSS Grid track template `Repeat(count, tracks)`.
pub fn track_repeat(
  count : Int32,
  tracks : Array[@style.GridTrackSize],
) -> @style.GridTrackSize {
  @style.GridTrackSize::repeat(count, tracks)
}

///|
/// Constructs uniform logical-pixel `LengthPercentageEdges` (padding/border).
pub fn edges_uniform(all : Double) -> @style.LengthPercentageEdges {
  @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(all))
}

///|
/// Constructs symmetric `(horizontal, vertical)` logical-pixel
/// `LengthPercentageEdges`.
pub fn edges_xy(
  horizontal : Double,
  vertical : Double,
) -> @style.LengthPercentageEdges {
  @style.LengthPercentageEdges::xy(
    @style.LengthPercentage::px(horizontal),
    @style.LengthPercentage::px(vertical),
  )
}

///|
/// Constructs uniform `DimensionEdges` (margin/inset).
pub fn dim_edges_uniform(all : @style.Dimension) -> @style.DimensionEdges {
  @style.DimensionEdges::uniform(all)
}

///|
/// Constructs symmetric `(horizontal, vertical)` `DimensionEdges`.
pub fn dim_edges_xy(
  horizontal : @style.Dimension,
  vertical : @style.Dimension,
) -> @style.DimensionEdges {
  @style.DimensionEdges::xy(horizontal, vertical)
}

///|
/// Constructs a `BoxStyle` with `Display::Flex` and `FlexDirection::Row`.
pub fn flex_row() -> @style.BoxStyle {
  @style.BoxStyle::default()
  .with_display(@style.Display::Flex)
  .with_flex_direction(@style.FlexDirection::Row)
}

///|
/// Constructs a `BoxStyle` with `Display::Flex` and `FlexDirection::Column`.
pub fn flex_column() -> @style.BoxStyle {
  @style.BoxStyle::default()
  .with_display(@style.Display::Flex)
  .with_flex_direction(@style.FlexDirection::Column)
}

///|
/// Constructs a `BoxStyle` with `Display::Grid` and optional explicit column
/// and row track templates.
pub fn grid_style(
  columns? : Array[@style.GridTrackSize],
  rows? : Array[@style.GridTrackSize],
) -> @style.BoxStyle {
  let mut style = @style.BoxStyle::default().with_display(@style.Display::Grid)
  match columns {
    Some(cols) => style = style.with_grid_template_columns(cols)
    None => ()
  }
  match rows {
    Some(rs) => style = style.with_grid_template_rows(rs)
    None => ()
  }
  style
}

///|
/// Constructs a `BoxStyle` with `Display::Block`.
pub fn block_style() -> @style.BoxStyle {
  @style.BoxStyle::default().with_display(@style.Display::Block)
}
