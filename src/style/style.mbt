///|
/// CSS / Flexbox dimension value in logical pixels or percentage (`0.0..1.0`).
#derive(Eq, Debug)
pub(all) enum Dimension {
  Auto
  Px(Double)
  Percent(Double)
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
pub(all) enum JustifyContent {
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
/// Canonical cross-platform box & flex layout style descriptor.
#derive(Eq, Debug)
pub struct BoxStyle {
  display : Display
  position : Position
  direction : FlexDirection
  wrap : FlexWrap
  align_items : AlignItems
  align_self : AlignSelf
  justify_content : JustifyContent
  overflow_x : Overflow
  overflow_y : Overflow
  width : Dimension
  height : Dimension
  min_width : Dimension
  min_height : Dimension
  max_width : Dimension
  max_height : Dimension
  flex_grow : Double
  flex_shrink : Double
  flex_basis : Dimension
  row_gap : Double
  column_gap : Double
  padding : @geom.Edges
  border : @geom.Edges
  margin : @geom.Edges
}

///|
pub fn BoxStyle::default() -> BoxStyle {
  {
    display: Flex,
    position: Relative,
    direction: Row,
    wrap: NoWrap,
    align_items: Stretch,
    align_self: Auto,
    justify_content: FlexStart,
    overflow_x: Visible,
    overflow_y: Visible,
    width: Auto,
    height: Auto,
    min_width: Auto,
    min_height: Auto,
    max_width: Auto,
    max_height: Auto,
    flex_grow: 0.0,
    flex_shrink: 1.0,
    flex_basis: Auto,
    row_gap: 0.0,
    column_gap: 0.0,
    padding: @geom.Edges::zero(),
    border: @geom.Edges::zero(),
    margin: @geom.Edges::zero(),
  }
}
