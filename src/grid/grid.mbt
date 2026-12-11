///|
/// CSS Grid track sizing specification (Milestone M3).
#derive(Eq, Debug)
pub(all) enum GridTrackSize {
  Auto
  Px(Double)
  Percent(Double)
  Fr(Double)
  MinContent
  MaxContent
}

///|
pub fn placeholder_grid_ready(
  _tree : @tree.LayoutTree,
  _measurer : &@text.TextMeasurer,
  _display : @style.Display,
  _viewport : @geom.Size,
) -> Bool {
  true
}
