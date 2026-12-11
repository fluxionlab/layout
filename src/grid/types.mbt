///|
/// CSS Grid layout solver implementing `@tree.ChildSolver` (D-01).
///
/// Dispatches `Display::Grid` nodes to `compute_grid_layout`, returns
/// `LayoutOutput::zero()` for `Display::None`, and provides standard box-model
/// sizing (with simple vertical block fallback for containers) for non-Grid
/// nodes used in standalone tests.
pub struct GridSolver {
  priv _marker : Unit
}

///|
/// Creates a new stateless `GridSolver`.
pub fn GridSolver::new() -> GridSolver {
  { _marker: (), }
}

///|
/// Normalized single-axis placement specification in Origin-Zero coordinates.
///
/// Explicit grid tracks occupy `[0, explicit_count)` with explicit grid lines
/// `0..explicit_count`.
priv enum AxisPlacement {
  /// Definite signed track range `[start, end)` with `start < end`.
  Definite(Int32, Int32)
  /// Auto-placed item with positive track span `>= 1`.
  Auto(Int32)
}

///|
/// Normalized CSS Grid track state for W3C §11 track sizing.
///
/// `growth_limit == None` represents infinite growth limit (`∞`), avoiding
/// IEEE-754 `+Inf - +Inf = NaN` arithmetic contamination (D-04).
priv struct GridTrack {
  min_fn : @style.GridMinTrack
  max_fn : @style.GridMaxTrack
  mut base_size : Double
  mut growth_limit : Double?
  mut planned_increase : Double
  mut frozen : Bool
  mut position : Double
}

///|
fn GridTrack::from_track_size(spec : @style.GridTrackSize) -> GridTrack {
  let (min_fn, max_fn) : (@style.GridMinTrack, @style.GridMaxTrack) = match
    spec {
    @style.GridTrackSize::Auto =>
      (@style.GridMinTrack::auto(), @style.GridMaxTrack::auto())
    @style.GridTrackSize::MinContent =>
      (@style.GridMinTrack::min_content(), @style.GridMaxTrack::min_content())
    @style.GridTrackSize::MaxContent =>
      (@style.GridMinTrack::max_content(), @style.GridMaxTrack::max_content())
    @style.GridTrackSize::Px(v) =>
      (@style.GridMinTrack::px(v), @style.GridMaxTrack::px(v))
    @style.GridTrackSize::Percent(p) =>
      (@style.GridMinTrack::percent(p), @style.GridMaxTrack::percent(p))
    // W3C CSS Grid §7.2.3: bare `<flex>` is equivalent to `minmax(auto, <flex>)`
    @style.GridTrackSize::Fr(f) =>
      (@style.GridMinTrack::auto(), @style.GridMaxTrack::fr(f))
    @style.GridTrackSize::MinMax(min_t, max_t) => (min_t, max_t)
    @style.GridTrackSize::Repeat(_, _) =>
      (@style.GridMinTrack::auto(), @style.GridMaxTrack::auto())
  }
  {
    min_fn,
    max_fn,
    base_size: 0.0,
    growth_limit: None,
    planned_increase: 0.0,
    frozen: false,
    position: 0.0,
  }
}

///|
/// In-flow grid item after `Display::None` filtering, `Position::Absolute`
/// separation, `(order, dom_index)` stable sorting, and W3C §8 placement.
priv struct GridItem {
  node_id : @geom.LayoutNodeId
  style : @style.BoxStyle
  dom_index : Int32
  order : Int32
  mut col_start : Int32
  mut col_end : Int32
  mut row_start : Int32
  mut row_end : Int32
  // Cached horizontal area target resolved after column track sizing
  mut col_target_w : Double?
  mut col_area_w : Double
}

///|
/// Out-of-flow `Position::Absolute` child of a grid container.
priv struct AbsGridItem {
  node_id : @geom.LayoutNodeId
  style : @style.BoxStyle
}

///|
/// Complete topology and placement result produced by W3C §7–§8 placement.
priv struct PlacedGrid {
  col_tracks : Array[GridTrack]
  row_tracks : Array[GridTrack]
  col_neg_implicit : Int32
  row_neg_implicit : Int32
  explicit_cols : Int32
  explicit_rows : Int32
  in_flow_items : Array[GridItem]
  abs_items : Array[AbsGridItem]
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
fn max_int(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}

///|
fn min_int(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn abs_double(v : Double) -> Double {
  if v < 0.0 {
    -v
  } else {
    v
  }
}

///|
fn non_negative(v : Double) -> Double {
  let clean = @geom.sanitize_finite(v)
  if clean > 0.0 {
    clean
  } else {
    0.0
  }
}

///|
fn clamp_min_max(val : Double, min_v : Double?, max_v : Double?) -> Double {
  let after_max = match max_v {
    Some(hi) => if val > hi { hi } else { val }
    None => val
  }
  match min_v {
    Some(lo) => if after_max < lo { lo } else { after_max }
    None => after_max
  }
}

///|
fn resolve_lp_edges(
  edges : @style.LengthPercentageEdges,
  pct_base : Double,
) -> @geom.Edges {
  @geom.Edges::non_negative(
    edges.top.resolve(pct_base),
    edges.right.resolve(pct_base),
    edges.bottom.resolve(pct_base),
    edges.left.resolve(pct_base),
  )
}

///|
fn resolve_dim_border_box(
  dim : @style.Dimension,
  ref_dim : Double?,
  inset : Double,
  box_sizing : @style.BoxSizing,
) -> Double? {
  let raw_opt : Double? = match ref_dim {
    Some(p) => dim.resolve(p)
    None =>
      match dim {
        @style.Dimension::Px(v) => Some(v)
        @style.Dimension::Auto | @style.Dimension::Percent(_) => None
      }
  }
  match raw_opt {
    Some(v) => {
      let clamped = non_negative(v)
      match box_sizing {
        @style.BoxSizing::ContentBox => Some(clamped + inset)
        @style.BoxSizing::BorderBox => Some(max_double(clamped, inset))
      }
    }
    None => None
  }
}

///|
fn apply_aspect_ratio(
  width : Double?,
  height : Double?,
  aspect_ratio : Double?,
  h_inset : Double,
  v_inset : Double,
  box_sizing : @style.BoxSizing,
) -> (Double?, Double?) {
  match (width, height, aspect_ratio) {
    (Some(w), None, Some(r)) if r > 0.0 => {
      let derived_h = match box_sizing {
        @style.BoxSizing::BorderBox => max_double(w / r, v_inset)
        @style.BoxSizing::ContentBox => {
          let content_w = non_negative(w - h_inset)
          content_w / r + v_inset
        }
      }
      (Some(w), Some(derived_h))
    }
    (None, Some(h), Some(r)) if r > 0.0 => {
      let derived_w = match box_sizing {
        @style.BoxSizing::BorderBox => max_double(h * r, h_inset)
        @style.BoxSizing::ContentBox => {
          let content_h = non_negative(h - v_inset)
          content_h * r + h_inset
        }
      }
      (Some(derived_w), Some(h))
    }
    _ => (width, height)
  }
}

///|
/// Resolves a `Dimension` margin value against `pct_base`, returning
/// `(resolved_px, is_auto)`. Negative margins are preserved for `Px`/`Percent`.
fn resolve_margin_side(
  dim : @style.Dimension,
  pct_base : Double?,
) -> (Double, Bool) {
  match dim {
    @style.Dimension::Auto => (0.0, true)
    @style.Dimension::Px(v) => (@geom.sanitize_finite(v), false)
    @style.Dimension::Percent(p) =>
      match pct_base {
        Some(base) => (@geom.sanitize_finite(p * base), false)
        None => (0.0, false)
      }
  }
}
