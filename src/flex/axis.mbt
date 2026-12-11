///|
/// Pure geometric, axis-projection, box-sizing, min/max clamping, and
/// `aspect_ratio` helpers for the W3C CSS Flexbox Level 1 solver.

///|
fn abs_double(v : Double) -> Double {
  if v < 0.0 {
    -v
  } else {
    v
  }
}

///|
fn max_double(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
fn min_double(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn min_opt(a : Double?, b : Double?) -> Double? {
  match (a, b) {
    (Some(x), Some(y)) => Some(min_double(x, y))
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
fn max_opt(a : Double?, b : Double?) -> Double? {
  match (a, b) {
    (Some(x), Some(y)) => Some(max_double(x, y))
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
/// Effective maximum respecting CSS `min` precedence over `max`.
fn effective_max_opt(min_v : Double?, max_v : Double?) -> Double? {
  match (min_v, max_v) {
    (Some(lo), Some(hi)) => Some(max_double(lo, hi))
    (None, Some(hi)) => Some(hi)
    (_, None) => None
  }
}

///|
/// Clamps `val` to `[min_v, max_v]` with CSS `min` precedence over `max`.
fn clamp_opt(val : Double, min_v : Double?, max_v : Double?) -> Double {
  let after_max = match max_v {
    Some(hi) => min_double(val, hi)
    None => val
  }
  match min_v {
    Some(lo) => max_double(after_max, lo)
    None => after_max
  }
}

///|
/// Clamps a border-box dimension with CSS `min` > `max` precedence and
/// guarantees the result is finite and `>= inset` (`padding + border >= 0`).
fn clamp_border_box(
  val : Double,
  min_v : Double?,
  max_v : Double?,
  inset : Double,
) -> Double {
  let floor = max_double(0.0, inset)
  let clamped = clamp_opt(@geom.sanitize_finite(val), min_v, max_v)
  max_double(floor, clamped)
}

///|
/// Resolves `LengthPercentageEdges` (`padding` / `border`) against the
/// containing block width (`pct_base_w`), clamping each edge non-negative.
fn resolve_lp_edges(
  edges : @style.LengthPercentageEdges,
  pct_base_w : Double,
) -> @geom.Edges {
  @geom.Edges::non_negative(
    edges.top.resolve(pct_base_w),
    edges.right.resolve(pct_base_w),
    edges.bottom.resolve(pct_base_w),
    edges.left.resolve(pct_base_w),
  )
}

///|
/// Resolves a CSS `Dimension` (`width`, `height`, `min_*`, `max_*`,
/// `flex_basis`) into a border-box outer length, honoring `BoxSizing`
/// (`ContentBox` adds `inset`, `BorderBox` floors at `inset`).
fn resolve_dim_border_box(
  dim : @style.Dimension,
  parent_dim : Double?,
  inset : Double,
  box_sizing : @style.BoxSizing,
) -> Double? {
  let raw_opt : Double? = match parent_dim {
    Some(p) => dim.resolve(p)
    None =>
      match dim {
        @style.Dimension::Px(v) => Some(v)
        @style.Dimension::Auto | @style.Dimension::Percent(_) => None
      }
  }
  match raw_opt {
    Some(v) => {
      let clamped = if v <= 0.0 { 0.0 } else { v }
      match box_sizing {
        @style.BoxSizing::ContentBox => Some(clamped + inset)
        @style.BoxSizing::BorderBox => Some(max_double(clamped, inset))
      }
    }
    None => None
  }
}

///|
/// Derives border-box width from border-box height using `aspect_ratio`
/// (`width / height`), respecting `BoxSizing` per CSS Sizing L4 §5.1.
fn width_from_height(
  outer_h : Double,
  ratio : Double,
  box_sizing : @style.BoxSizing,
  h_inset : Double,
  v_inset : Double,
) -> Double {
  match box_sizing {
    @style.BoxSizing::BorderBox => max_double(h_inset, outer_h * ratio)
    @style.BoxSizing::ContentBox =>
      max_double(0.0, outer_h - v_inset) * ratio + h_inset
  }
}

///|
/// Derives border-box height from border-box width using `aspect_ratio`
/// (`width / height`), respecting `BoxSizing` per CSS Sizing L4 §5.1.
fn height_from_width(
  outer_w : Double,
  ratio : Double,
  box_sizing : @style.BoxSizing,
  h_inset : Double,
  v_inset : Double,
) -> Double {
  match box_sizing {
    @style.BoxSizing::BorderBox => max_double(v_inset, outer_w / ratio)
    @style.BoxSizing::ContentBox =>
      max_double(0.0, outer_w - h_inset) / ratio + v_inset
  }
}

///|
/// Derives main-axis border-box length from cross-axis border-box length via
/// `aspect_ratio`.
fn main_from_cross(
  outer_cross : Double,
  ratio : Double,
  is_row : Bool,
  box_sizing : @style.BoxSizing,
  h_inset : Double,
  v_inset : Double,
) -> Double {
  if is_row {
    width_from_height(outer_cross, ratio, box_sizing, h_inset, v_inset)
  } else {
    height_from_width(outer_cross, ratio, box_sizing, h_inset, v_inset)
  }
}

///|
/// Derives cross-axis border-box length from main-axis border-box length via
/// `aspect_ratio`.
fn cross_from_main(
  outer_main : Double,
  ratio : Double,
  is_row : Bool,
  box_sizing : @style.BoxSizing,
  h_inset : Double,
  v_inset : Double,
) -> Double {
  if is_row {
    height_from_width(outer_main, ratio, box_sizing, h_inset, v_inset)
  } else {
    width_from_height(outer_main, ratio, box_sizing, h_inset, v_inset)
  }
}

///|
/// Combines explicit `(min, max)` with transferred `(t_min, t_max)` from the
/// opposite axis under CSS Sizing L4 §5.2.1 (explicit `max` caps transferred
/// `min`, while explicit `min` still beats explicit `max`).
fn combine_transferred_min_max(
  explicit_min : Double?,
  explicit_max : Double?,
  transferred_min : Double?,
  transferred_max : Double?,
) -> (Double?, Double?) {
  let eff_max = min_opt(explicit_max, transferred_max)
  let capped_t_min = min_opt(transferred_min, explicit_max)
  let eff_min = max_opt(explicit_min, capped_t_min)
  (eff_min, eff_max)
}

///|
/// Computes inner available space along one axis, matching
/// `src/tree/solver.mbt::inner_available_space` and D-04 (`max_outer` caps
/// both `MaxContent` and `Definite` when `known_outer` is `None`).
fn inner_available_space(
  known_outer : Double?,
  max_outer : Double?,
  avail : @style.AvailableSpace,
  inset : Double,
) -> @style.AvailableSpace {
  match known_outer {
    Some(kw) => @style.AvailableSpace::definite(max_double(0.0, kw - inset))
    None =>
      match avail {
        @style.AvailableSpace::MinContent =>
          @style.AvailableSpace::min_content()
        @style.AvailableSpace::MaxContent =>
          match max_outer {
            Some(mw) =>
              @style.AvailableSpace::definite(max_double(0.0, mw - inset))
            None => @style.AvailableSpace::max_content()
          }
        @style.AvailableSpace::Definite(aw) => {
          let capped = match max_outer {
            Some(mw) => min_double(mw, aw)
            None => aw
          }
          @style.AvailableSpace::definite(max_double(0.0, capped - inset))
        }
      }
  }
}

///|
/// Caps an `AvailableSpace` by an optional maximum border-box limit.
fn cap_available_space(
  avail : @style.AvailableSpace,
  max_limit : Double?,
) -> @style.AvailableSpace {
  match max_limit {
    None => avail
    Some(hi) =>
      match avail {
        @style.AvailableSpace::MinContent =>
          @style.AvailableSpace::min_content()
        @style.AvailableSpace::MaxContent =>
          @style.AvailableSpace::definite(max_double(0.0, hi))
        @style.AvailableSpace::Definite(v) =>
          @style.AvailableSpace::definite(max_double(0.0, min_double(v, hi)))
      }
  }
}

///|
/// Subtracts a child's non-auto margin sum from a definite available space.
fn subtract_margin_from_avail(
  avail : @style.AvailableSpace,
  margin_sum : Double,
) -> @style.AvailableSpace {
  match avail {
    @style.AvailableSpace::Definite(v) =>
      @style.AvailableSpace::definite(max_double(0.0, v - margin_sum))
    other => other
  }
}

///|
/// Unified logical-to-physical axis projection for all 4 `FlexDirection` ×
/// 3 `FlexWrap` combinations (D-02).
priv struct FlexAxis {
  is_row : Bool
  is_main_reverse : Bool
  is_cross_reverse : Bool
}

///|
fn FlexAxis::new(
  dir : @style.FlexDirection,
  wrap : @style.FlexWrap,
) -> FlexAxis {
  {
    is_row: dir.is_row(),
    is_main_reverse: dir.is_reverse(),
    is_cross_reverse: wrap == @style.FlexWrap::WrapReverse,
  }
}

///|
fn FlexAxis::main_val(self : FlexAxis, w : Double, h : Double) -> Double {
  if self.is_row {
    w
  } else {
    h
  }
}

///|
fn FlexAxis::cross_val(self : FlexAxis, w : Double, h : Double) -> Double {
  if self.is_row {
    h
  } else {
    w
  }
}

///|
fn FlexAxis::main_opt(self : FlexAxis, w : Double?, h : Double?) -> Double? {
  if self.is_row {
    w
  } else {
    h
  }
}

///|
fn FlexAxis::cross_opt(self : FlexAxis, w : Double?, h : Double?) -> Double? {
  if self.is_row {
    h
  } else {
    w
  }
}

///|
fn FlexAxis::main_avail(
  self : FlexAxis,
  w : @style.AvailableSpace,
  h : @style.AvailableSpace,
) -> @style.AvailableSpace {
  if self.is_row {
    w
  } else {
    h
  }
}

///|
fn FlexAxis::cross_avail(
  self : FlexAxis,
  w : @style.AvailableSpace,
  h : @style.AvailableSpace,
) -> @style.AvailableSpace {
  if self.is_row {
    h
  } else {
    w
  }
}

///|
fn FlexAxis::to_wh(
  self : FlexAxis,
  main : Double,
  cross : Double,
) -> (Double, Double) {
  if self.is_row {
    (main, cross)
  } else {
    (cross, main)
  }
}

///|
fn FlexAxis::to_wh_opt(
  self : FlexAxis,
  main : Double?,
  cross : Double?,
) -> (Double?, Double?) {
  if self.is_row {
    (main, cross)
  } else {
    (cross, main)
  }
}

///|
fn FlexAxis::to_wh_avail(
  self : FlexAxis,
  main : @style.AvailableSpace,
  cross : @style.AvailableSpace,
) -> (@style.AvailableSpace, @style.AvailableSpace) {
  if self.is_row {
    (main, cross)
  } else {
    (cross, main)
  }
}

///|
/// Maps a logical main-axis border-box offset (from logical main-start) into
/// a physical border-box coordinate relative to the container's origin.
fn FlexAxis::phys_main_pos(
  self : FlexAxis,
  content_start : Double,
  container_inner_main : Double,
  logical_offset : Double,
  item_main : Double,
) -> Double {
  if !self.is_main_reverse {
    content_start + logical_offset
  } else {
    content_start + container_inner_main - logical_offset - item_main
  }
}

///|
/// Maps a logical cross-axis line offset (from logical cross-start) into the
/// physical top (for Row) or left (for Column) edge of the line.
fn FlexAxis::phys_cross_line_start(
  self : FlexAxis,
  content_start : Double,
  container_inner_cross : Double,
  logical_line_offset : Double,
  line_cross : Double,
) -> Double {
  if !self.is_cross_reverse {
    content_start + logical_line_offset
  } else {
    content_start + container_inner_cross - logical_line_offset - line_cross
  }
}

///|
/// Maps a logical in-line cross offset (from the line's logical cross-start)
/// into a physical top (for Row) or left (for Column) coordinate.
fn FlexAxis::phys_cross_item_pos(
  self : FlexAxis,
  line_phys_start : Double,
  line_cross : Double,
  logical_in_line_offset : Double,
  item_cross : Double,
) -> Double {
  if !self.is_cross_reverse {
    line_phys_start + logical_in_line_offset
  } else {
    line_phys_start + line_cross - logical_in_line_offset - item_cross
  }
}

///|
/// Resolved physical margins preserving negative finite values alongside
/// per-side `Auto` flags.
priv struct ResolvedMargins {
  top : Double
  right : Double
  bottom : Double
  left : Double
  top_auto : Bool
  right_auto : Bool
  bottom_auto : Bool
  left_auto : Bool
}

///|
fn resolve_margin_side(
  dim : @style.Dimension,
  pct_base_w : Double,
) -> (Double, Bool) {
  match dim {
    @style.Dimension::Auto => (0.0, true)
    @style.Dimension::Px(v) => (@geom.sanitize_finite(v), false)
    @style.Dimension::Percent(p) =>
      (@geom.sanitize_finite(p * pct_base_w), false)
  }
}

///|
fn resolve_margin_edges(
  edges : @style.DimensionEdges,
  pct_base_w : Double,
) -> ResolvedMargins {
  let (top, top_auto) = resolve_margin_side(edges.top, pct_base_w)
  let (right, right_auto) = resolve_margin_side(edges.right, pct_base_w)
  let (bottom, bottom_auto) = resolve_margin_side(edges.bottom, pct_base_w)
  let (left, left_auto) = resolve_margin_side(edges.left, pct_base_w)
  { top, right, bottom, left, top_auto, right_auto, bottom_auto, left_auto, }
}

///|
fn ResolvedMargins::main_start(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Double {
  if axis.is_row {
    if axis.is_main_reverse {
      self.right
    } else {
      self.left
    }
  } else if axis.is_main_reverse {
    self.bottom
  } else {
    self.top
  }
}

///|
fn ResolvedMargins::main_end(self : ResolvedMargins, axis : FlexAxis) -> Double {
  if axis.is_row {
    if axis.is_main_reverse {
      self.left
    } else {
      self.right
    }
  } else if axis.is_main_reverse {
    self.top
  } else {
    self.bottom
  }
}

///|
fn ResolvedMargins::main_start_auto(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Bool {
  if axis.is_row {
    if axis.is_main_reverse {
      self.right_auto
    } else {
      self.left_auto
    }
  } else if axis.is_main_reverse {
    self.bottom_auto
  } else {
    self.top_auto
  }
}

///|
fn ResolvedMargins::main_end_auto(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Bool {
  if axis.is_row {
    if axis.is_main_reverse {
      self.left_auto
    } else {
      self.right_auto
    }
  } else if axis.is_main_reverse {
    self.top_auto
  } else {
    self.bottom_auto
  }
}

///|
fn ResolvedMargins::cross_start(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Double {
  if axis.is_row {
    if axis.is_cross_reverse {
      self.bottom
    } else {
      self.top
    }
  } else if axis.is_cross_reverse {
    self.right
  } else {
    self.left
  }
}

///|
fn ResolvedMargins::cross_end(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Double {
  if axis.is_row {
    if axis.is_cross_reverse {
      self.top
    } else {
      self.bottom
    }
  } else if axis.is_cross_reverse {
    self.left
  } else {
    self.right
  }
}

///|
fn ResolvedMargins::cross_start_auto(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Bool {
  if axis.is_row {
    if axis.is_cross_reverse {
      self.bottom_auto
    } else {
      self.top_auto
    }
  } else if axis.is_cross_reverse {
    self.right_auto
  } else {
    self.left_auto
  }
}

///|
fn ResolvedMargins::cross_end_auto(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Bool {
  if axis.is_row {
    if axis.is_cross_reverse {
      self.top_auto
    } else {
      self.bottom_auto
    }
  } else if axis.is_cross_reverse {
    self.left_auto
  } else {
    self.right_auto
  }
}

///|
fn ResolvedMargins::main_sum(self : ResolvedMargins, axis : FlexAxis) -> Double {
  if axis.is_row {
    self.left + self.right
  } else {
    self.top + self.bottom
  }
}

///|
fn ResolvedMargins::cross_sum(
  self : ResolvedMargins,
  axis : FlexAxis,
) -> Double {
  if axis.is_row {
    self.top + self.bottom
  } else {
    self.left + self.right
  }
}

///|
/// Matches `src/tree/solver.mbt:576` text-leaf dispatch condition (D-08, N-01).
fn is_text_leaf(ctx : @tree.LayoutContext, id : @geom.LayoutNodeId) -> Bool {
  ctx.child_count(id) == 0 &&
  ctx.is_text_node(id) &&
  ctx.text_style(id) is Some(_)
}
