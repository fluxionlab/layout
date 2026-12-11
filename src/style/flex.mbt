///|
/// Main-axis direction of a Flexbox container.
#derive(Eq, Hash, Debug)
pub(all) enum FlexDirection {
  Row
  RowReverse
  Column
  ColumnReverse
}

///|
/// Default `FlexDirection` (`Row`).
pub fn FlexDirection::default() -> FlexDirection {
  Row
}

///|
/// Returns `true` for `Row` and `RowReverse`.
pub fn FlexDirection::is_row(self : FlexDirection) -> Bool {
  match self {
    Row | RowReverse => true
    Column | ColumnReverse => false
  }
}

///|
/// Returns `true` for `Column` and `ColumnReverse`.
pub fn FlexDirection::is_column(self : FlexDirection) -> Bool {
  !self.is_row()
}

///|
/// Returns `true` for `RowReverse` and `ColumnReverse`.
pub fn FlexDirection::is_reverse(self : FlexDirection) -> Bool {
  match self {
    RowReverse | ColumnReverse => true
    Row | Column => false
  }
}

///|
/// Wrapping behavior of a Flexbox container.
#derive(Eq, Hash, Debug)
pub(all) enum FlexWrap {
  NoWrap
  Wrap
  WrapReverse
}

///|
/// Default `FlexWrap` (`NoWrap`).
pub fn FlexWrap::default() -> FlexWrap {
  NoWrap
}

///|
/// Main-axis alignment of items within a Flexbox line or Grid tracks.
#derive(Eq, Hash, Debug)
pub(all) enum JustifyContent {
  FlexStart
  FlexEnd
  Center
  SpaceBetween
  SpaceAround
  SpaceEvenly
}

///|
/// Default `JustifyContent` (`FlexStart`).
pub fn JustifyContent::default() -> JustifyContent {
  FlexStart
}

///|
/// Default cross-axis alignment of children within a container.
#derive(Eq, Hash, Debug)
pub(all) enum AlignItems {
  Stretch
  FlexStart
  FlexEnd
  Center
  Baseline
}

///|
/// Default `AlignItems` (`Stretch`).
pub fn AlignItems::default() -> AlignItems {
  Stretch
}

///|
/// Per-item cross-axis alignment override (`Auto` inherits parent `AlignItems`).
#derive(Eq, Hash, Debug)
pub(all) enum AlignSelf {
  Auto
  Stretch
  FlexStart
  FlexEnd
  Center
  Baseline
}

///|
/// Default `AlignSelf` (`Auto`).
pub fn AlignSelf::default() -> AlignSelf {
  Auto
}

///|
/// Resolves `AlignSelf` against a parent container's `AlignItems`.
pub fn AlignSelf::resolve(
  self : AlignSelf,
  parent_align_items : AlignItems,
) -> AlignItems {
  match self {
    Auto => parent_align_items
    Stretch => AlignItems::Stretch
    FlexStart => AlignItems::FlexStart
    FlexEnd => AlignItems::FlexEnd
    Center => AlignItems::Center
    Baseline => AlignItems::Baseline
  }
}

///|
/// Multi-line cross-axis distribution of wrapped flex lines or grid tracks.
#derive(Eq, Hash, Debug)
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
/// Default `AlignContent` (`Stretch`).
pub fn AlignContent::default() -> AlignContent {
  Stretch
}
