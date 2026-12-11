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
pub type BoxStyle = @style.BoxStyle

///|
pub type TextMeasureResult = @text.TextMeasureResult

///|
pub type MonospaceTestMeasurer = @text.MonospaceTestMeasurer

///|
pub type LayoutTree = @tree.LayoutTree

///|
pub type RetainedDiagnostics = @tree.RetainedDiagnostics

///|
pub type FlexSolveConfig = @flex.FlexSolveConfig

///|
pub type GridTrackSize = @grid.GridTrackSize

///|
pub type WireFrameHeader = @wire.WireFrameHeader

///|
pub fn new_tree(rt : @core.Runtime) -> LayoutTree {
  @tree.LayoutTree::new(rt)
}

///|
pub fn snap_to_pixel_grid(value : Double, scale_factor : Double) -> Double {
  @geom.snap_to_pixel_grid(value, scale_factor)
}

///|
pub fn version() -> String {
  "0.1.0"
}
