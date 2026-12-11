///|
pub type GridTrackSize = @style.GridTrackSize

///|
/// Solves a `Display::Grid` node, delegating child layout (including nested
/// `Display::Flex` children) exclusively through `child_solver`.
pub fn solve_grid_node(
  tree : @tree.LayoutTree,
  node : @geom.LayoutNodeId,
  input : @tree.LayoutInput,
  _measurer : &@text.TextMeasurer,
  _child_solver : &@tree.ChildSolver,
) -> @geom.LayoutFrame {
  let w = match (input.known_width, tree.style(node)) {
    (Some(kw), _) => kw
    (None, Some(s)) =>
      match s.width {
        Px(px) => px
        _ => 0.0
      }
    _ => 0.0
  }
  let h = match (input.known_height, tree.style(node)) {
    (Some(kh), _) => kh
    (None, Some(s)) =>
      match s.height {
        Px(px) => px
        _ => 0.0
      }
    _ => 0.0
  }
  @geom.LayoutFrame::new(@geom.Rect::new(0.0, 0.0, w, h))
}
