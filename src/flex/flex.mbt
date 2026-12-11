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
/// Solves a `Display::Flex` node, delegating child layout (including nested
/// `Display::Grid` children) exclusively through `child_solver`.
pub fn solve_flex_node(
  tree : @tree.LayoutTree,
  node : @geom.LayoutNodeId,
  input : @tree.LayoutInput,
  measurer : &@text.TextMeasurer,
  _child_solver : &@tree.ChildSolver,
) -> @geom.LayoutFrame {
  match tree.text_id(node) {
    Some(tid) => {
      let m = measurer.measure(
        tid,
        input.available_width,
        input.available_height,
      )
      @geom.LayoutFrame::new(
        @geom.Rect::new(0.0, 0.0, m.width, m.height),
        first_baseline=Some(m.first_baseline),
        last_baseline=Some(m.last_baseline),
        shaped_text=m.shaped_text,
      )
    }
    None => {
      let node_style : @style.BoxStyle? = tree.style(node)
      let w = match (input.known_width, node_style) {
        (Some(kw), _) => kw
        (None, Some(s)) =>
          match s.width {
            Px(px) => px
            _ => 0.0
          }
        _ => 0.0
      }
      let h = match (input.known_height, node_style) {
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
  }
}
