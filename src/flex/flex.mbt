///|
/// Entry configuration for incremental Flexbox constraint solving (Milestone M2).
#derive(Eq, Debug)
pub struct FlexSolveConfig {
  scale_factor : Double
  viewport : @geom.Size
}

///|
pub fn FlexSolveConfig::new(
  viewport : @geom.Size,
  scale_factor? : Double = 1.0,
) -> FlexSolveConfig {
  { scale_factor, viewport }
}

///|
pub fn placeholder_solver_ready(
  _tree : @tree.LayoutTree,
  _measurer : &@text.TextMeasurer,
  _direction : @style.FlexDirection,
) -> Bool {
  true
}
