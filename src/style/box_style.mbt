///|
/// Unified box-model, Flexbox, and CSS Grid style description for layout nodes.
///
/// All fields are private and sanitized at construction/mutation boundaries so
/// `BoxStyle` is guaranteed free of `NaN`, `±Inf`, and `-0.0`, preserving
/// reflexive `Eq` and deterministic `Hash` for `@delta` short-circuiting.
#derive(Eq, Hash, Debug)
pub struct BoxStyle {
  priv display : Display
  priv position : Position
  priv box_sizing : BoxSizing
  priv overflow : OverflowAxes
  priv width : Dimension
  priv height : Dimension
  priv min_width : Dimension
  priv min_height : Dimension
  priv max_width : Dimension
  priv max_height : Dimension
  priv aspect_ratio : Double?
  priv margin : DimensionEdges
  priv padding : LengthPercentageEdges
  priv border : LengthPercentageEdges
  priv inset : DimensionEdges
  priv row_gap : LengthPercentage
  priv column_gap : LengthPercentage
  priv order : Int32
  priv flex_direction : FlexDirection
  priv flex_wrap : FlexWrap
  priv justify_content : JustifyContent
  priv align_items : AlignItems
  priv align_self : AlignSelf
  priv align_content : AlignContent
  priv flex_grow : Double
  priv flex_shrink : Double
  priv flex_basis : Dimension
  priv grid_template_rows : Array[GridTrackSize]
  priv grid_template_columns : Array[GridTrackSize]
  priv grid_auto_rows : Array[GridTrackSize]
  priv grid_auto_columns : Array[GridTrackSize]
  priv grid_auto_flow : GridAutoFlow
  priv grid_placement : GridPlacement
}

///|
fn sanitize_aspect_ratio(v : Double?) -> Double? {
  match v {
    Some(r) => @geom.try_positive_finite(r)
    None => None
  }
}

///|
/// Default `BoxStyle`:
/// - `display`: `Display::Flex`
/// - `position`: `Position::Relative`
/// - `box_sizing`: `BoxSizing::BorderBox`
/// - `overflow`: `OverflowAxes::visible()`
/// - `width`/`height`/`min_*`/`max_*`: `Dimension::Auto`
/// - `aspect_ratio`: `None`
/// - `margin`: `DimensionEdges::zero()`
/// - `padding`/`border`: `LengthPercentageEdges::zero()`
/// - `inset`: `DimensionEdges::auto()`
/// - `row_gap`/`column_gap`: `LengthPercentage::zero()`
/// - `order`: `0`
/// - `flex_direction`: `FlexDirection::Row`
/// - `flex_wrap`: `FlexWrap::NoWrap`
/// - `justify_content`: `JustifyContent::FlexStart`
/// - `align_items`: `AlignItems::Stretch`
/// - `align_self`: `AlignSelf::Auto`
/// - `align_content`: `AlignContent::Stretch`
/// - `flex_grow`: `0.0`, `flex_shrink`: `1.0`, `flex_basis`: `Dimension::Auto`
/// - `grid_template_*`/`grid_auto_*`: `[]`
/// - `grid_auto_flow`: `GridAutoFlow::Row`
/// - `grid_placement`: `GridPlacement::auto()`
pub fn BoxStyle::default() -> BoxStyle {
  {
    display: Display::Flex,
    position: Position::Relative,
    box_sizing: BoxSizing::BorderBox,
    overflow: OverflowAxes::visible(),
    width: Dimension::Auto,
    height: Dimension::Auto,
    min_width: Dimension::Auto,
    min_height: Dimension::Auto,
    max_width: Dimension::Auto,
    max_height: Dimension::Auto,
    aspect_ratio: None,
    margin: DimensionEdges::zero(),
    padding: LengthPercentageEdges::zero(),
    border: LengthPercentageEdges::zero(),
    inset: DimensionEdges::auto(),
    row_gap: LengthPercentage::zero(),
    column_gap: LengthPercentage::zero(),
    order: 0,
    flex_direction: FlexDirection::Row,
    flex_wrap: FlexWrap::NoWrap,
    justify_content: JustifyContent::FlexStart,
    align_items: AlignItems::Stretch,
    align_self: AlignSelf::Auto,
    align_content: AlignContent::Stretch,
    flex_grow: 0.0,
    flex_shrink: 1.0,
    flex_basis: Dimension::Auto,
    grid_template_rows: [],
    grid_template_columns: [],
    grid_auto_rows: [],
    grid_auto_columns: [],
    grid_auto_flow: GridAutoFlow::Row,
    grid_placement: GridPlacement::auto(),
  }
}

///|
pub fn BoxStyle::display(self : BoxStyle) -> Display {
  self.display
}

///|
pub fn BoxStyle::position(self : BoxStyle) -> Position {
  self.position
}

///|
pub fn BoxStyle::box_sizing(self : BoxStyle) -> BoxSizing {
  self.box_sizing
}

///|
pub fn BoxStyle::overflow(self : BoxStyle) -> OverflowAxes {
  self.overflow
}

///|
pub fn BoxStyle::width(self : BoxStyle) -> Dimension {
  self.width
}

///|
pub fn BoxStyle::height(self : BoxStyle) -> Dimension {
  self.height
}

///|
pub fn BoxStyle::min_width(self : BoxStyle) -> Dimension {
  self.min_width
}

///|
pub fn BoxStyle::min_height(self : BoxStyle) -> Dimension {
  self.min_height
}

///|
pub fn BoxStyle::max_width(self : BoxStyle) -> Dimension {
  self.max_width
}

///|
pub fn BoxStyle::max_height(self : BoxStyle) -> Dimension {
  self.max_height
}

///|
pub fn BoxStyle::aspect_ratio(self : BoxStyle) -> Double? {
  self.aspect_ratio
}

///|
pub fn BoxStyle::margin(self : BoxStyle) -> DimensionEdges {
  self.margin
}

///|
pub fn BoxStyle::padding(self : BoxStyle) -> LengthPercentageEdges {
  self.padding
}

///|
pub fn BoxStyle::border(self : BoxStyle) -> LengthPercentageEdges {
  self.border
}

///|
pub fn BoxStyle::inset(self : BoxStyle) -> DimensionEdges {
  self.inset
}

///|
pub fn BoxStyle::row_gap(self : BoxStyle) -> LengthPercentage {
  self.row_gap
}

///|
pub fn BoxStyle::column_gap(self : BoxStyle) -> LengthPercentage {
  self.column_gap
}

///|
pub fn BoxStyle::order(self : BoxStyle) -> Int32 {
  self.order
}

///|
pub fn BoxStyle::flex_direction(self : BoxStyle) -> FlexDirection {
  self.flex_direction
}

///|
pub fn BoxStyle::flex_wrap(self : BoxStyle) -> FlexWrap {
  self.flex_wrap
}

///|
pub fn BoxStyle::justify_content(self : BoxStyle) -> JustifyContent {
  self.justify_content
}

///|
pub fn BoxStyle::align_items(self : BoxStyle) -> AlignItems {
  self.align_items
}

///|
pub fn BoxStyle::align_self(self : BoxStyle) -> AlignSelf {
  self.align_self
}

///|
pub fn BoxStyle::align_content(self : BoxStyle) -> AlignContent {
  self.align_content
}

///|
pub fn BoxStyle::flex_grow(self : BoxStyle) -> Double {
  self.flex_grow
}

///|
pub fn BoxStyle::flex_shrink(self : BoxStyle) -> Double {
  self.flex_shrink
}

///|
pub fn BoxStyle::flex_basis(self : BoxStyle) -> Dimension {
  self.flex_basis
}

///|
pub fn BoxStyle::grid_template_rows(self : BoxStyle) -> Array[GridTrackSize] {
  clone_tracks(self.grid_template_rows)
}

///|
pub fn BoxStyle::grid_template_columns(
  self : BoxStyle,
) -> Array[GridTrackSize] {
  clone_tracks(self.grid_template_columns)
}

///|
pub fn BoxStyle::grid_auto_rows(self : BoxStyle) -> Array[GridTrackSize] {
  clone_tracks(self.grid_auto_rows)
}

///|
pub fn BoxStyle::grid_auto_columns(self : BoxStyle) -> Array[GridTrackSize] {
  clone_tracks(self.grid_auto_columns)
}

///|
pub fn BoxStyle::grid_auto_flow(self : BoxStyle) -> GridAutoFlow {
  self.grid_auto_flow
}

///|
pub fn BoxStyle::grid_placement(self : BoxStyle) -> GridPlacement {
  self.grid_placement
}

///|
pub fn BoxStyle::with_display(self : BoxStyle, display : Display) -> BoxStyle {
  { ..self, display, }
}

///|
pub fn BoxStyle::with_position(
  self : BoxStyle,
  position : Position,
) -> BoxStyle {
  { ..self, position, }
}

///|
pub fn BoxStyle::with_box_sizing(
  self : BoxStyle,
  box_sizing : BoxSizing,
) -> BoxStyle {
  { ..self, box_sizing, }
}

///|
pub fn BoxStyle::with_overflow(
  self : BoxStyle,
  overflow : OverflowAxes,
) -> BoxStyle {
  { ..self, overflow, }
}

///|
pub fn BoxStyle::with_overflow_x(self : BoxStyle, x : Overflow) -> BoxStyle {
  { ..self, overflow: { ..self.overflow, x, } }
}

///|
pub fn BoxStyle::with_overflow_y(self : BoxStyle, y : Overflow) -> BoxStyle {
  { ..self, overflow: { ..self.overflow, y, } }
}

///|
pub fn BoxStyle::with_width(self : BoxStyle, width : Dimension) -> BoxStyle {
  { ..self, width, }
}

///|
pub fn BoxStyle::with_height(self : BoxStyle, height : Dimension) -> BoxStyle {
  { ..self, height, }
}

///|
pub fn BoxStyle::with_size(
  self : BoxStyle,
  width : Dimension,
  height : Dimension,
) -> BoxStyle {
  { ..self, width, height }
}

///|
pub fn BoxStyle::with_min_width(
  self : BoxStyle,
  min_width : Dimension,
) -> BoxStyle {
  { ..self, min_width, }
}

///|
pub fn BoxStyle::with_min_height(
  self : BoxStyle,
  min_height : Dimension,
) -> BoxStyle {
  { ..self, min_height, }
}

///|
pub fn BoxStyle::with_max_width(
  self : BoxStyle,
  max_width : Dimension,
) -> BoxStyle {
  { ..self, max_width, }
}

///|
pub fn BoxStyle::with_max_height(
  self : BoxStyle,
  max_height : Dimension,
) -> BoxStyle {
  { ..self, max_height, }
}

///|
/// Sets `aspect_ratio`, accepting only strictly positive finite values (`> 0.0`).
/// Non-positive, `NaN`, or `±Inf` values are normalized to `None`.
pub fn BoxStyle::with_aspect_ratio(
  self : BoxStyle,
  aspect_ratio : Double?,
) -> BoxStyle {
  { ..self, aspect_ratio: sanitize_aspect_ratio(aspect_ratio) }
}

///|
pub fn BoxStyle::with_margin(
  self : BoxStyle,
  margin : DimensionEdges,
) -> BoxStyle {
  { ..self, margin, }
}

///|
pub fn BoxStyle::with_padding(
  self : BoxStyle,
  padding : LengthPercentageEdges,
) -> BoxStyle {
  { ..self, padding, }
}

///|
pub fn BoxStyle::with_border(
  self : BoxStyle,
  border : LengthPercentageEdges,
) -> BoxStyle {
  { ..self, border, }
}

///|
pub fn BoxStyle::with_inset(
  self : BoxStyle,
  inset : DimensionEdges,
) -> BoxStyle {
  { ..self, inset, }
}

///|
pub fn BoxStyle::with_row_gap(
  self : BoxStyle,
  row_gap : LengthPercentage,
) -> BoxStyle {
  { ..self, row_gap, }
}

///|
pub fn BoxStyle::with_column_gap(
  self : BoxStyle,
  column_gap : LengthPercentage,
) -> BoxStyle {
  { ..self, column_gap, }
}

///|
pub fn BoxStyle::with_gap(
  self : BoxStyle,
  row_gap : LengthPercentage,
  column_gap : LengthPercentage,
) -> BoxStyle {
  { ..self, row_gap, column_gap }
}

///|
pub fn BoxStyle::with_order(self : BoxStyle, order : Int32) -> BoxStyle {
  { ..self, order, }
}

///|
pub fn BoxStyle::with_flex_direction(
  self : BoxStyle,
  flex_direction : FlexDirection,
) -> BoxStyle {
  { ..self, flex_direction, }
}

///|
pub fn BoxStyle::with_flex_wrap(
  self : BoxStyle,
  flex_wrap : FlexWrap,
) -> BoxStyle {
  { ..self, flex_wrap, }
}

///|
pub fn BoxStyle::with_justify_content(
  self : BoxStyle,
  justify_content : JustifyContent,
) -> BoxStyle {
  { ..self, justify_content, }
}

///|
pub fn BoxStyle::with_align_items(
  self : BoxStyle,
  align_items : AlignItems,
) -> BoxStyle {
  { ..self, align_items, }
}

///|
pub fn BoxStyle::with_align_self(
  self : BoxStyle,
  align_self : AlignSelf,
) -> BoxStyle {
  { ..self, align_self, }
}

///|
pub fn BoxStyle::with_align_content(
  self : BoxStyle,
  align_content : AlignContent,
) -> BoxStyle {
  { ..self, align_content, }
}

///|
/// Sets `flex_grow`, clamping `NaN`, `±Inf`, and negative values to `0.0`.
pub fn BoxStyle::with_flex_grow(self : BoxStyle, flex_grow : Double) -> BoxStyle {
  { ..self, flex_grow: @geom.sanitize_non_negative(flex_grow) }
}

///|
/// Sets `flex_shrink`, clamping `NaN`, `±Inf`, and negative values to `0.0`.
pub fn BoxStyle::with_flex_shrink(
  self : BoxStyle,
  flex_shrink : Double,
) -> BoxStyle {
  { ..self, flex_shrink: @geom.sanitize_non_negative(flex_shrink) }
}

///|
pub fn BoxStyle::with_flex_basis(
  self : BoxStyle,
  flex_basis : Dimension,
) -> BoxStyle {
  { ..self, flex_basis, }
}

///|
pub fn BoxStyle::with_grid_template_rows(
  self : BoxStyle,
  grid_template_rows : Array[GridTrackSize],
) -> BoxStyle {
  { ..self, grid_template_rows: clone_tracks(grid_template_rows) }
}

///|
pub fn BoxStyle::with_grid_template_columns(
  self : BoxStyle,
  grid_template_columns : Array[GridTrackSize],
) -> BoxStyle {
  { ..self, grid_template_columns: clone_tracks(grid_template_columns) }
}

///|
pub fn BoxStyle::with_grid_auto_rows(
  self : BoxStyle,
  grid_auto_rows : Array[GridTrackSize],
) -> BoxStyle {
  { ..self, grid_auto_rows: clone_tracks(grid_auto_rows) }
}

///|
pub fn BoxStyle::with_grid_auto_columns(
  self : BoxStyle,
  grid_auto_columns : Array[GridTrackSize],
) -> BoxStyle {
  { ..self, grid_auto_columns: clone_tracks(grid_auto_columns) }
}

///|
pub fn BoxStyle::with_grid_auto_flow(
  self : BoxStyle,
  grid_auto_flow : GridAutoFlow,
) -> BoxStyle {
  { ..self, grid_auto_flow, }
}

///|
pub fn BoxStyle::with_grid_placement(
  self : BoxStyle,
  grid_placement : GridPlacement,
) -> BoxStyle {
  { ..self, grid_placement, }
}

///|
fn is_non_negative_px(dim : Dimension) -> Bool {
  match dim {
    Px(v) => v >= 0.0
    Auto | Percent(_) => false
  }
}

///|
/// Pure predicate determining whether a node's own style qualifies as a
/// `RelayoutBoundary` candidate (ignoring parent inheritance).
///
/// Returns `true` iff:
/// 1. `display != Display::None`,
/// 2. both `width` and `height` are non-negative `Dimension::Px(_)`,
/// 3. both `overflow.x` and `overflow.y` are non-`Visible` (`Hidden`/`Scroll`/`Clip`), and
/// 4. `align_self != AlignSelf::Baseline`.
pub fn BoxStyle::is_relayout_boundary_candidate(self : BoxStyle) -> Bool {
  self.display != Display::None &&
  is_non_negative_px(self.width) &&
  is_non_negative_px(self.height) &&
  self.overflow.x != Overflow::Visible &&
  self.overflow.y != Overflow::Visible &&
  self.align_self != AlignSelf::Baseline
}

///|
/// Pure predicate determining whether a node qualifies as a `RelayoutBoundary`
/// candidate inside a parent container with `parent_align_items`.
///
/// In addition to `is_relayout_boundary_candidate()`, excludes nodes that
/// inherit `AlignItems::Baseline` from their parent (`align_self == Auto &&
/// parent_align_items == Baseline`) so baseline propagation is never truncated.
pub fn BoxStyle::is_relayout_boundary_candidate_in_parent(
  self : BoxStyle,
  parent_align_items : AlignItems,
) -> Bool {
  self.is_relayout_boundary_candidate() &&
  !(self.align_self == AlignSelf::Auto &&
  parent_align_items == AlignItems::Baseline)
}
