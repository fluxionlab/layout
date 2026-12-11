///|
/// CSS / Flexbox / Grid dimension in logical pixels or percentage (`0.0..1.0`).
#derive(Eq, Debug)
pub(all) enum Dimension {
  Auto
  Px(Double)
  Percent(Double)
}

///|
/// Four-sided `Dimension` edges supporting `Auto` and `Percent` (required for
/// W3C Flexbox `margin: auto` alignment and `Position::Absolute` `inset`).
#derive(Eq, Debug)
pub(all) struct DimensionEdges {
  top : Dimension
  right : Dimension
  bottom : Dimension
  left : Dimension
}

///|
pub fn DimensionEdges::all(v : Dimension) -> DimensionEdges {
  { top: v, right: v, bottom: v, left: v }
}

///|
pub fn DimensionEdges::zero() -> DimensionEdges {
  DimensionEdges::all(Px(0.0))
}

///|
pub fn DimensionEdges::auto() -> DimensionEdges {
  DimensionEdges::all(Auto)
}

///|
/// Constraint passed down from parent to child during layout negotiation.
#derive(Eq, Debug)
pub(all) enum AvailableSpace {
  Definite(Double)
  MinContent
  MaxContent
}

///|
#derive(Eq, Debug)
pub(all) enum BoxSizing {
  BorderBox
  ContentBox
}

///|
#derive(Eq, Debug)
pub(all) enum Display {
  Flex
  Grid
  None
}

///|
#derive(Eq, Debug)
pub(all) enum Position {
  Relative
  Absolute
}

///|
#derive(Eq, Debug)
pub(all) enum FlexDirection {
  Row
  Column
  RowReverse
  ColumnReverse
}

///|
#derive(Eq, Debug)
pub(all) enum FlexWrap {
  NoWrap
  Wrap
  WrapReverse
}

///|
#derive(Eq, Debug)
pub(all) enum AlignItems {
  Stretch
  FlexStart
  FlexEnd
  Center
  Baseline
}

///|
#derive(Eq, Debug)
pub(all) enum AlignSelf {
  Auto
  Stretch
  FlexStart
  FlexEnd
  Center
  Baseline
}

///|
#derive(Eq, Debug)
pub(all) enum AlignContent {
  Stretch
  FlexStart
  FlexEnd
  Center
  SpaceBetween
  SpaceAround
  SpaceEvenly
}

///|
#derive(Eq, Debug)
pub(all) enum JustifyContent {
  Stretch
  FlexStart
  FlexEnd
  Center
  SpaceBetween
  SpaceAround
  SpaceEvenly
}

///|
#derive(Eq, Debug)
pub(all) enum Overflow {
  Visible
  Hidden
  Scroll
}

///|
#derive(Eq, Debug)
pub(all) enum GridMinTrack {
  Auto
  Px(Double)
  Percent(Double)
  MinContent
  MaxContent
}

///|
#derive(Eq, Debug)
pub(all) enum GridMaxTrack {
  Auto
  Px(Double)
  Percent(Double)
  Fr(Double)
  MinContent
  MaxContent
}

///|
/// CSS Grid track sizing function (placed in `style` so `BoxStyle` embeds
/// Grid templates directly without cyclic imports with `src/grid`).
#derive(Eq, Debug)
pub(all) enum GridTrackSize {
  Auto
  Px(Double)
  Percent(Double)
  Fr(Double)
  MinContent
  MaxContent
  MinMax(min~ : GridMinTrack, max~ : GridMaxTrack)
}

///|
#derive(Eq, Debug)
pub(all) enum GridAutoFlow {
  Row
  Column
  RowDense
  ColumnDense
}

///|
#derive(Eq, Debug)
pub(all) enum GridPlacement {
  Auto
  Line(Int32)
  Span(Int32)
}

///|
#derive(Eq, Debug)
pub(all) struct GridLine {
  start : GridPlacement
  end : GridPlacement
}

///|
pub fn GridLine::auto() -> GridLine {
  { start: Auto, end: Auto }
}

///|
/// Complete cross-platform box, Flexbox, and CSS Grid style descriptor.
/// Never store `NaN` in `Double` fields (use `None` for unset optional scalars)
/// so `Eq` short-circuiting in `@delta` never loops.
#derive(Eq, Debug)
pub(all) struct BoxStyle {
  box_sizing : BoxSizing
  display : Display
  position : Position
  direction : FlexDirection
  wrap : FlexWrap
  align_items : AlignItems
  align_self : AlignSelf
  align_content : AlignContent
  justify_content : JustifyContent
  justify_items : AlignItems
  justify_self : AlignSelf
  overflow_x : Overflow
  overflow_y : Overflow
  width : Dimension
  height : Dimension
  min_width : Dimension
  min_height : Dimension
  max_width : Dimension
  max_height : Dimension
  aspect_ratio : Double?
  flex_grow : Double
  flex_shrink : Double
  flex_basis : Dimension
  row_gap : Double
  column_gap : Double
  inset : DimensionEdges
  margin : DimensionEdges
  padding : @geom.Edges
  border : @geom.Edges
  grid_template_rows : Array[GridTrackSize]
  grid_template_columns : Array[GridTrackSize]
  grid_auto_rows : Array[GridTrackSize]
  grid_auto_columns : Array[GridTrackSize]
  grid_auto_flow : GridAutoFlow
  grid_row : GridLine
  grid_column : GridLine
}

///|
pub fn BoxStyle::default() -> BoxStyle {
  {
    box_sizing: BorderBox,
    display: Flex,
    position: Relative,
    direction: Row,
    wrap: NoWrap,
    align_items: Stretch,
    align_self: Auto,
    align_content: Stretch,
    justify_content: FlexStart,
    justify_items: Stretch,
    justify_self: Auto,
    overflow_x: Visible,
    overflow_y: Visible,
    width: Auto,
    height: Auto,
    min_width: Auto,
    min_height: Auto,
    max_width: Auto,
    max_height: Auto,
    aspect_ratio: None,
    flex_grow: 0.0,
    flex_shrink: 1.0,
    flex_basis: Auto,
    row_gap: 0.0,
    column_gap: 0.0,
    inset: DimensionEdges::auto(),
    margin: DimensionEdges::zero(),
    padding: @geom.Edges::zero(),
    border: @geom.Edges::zero(),
    grid_template_rows: [],
    grid_template_columns: [],
    grid_auto_rows: [],
    grid_auto_columns: [],
    grid_auto_flow: Row,
    grid_row: GridLine::auto(),
    grid_column: GridLine::auto(),
  }
}
