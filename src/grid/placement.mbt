///|
/// Expandable signed 2D boolean occupancy matrix for W3C §8.5 placement (D-03).
///
/// Supports arbitrary negative and positive coordinates on both primary (`p`)
/// and secondary (`s`) axes with O(1) lookup and amortized O(1) growth.
priv struct OccupancyGrid {
  mut p_min : Int32
  mut s_min : Int32
  mut p_len : Int32
  mut s_len : Int32
  mut cells : Array[Bool]
}

///|
fn OccupancyGrid::new(
  p_min : Int32,
  p_max : Int32,
  s_min : Int32,
  s_max : Int32,
) -> OccupancyGrid {
  let p_len = max_int(0, p_max - p_min)
  let s_len = max_int(0, s_max - s_min)
  { p_min, s_min, p_len, s_len, cells: Array::make(p_len * s_len, false), }
}

///|
fn OccupancyGrid::is_occupied(
  self : OccupancyGrid,
  p : Int32,
  s : Int32,
) -> Bool {
  if p < self.p_min ||
    p >= self.p_min + self.p_len ||
    s < self.s_min ||
    s >= self.s_min + self.s_len {
    return false
  }
  self.cells[(p - self.p_min) * self.s_len + (s - self.s_min)]
}

///|
fn OccupancyGrid::is_range_free(
  self : OccupancyGrid,
  p_start : Int32,
  p_end : Int32,
  s_start : Int32,
  s_end : Int32,
) -> Bool {
  for p = p_start; p < p_end; p = p + 1 {
    for s = s_start; s < s_end; s = s + 1 {
      if self.is_occupied(p, s) {
        return false
      }
    }
  }
  true
}

///|
fn OccupancyGrid::ensure_bounds(
  self : OccupancyGrid,
  p_start : Int32,
  p_end : Int32,
  s_start : Int32,
  s_end : Int32,
) -> Unit {
  if self.p_len > 0 &&
    self.s_len > 0 &&
    p_start >= self.p_min &&
    p_end <= self.p_min + self.p_len &&
    s_start >= self.s_min &&
    s_end <= self.s_min + self.s_len {
    return
  }
  let old_p_min = self.p_min
  let old_s_min = self.s_min
  let old_p_len = self.p_len
  let old_s_len = self.s_len
  let old_p_max = old_p_min + old_p_len
  let old_s_max = old_s_min + old_s_len

  let new_p_min = if old_p_len == 0 {
    p_start
  } else {
    min_int(old_p_min, p_start)
  }
  let req_p_max = if old_p_len == 0 { p_end } else { max_int(old_p_max, p_end) }
  let new_s_min = if old_s_len == 0 {
    s_start
  } else {
    min_int(old_s_min, s_start)
  }
  let req_s_max = if old_s_len == 0 { s_end } else { max_int(old_s_max, s_end) }

  // Amortize growth on the expanding positive tail without altering logical bounds.
  let min_p_len = max_int(1, req_p_max - new_p_min)
  let new_p_len = if req_p_max > old_p_max && old_p_len > 0 {
    max_int(min_p_len, max_int(old_p_len * 2, 8))
  } else {
    min_p_len
  }
  let min_s_len = max_int(1, req_s_max - new_s_min)
  let new_s_len = if req_s_max > old_s_max && old_s_len > 0 {
    max_int(min_s_len, max_int(old_s_len * 2, 8))
  } else {
    min_s_len
  }

  let new_cells = Array::make(new_p_len * new_s_len, false)
  if old_p_len > 0 && old_s_len > 0 {
    for dp = 0; dp < old_p_len; dp = dp + 1 {
      let src_row = dp * old_s_len
      let dst_row = (old_p_min + dp - new_p_min) * new_s_len +
        (old_s_min - new_s_min)
      for ds = 0; ds < old_s_len; ds = ds + 1 {
        new_cells[dst_row + ds] = self.cells[src_row + ds]
      }
    }
  }
  self.p_min = new_p_min
  self.s_min = new_s_min
  self.p_len = new_p_len
  self.s_len = new_s_len
  self.cells = new_cells
}

///|
fn OccupancyGrid::mark_range(
  self : OccupancyGrid,
  p_start : Int32,
  p_end : Int32,
  s_start : Int32,
  s_end : Int32,
) -> Unit {
  if p_start >= p_end || s_start >= s_end {
    return
  }
  self.ensure_bounds(p_start, p_end, s_start, s_end)
  for p = p_start; p < p_end; p = p + 1 {
    let row_off = (p - self.p_min) * self.s_len
    for s = s_start; s < s_end; s = s + 1 {
      self.cells[row_off + (s - self.s_min)] = true
    }
  }
}

///|
/// Maps a 1-based non-zero CSS grid line index into Origin-Zero coordinates
/// where explicit tracks occupy `[0, explicit_count)` (lines `0..explicit_count`).
///
/// - Positive `k > 0` -> `k - 1`
/// - Negative `k < 0` -> `explicit_count + 1 + k`
fn resolve_origin_zero_line(k : Int32, explicit_count : Int32) -> Int32 {
  let ki = k.to_int()
  if ki > 0 {
    ki - 1
  } else {
    explicit_count + 1 + ki
  }
}

///|
fn clamp_span_int(n : Int32) -> Int32 {
  let ni = n.to_int()
  if ni < 1 {
    1
  } else {
    ni
  }
}

///|
/// Resolves a `(start, end)` `GridLine` pair on one axis per W3C CSS Grid §8.3
/// into an Origin-Zero `AxisPlacement` (D-02).
fn resolve_axis_placement(
  raw_start : @style.GridLine,
  raw_end : @style.GridLine,
  explicit_count : Int32,
) -> AxisPlacement {
  let start = match raw_start {
    @style.GridLine::Index(0) => @style.GridLine::auto()
    other => other
  }
  let end = match raw_end {
    @style.GridLine::Index(0) => @style.GridLine::auto()
    other => other
  }
  match (start, end) {
    (@style.GridLine::Index(s), @style.GridLine::Index(e)) => {
      let ls = resolve_origin_zero_line(s, explicit_count)
      let le = resolve_origin_zero_line(e, explicit_count)
      if ls > le {
        AxisPlacement::Definite(le, ls)
      } else if ls == le {
        AxisPlacement::Definite(ls, ls + 1)
      } else {
        AxisPlacement::Definite(ls, le)
      }
    }
    (@style.GridLine::Index(s), @style.GridLine::Span(n)) => {
      let ls = resolve_origin_zero_line(s, explicit_count)
      AxisPlacement::Definite(ls, ls + clamp_span_int(n))
    }
    (@style.GridLine::Span(n), @style.GridLine::Index(e)) => {
      let le = resolve_origin_zero_line(e, explicit_count)
      AxisPlacement::Definite(le - clamp_span_int(n), le)
    }
    (@style.GridLine::Index(s), @style.GridLine::Auto) => {
      let ls = resolve_origin_zero_line(s, explicit_count)
      AxisPlacement::Definite(ls, ls + 1)
    }
    (@style.GridLine::Auto, @style.GridLine::Index(e)) => {
      let le = resolve_origin_zero_line(e, explicit_count)
      AxisPlacement::Definite(le - 1, le)
    }
    (@style.GridLine::Span(n), @style.GridLine::Auto) =>
      AxisPlacement::Auto(clamp_span_int(n))
    (@style.GridLine::Auto, @style.GridLine::Span(n)) =>
      AxisPlacement::Auto(clamp_span_int(n))
    // W3C §8.3: if both start and end specify a span, ignore the end span.
    (@style.GridLine::Span(n), @style.GridLine::Span(_)) =>
      AxisPlacement::Auto(clamp_span_int(n))
    (@style.GridLine::Auto, @style.GridLine::Auto) => AxisPlacement::Auto(1)
  }
}

///|
/// Builds normalized `0..total_tracks-1` `GridTrack` definitions from expanded
/// explicit and cyclic auto track templates (D-02).
fn build_normalized_tracks(
  explicit_tracks : Array[@style.GridTrackSize],
  auto_tracks : Array[@style.GridTrackSize],
  neg_count : Int32,
  total_tracks : Int32,
) -> Array[GridTrack] {
  let explicit_len = explicit_tracks.length()
  let effective_auto : Array[@style.GridTrackSize] = if auto_tracks.is_empty() {
    [@style.GridTrackSize::auto()]
  } else {
    auto_tracks
  }
  let m = effective_auto.length()
  let out : Array[GridTrack] = Array(capacity=total_tracks)
  for t = 0; t < total_tracks; t = t + 1 {
    let s = t - neg_count
    let spec = if s >= 0 && s < explicit_len {
      explicit_tracks[s]
    } else if s >= explicit_len {
      effective_auto[(s - explicit_len) % m]
    } else {
      effective_auto[(s % m + m) % m]
    }
    out.push(GridTrack::from_track_size(spec))
  }
  out
}

///|
/// Internal item slot tracked during W3C §8.5 placement before normalization.
priv struct PendingItem {
  item : GridItem
  p_spec : AxisPlacement
  s_spec : AxisPlacement
  mut placed : Bool
  mut p_start : Int32
  mut p_end : Int32
  mut s_start : Int32
  mut s_end : Int32
}

///|
/// Runs W3C CSS Grid §7–§8 topology construction and 4-step auto-placement over
/// raw `(node_id, style)` direct children (D-02, D-03).
fn place_raw_items(
  container_style : @style.BoxStyle,
  raw_children : Array[(@geom.LayoutNodeId, @style.BoxStyle)],
) -> PlacedGrid {
  let explicit_col_specs = @style.GridTrackSize::expand_tracks(
    container_style.grid_template_columns(),
  )
  let explicit_row_specs = @style.GridTrackSize::expand_tracks(
    container_style.grid_template_rows(),
  )
  let auto_col_specs = @style.GridTrackSize::expand_tracks(
    container_style.grid_auto_columns(),
  )
  let auto_row_specs = @style.GridTrackSize::expand_tracks(
    container_style.grid_auto_rows(),
  )
  let explicit_cols = explicit_col_specs.length()
  let explicit_rows = explicit_row_specs.length()

  let flow = container_style.grid_auto_flow()
  let is_row_flow = match flow {
    @style.GridAutoFlow::Row | @style.GridAutoFlow::RowDense => true
    @style.GridAutoFlow::Column | @style.GridAutoFlow::ColumnDense => false
  }
  let is_dense = match flow {
    @style.GridAutoFlow::RowDense | @style.GridAutoFlow::ColumnDense => true
    @style.GridAutoFlow::Row | @style.GridAutoFlow::Column => false
  }

  // Filter Display::None and separate Position::Absolute out-of-flow children.
  let in_flow_raw : Array[GridItem] = []
  let abs_items : Array[AbsGridItem] = []
  for dom_index = 0
      dom_index < raw_children.length()
      dom_index = dom_index + 1 {
    let (cid, cstyle) = raw_children[dom_index]
    if cstyle.display() == @style.Display::None {
      continue
    }
    if cstyle.position() == @style.Position::Absolute {
      abs_items.push({ node_id: cid, style: cstyle, })
      continue
    }
    in_flow_raw.push({
      node_id: cid,
      style: cstyle,
      dom_index,
      order: cstyle.order(),
      col_start: 0,
      col_end: 0,
      row_start: 0,
      row_end: 0,
      col_target_w: None,
      col_area_w: 0.0,
    })
  }

  // Stable sort by (order, dom_index).
  in_flow_raw.sort_by(fn(a, b) {
    let ord = a.order.compare(b.order)
    if ord != 0 {
      ord
    } else {
      a.dom_index.compare(b.dom_index)
    }
  })

  let explicit_p = if is_row_flow { explicit_rows } else { explicit_cols }
  let explicit_s = if is_row_flow { explicit_cols } else { explicit_rows }

  let pending : Array[PendingItem] = Array(capacity=in_flow_raw.length())
  for item in in_flow_raw {
    let gp = item.style.grid_placement()
    let row_spec = resolve_axis_placement(
      gp.row_start,
      gp.row_end,
      explicit_rows,
    )
    let col_spec = resolve_axis_placement(
      gp.column_start,
      gp.column_end,
      explicit_cols,
    )
    let (p_spec, s_spec) = if is_row_flow {
      (row_spec, col_spec)
    } else {
      (col_spec, row_spec)
    }
    pending.push({
      item,
      p_spec,
      s_spec,
      placed: false,
      p_start: 0,
      p_end: 0,
      s_start: 0,
      s_end: 0,
    })
  }

  let mut min_p = 0
  let mut max_p = explicit_p
  let mut min_s = 0
  let mut max_s = explicit_s
  let occ = OccupancyGrid::new(0, explicit_p, 0, explicit_s)

  // Step 1: Position items with definite positions on both axes.
  for entry in pending {
    match (entry.p_spec, entry.s_spec) {
      (AxisPlacement::Definite(ps, pe), AxisPlacement::Definite(ss, se)) => {
        entry.p_start = ps
        entry.p_end = pe
        entry.s_start = ss
        entry.s_end = se
        entry.placed = true
        min_p = min_int(min_p, ps)
        max_p = max_int(max_p, pe)
        min_s = min_int(min_s, ss)
        max_s = max_int(max_s, se)
        occ.mark_range(ps, pe, ss, se)
      }
      _ => ()
    }
  }

  // Step 2: Position items locked to a definite primary axis track.
  let step2_cursors : Map[Int32, Int32] = Map([])
  for entry in pending {
    if entry.placed {
      continue
    }
    match (entry.p_spec, entry.s_spec) {
      (AxisPlacement::Definite(ps, pe), AxisPlacement::Auto(s_span)) => {
        min_p = min_int(min_p, ps)
        max_p = max_int(max_p, pe)
        let mut s = if is_dense {
          0
        } else {
          step2_cursors.get(ps).unwrap_or(0)
        }
        while !occ.is_range_free(ps, pe, s, s + s_span) {
          s = s + 1
        }
        entry.p_start = ps
        entry.p_end = pe
        entry.s_start = s
        entry.s_end = s + s_span
        entry.placed = true
        min_s = min_int(min_s, s)
        max_s = max_int(max_s, s + s_span)
        occ.mark_range(ps, pe, s, s + s_span)
        if !is_dense {
          step2_cursors.set(ps, s + s_span)
        }
      }
      _ => ()
    }
  }

  // Step 3: Determine the secondary axis bounds [min_s, max_s) of the implicit grid.
  let mut has_unplaced = false
  let mut max_auto_s_span = 1
  for entry in pending {
    if entry.placed {
      continue
    }
    has_unplaced = true
    match entry.s_spec {
      AxisPlacement::Definite(ss, se) => {
        min_s = min_int(min_s, ss)
        max_s = max_int(max_s, se)
      }
      AxisPlacement::Auto(s_span) =>
        max_auto_s_span = max_int(max_auto_s_span, s_span)
    }
  }
  if has_unplaced {
    max_s = max_int(max_s, min_s + max_int(max_auto_s_span, 1))
  }

  // Step 4: Position remaining items with auto-placement cursor starting at (min_p, min_s).
  if has_unplaced {
    let mut cursor_p = min_p
    let mut cursor_s = min_s
    for entry in pending {
      if entry.placed {
        continue
      }
      match (entry.p_spec, entry.s_spec) {
        (AxisPlacement::Auto(p_span), AxisPlacement::Definite(ss, se)) =>
          if is_dense {
            let mut p = min_p
            while !occ.is_range_free(p, p + p_span, ss, se) {
              p = p + 1
            }
            entry.p_start = p
            entry.p_end = p + p_span
            entry.s_start = ss
            entry.s_end = se
            entry.placed = true
            min_p = min_int(min_p, p)
            max_p = max_int(max_p, p + p_span)
            occ.mark_range(p, p + p_span, ss, se)
          } else {
            if ss < cursor_s {
              cursor_p = cursor_p + 1
            }
            cursor_s = ss
            while !occ.is_range_free(cursor_p, cursor_p + p_span, ss, se) {
              cursor_p = cursor_p + 1
            }
            entry.p_start = cursor_p
            entry.p_end = cursor_p + p_span
            entry.s_start = ss
            entry.s_end = se
            entry.placed = true
            min_p = min_int(min_p, cursor_p)
            max_p = max_int(max_p, cursor_p + p_span)
            occ.mark_range(cursor_p, cursor_p + p_span, ss, se)
          }
        (AxisPlacement::Auto(p_span), AxisPlacement::Auto(s_span)) => {
          if is_dense {
            cursor_p = min_p
            cursor_s = min_s
          }
          let mut p = cursor_p
          let mut s = cursor_s
          while true {
            if s + s_span <= max_s {
              if occ.is_range_free(p, p + p_span, s, s + s_span) {
                entry.p_start = p
                entry.p_end = p + p_span
                entry.s_start = s
                entry.s_end = s + s_span
                entry.placed = true
                min_p = min_int(min_p, p)
                max_p = max_int(max_p, p + p_span)
                occ.mark_range(p, p + p_span, s, s + s_span)
                cursor_p = p
                cursor_s = s + s_span
                break
              }
              s = s + 1
            } else {
              p = p + 1
              s = min_s
            }
          }
        }
        _ => ()
      }
    }
  }

  // Convert (primary, secondary) bounds back to (row, col) and normalize by +neg_count.
  let (min_row, max_row, min_col, max_col) = if is_row_flow {
    (min_p, max_p, min_s, max_s)
  } else {
    (min_s, max_s, min_p, max_p)
  }
  let col_neg_implicit = if min_col < 0 { -min_col } else { 0 }
  let row_neg_implicit = if min_row < 0 { -min_row } else { 0 }
  let total_cols = max_int(explicit_cols, max_col) + col_neg_implicit
  let total_rows = max_int(explicit_rows, max_row) + row_neg_implicit

  let in_flow_items : Array[GridItem] = Array(capacity=pending.length())
  for entry in pending {
    let item = entry.item
    if is_row_flow {
      item.row_start = entry.p_start + row_neg_implicit
      item.row_end = entry.p_end + row_neg_implicit
      item.col_start = entry.s_start + col_neg_implicit
      item.col_end = entry.s_end + col_neg_implicit
    } else {
      item.col_start = entry.p_start + col_neg_implicit
      item.col_end = entry.p_end + col_neg_implicit
      item.row_start = entry.s_start + row_neg_implicit
      item.row_end = entry.s_end + row_neg_implicit
    }
    in_flow_items.push(item)
  }

  let col_tracks = build_normalized_tracks(
    explicit_col_specs, auto_col_specs, col_neg_implicit, total_cols,
  )
  let row_tracks = build_normalized_tracks(
    explicit_row_specs, auto_row_specs, row_neg_implicit, total_rows,
  )

  {
    col_tracks,
    row_tracks,
    col_neg_implicit,
    row_neg_implicit,
    explicit_cols,
    explicit_rows,
    in_flow_items,
    abs_items,
  }
}

///|
/// Collects direct children of `node_id` from `ctx` and executes W3C §7–§8
/// grid topology and placement.
fn place_grid_items(
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  container_style : @style.BoxStyle,
) -> PlacedGrid {
  let raw_children : Array[(@geom.LayoutNodeId, @style.BoxStyle)] = []
  ctx.for_each_child(node_id, fn(cid) {
    let cstyle = ctx.style(cid).unwrap_or(@style.BoxStyle::default())
    raw_children.push((cid, cstyle))
  })
  place_raw_items(container_style, raw_children)
}
