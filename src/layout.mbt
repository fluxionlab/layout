///|
pub type LayoutNodeId = @geom.LayoutNodeId

///|
pub type ShapedTextId = @geom.ShapedTextId

///|
pub type Point = @geom.Point

///|
pub type Size = @geom.Size

///|
pub type Rect = @geom.Rect

///|
pub type Edges = @geom.Edges

///|
pub type LayoutFrame = @geom.LayoutFrame

///|
pub type LayoutPatch = @geom.LayoutPatch

///|
pub type Dimension = @style.Dimension

///|
pub type DimensionEdges = @style.DimensionEdges

///|
pub type AvailableSpace = @style.AvailableSpace

///|
pub type BoxSizing = @style.BoxSizing

///|
pub type Display = @style.Display

///|
pub type Position = @style.Position

///|
pub type FlexDirection = @style.FlexDirection

///|
pub type FlexWrap = @style.FlexWrap

///|
pub type AlignItems = @style.AlignItems

///|
pub type AlignSelf = @style.AlignSelf

///|
pub type AlignContent = @style.AlignContent

///|
pub type JustifyContent = @style.JustifyContent

///|
pub type Overflow = @style.Overflow

///|
pub type GridMinTrack = @style.GridMinTrack

///|
pub type GridMaxTrack = @style.GridMaxTrack

///|
pub type GridTrackSize = @style.GridTrackSize

///|
pub type GridAutoFlow = @style.GridAutoFlow

///|
pub type GridPlacement = @style.GridPlacement

///|
pub type GridLine = @style.GridLine

///|
pub type BoxStyle = @style.BoxStyle

///|
pub type TextMeasureResult = @text.TextMeasureResult

///|
pub type MonospaceTestMeasurer = @text.MonospaceTestMeasurer

///|
pub using @text {trait TextMeasurer, trait TextLayoutQuery}

///|
pub type LayoutInput = @tree.LayoutInput

///|
pub type LayoutTree = @tree.LayoutTree

///|
pub type RetainedDiagnostics = @tree.RetainedDiagnostics

///|
pub using @tree {trait ChildSolver}

///|
pub type FlexSolveConfig = @flex.FlexSolveConfig

///|
pub type WireFrameHeader = @wire.WireFrameHeader

///|
/// Unified recursive dispatcher connecting `@flex` and `@grid` without circular
/// sub-package imports.
pub struct UnifiedSolver {}

///|
pub fn UnifiedSolver::new() -> UnifiedSolver {
  UnifiedSolver::{ }
}

///|
pub fn UnifiedSolver::solve_node(
  self : UnifiedSolver,
  tree : LayoutTree,
  node : LayoutNodeId,
  input : LayoutInput,
  measurer : &TextMeasurer,
) -> LayoutFrame {
  match tree.style(node) {
    Some(s) =>
      match s.display {
        None => @geom.LayoutFrame::empty()
        Flex => @flex.solve_flex_node(tree, node, input, measurer, self)
        Grid => @grid.solve_grid_node(tree, node, input, measurer, self)
      }
    None => @geom.LayoutFrame::empty()
  }
}

///|
pub impl @tree.ChildSolver for UnifiedSolver with fn compute_child_layout(
  self,
  tree,
  node,
  input,
  measurer,
) {
  self.solve_node(tree, node, input, measurer)
}

///|
pub fn new_tree(rt : @core.Runtime) -> LayoutTree {
  @tree.LayoutTree::new(rt)
}

///|
pub fn snap_to_pixel_grid(value : Double, scale_factor : Double) -> Double {
  @geom.snap_to_pixel_grid(value, scale_factor)
}

///|
pub fn snap_rect_edges(
  unrounded_parent_abs : Point,
  snapped_parent_abs : Point,
  local_rect : Rect,
  scale_factor : Double,
) -> Rect {
  @geom.snap_rect_edges(
    unrounded_parent_abs, snapped_parent_abs, local_rect, scale_factor,
  )
}

///|
pub fn version() -> String {
  "0.1.0"
}
