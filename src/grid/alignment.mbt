///|
/// Computes `(initial_offset, extra_gap)` for distributing `track_count` tracks
/// with `free_space` under `JustifyContent` (D-05).
fn justify_distribution(
  mode : @style.JustifyContent,
  track_count : Int32,
  free_space : Double,
) -> (Double, Double) {
  if track_count <= 0 {
    return (0.0, 0.0)
  }
  match mode {
    @style.JustifyContent::FlexStart => (0.0, 0.0)
    @style.JustifyContent::FlexEnd => (free_space, 0.0)
    @style.JustifyContent::Center => (free_space * 0.5, 0.0)
    @style.JustifyContent::SpaceBetween =>
      if track_count <= 1 || free_space <= 0.0 {
        (0.0, 0.0)
      } else {
        (0.0, free_space / (track_count - 1).to_double())
      }
    @style.JustifyContent::SpaceAround =>
      if free_space <= 0.0 {
        (0.0, 0.0)
      } else if track_count == 1 {
        (free_space * 0.5, 0.0)
      } else {
        let step = free_space / track_count.to_double()
        (step * 0.5, step)
      }
    @style.JustifyContent::SpaceEvenly =>
      if free_space <= 0.0 {
        (0.0, 0.0)
      } else if track_count == 1 {
        (free_space * 0.5, 0.0)
      } else {
        let step = free_space / (track_count + 1).to_double()
        (step, step)
      }
  }
}

///|
/// Computes `(initial_offset, extra_gap)` for distributing `track_count` tracks
/// with `free_space` under `AlignContent` (D-05).
fn align_content_distribution(
  mode : @style.AlignContent,
  track_count : Int32,
  free_space : Double,
) -> (Double, Double) {
  if track_count <= 0 {
    return (0.0, 0.0)
  }
  match mode {
    @style.AlignContent::Stretch | @style.AlignContent::FlexStart => (0.0, 0.0)
    @style.AlignContent::FlexEnd => (free_space, 0.0)
    @style.AlignContent::Center => (free_space * 0.5, 0.0)
    @style.AlignContent::SpaceBetween =>
      if track_count <= 1 || free_space <= 0.0 {
        (0.0, 0.0)
      } else {
        (0.0, free_space / (track_count - 1).to_double())
      }
    @style.AlignContent::SpaceAround =>
      if free_space <= 0.0 {
        (0.0, 0.0)
      } else if track_count == 1 {
        (free_space * 0.5, 0.0)
      } else {
        let step = free_space / track_count.to_double()
        (step * 0.5, step)
      }
    @style.AlignContent::SpaceEvenly =>
      if free_space <= 0.0 {
        (0.0, 0.0)
      } else if track_count == 1 {
        (free_space * 0.5, 0.0)
      } else {
        let step = free_space / (track_count + 1).to_double()
        (step, step)
      }
  }
}

///|
/// Assigns `track.position` for every track in `tracks` starting from
/// `content_start` using `(initial_offset, extra_gap)`.
fn assign_track_positions(
  tracks : Array[GridTrack],
  gap : Double,
  content_start : Double,
  initial_offset : Double,
  extra_gap : Double,
) -> Unit {
  let step_gap = gap + non_negative(extra_gap)
  let mut cursor = content_start + initial_offset
  for i = 0; i < tracks.length(); i = i + 1 {
    tracks[i].position = cursor
    cursor = cursor + tracks[i].base_size + step_gap
  }
}

///|
/// Computes `(origin, length)` of the merged grid area spanning `[start, end)`
/// on `tracks`, naturally including all inter-track `gap + extra_gap`.
fn track_area_span(
  tracks : Array[GridTrack],
  start : Int32,
  end : Int32,
  fallback_start : Double,
) -> (Double, Double) {
  let n = tracks.length()
  if n == 0 || start < 0 || end <= start || end > n {
    return (fallback_start, 0.0)
  }
  let pos0 = tracks[start].position
  let last = tracks[end - 1]
  let end_pos = last.position + last.base_size
  (pos0, non_negative(end_pos - pos0))
}

///|
/// Populates each in-flow item's `col_area_w` and `col_target_w` after column
/// tracks have been sized and provisionally positioned, so row track sizing
/// knows exact horizontal constraints for text wrapping and `aspect_ratio`.
fn prepare_item_column_targets(
  col_tracks : Array[GridTrack],
  items : Array[GridItem],
  start_x : Double,
) -> Unit {
  for item in items {
    let (_, area_w) = track_area_span(
      col_tracks,
      item.col_start,
      item.col_end,
      start_x,
    )
    item.col_area_w = area_w
    let style = item.style
    let margin = style.margin()
    let (ml, ml_auto) = resolve_margin_side(margin.left, Some(area_w))
    let (mr, mr_auto) = resolve_margin_side(margin.right, Some(area_w))
    let pad = resolve_lp_edges(style.padding(), area_w)
    let brd = resolve_lp_edges(style.border(), area_w)
    let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
    let v_inset = pad.vertical_sum() + brd.vertical_sum()
    let box_sizing = style.box_sizing()

    let min_w = resolve_dim_border_box(
      style.min_width(),
      Some(area_w),
      h_inset,
      box_sizing,
    )
    let max_w = resolve_dim_border_box(
      style.max_width(),
      Some(area_w),
      h_inset,
      box_sizing,
    )
    let min_h = resolve_dim_border_box(
      style.min_height(),
      None,
      v_inset,
      box_sizing,
    )
    let max_h = resolve_dim_border_box(
      style.max_height(),
      None,
      v_inset,
      box_sizing,
    )
    let explicit_w : Double? = match
      resolve_dim_border_box(style.width(), Some(area_w), h_inset, box_sizing) {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None => None
    }
    let explicit_h : Double? = match
      resolve_dim_border_box(style.height(), None, v_inset, box_sizing) {
      Some(h) => Some(clamp_min_max(h, min_h, max_h))
      None => None
    }
    let (ar_w, _) = apply_aspect_ratio(
      explicit_w,
      explicit_h,
      style.aspect_ratio(),
      h_inset,
      v_inset,
      box_sizing,
    )

    // Inline axis follows CSS Grid initial `normal` (D-05): stretch when
    // width is Auto and no horizontal margin: auto (including dual-Auto items
    // with `aspect_ratio`, so row sizing can derive block height from the
    // stretched inline width).
    let target_w : Double? = match ar_w {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None =>
        if !ml_auto && !mr_auto {
          let stretched = non_negative(area_w - ml - mr)
          Some(max_double(clamp_min_max(stretched, min_w, max_w), h_inset))
        } else {
          None
        }
    }
    item.col_target_w = target_w
  }
}

///|
/// Layout result aggregated across all placed in-flow and absolute items.
priv struct FinalItemsSummary {
  content_w : Double
  content_h : Double
  first_baseline : Double?
}

///|
/// Finalizes sizing, alignment, baseline propagation, position write-back, and
/// overflow `content_size` for all in-flow grid items (D-05).
fn layout_and_align_in_flow_items(
  ctx : @tree.LayoutContext,
  container_style : @style.BoxStyle,
  placed : PlacedGrid,
  run_mode : @tree.RunMode,
  start_x : Double,
  start_y : Double,
) -> FinalItemsSummary {
  let col_tracks = placed.col_tracks
  let row_tracks = placed.row_tracks
  let items = placed.in_flow_items
  let row_count = row_tracks.length()

  // Pre-compute baseline ascents per starting row for Baseline-aligned items.
  let row_max_ascent = Array::make(row_count, 0.0)
  let row_has_baseline = Array::make(row_count, false)

  // Per-item intermediate geometry so Baseline pass can share measurements.
  let n = items.length()
  let child_w_arr = Array::make(n, 0.0)
  let child_h_arr = Array::make(n, 0.0)
  let child_cw_arr = Array::make(n, 0.0)
  let child_ch_arr = Array::make(n, 0.0)
  let child_base_arr : Array[Double?] = Array::make(n, None)
  let area_x_arr = Array::make(n, 0.0)
  let area_y_arr = Array::make(n, 0.0)
  let area_w_arr = Array::make(n, 0.0)
  let area_h_arr = Array::make(n, 0.0)
  let ml_arr = Array::make(n, 0.0)
  let mr_arr = Array::make(n, 0.0)
  let mt_arr = Array::make(n, 0.0)
  let mb_arr = Array::make(n, 0.0)
  let ml_auto_arr = Array::make(n, false)
  let mr_auto_arr = Array::make(n, false)
  let mt_auto_arr = Array::make(n, false)
  let mb_auto_arr = Array::make(n, false)
  let align_arr : Array[@style.AlignItems] = Array::make(
    n,
    @style.AlignItems::Stretch,
  )

  for i = 0; i < n; i = i + 1 {
    let item = items[i]
    let (ax, aw) = track_area_span(
      col_tracks,
      item.col_start,
      item.col_end,
      start_x,
    )
    let (ay, ah) = track_area_span(
      row_tracks,
      item.row_start,
      item.row_end,
      start_y,
    )
    area_x_arr[i] = ax
    area_y_arr[i] = ay
    area_w_arr[i] = aw
    area_h_arr[i] = ah

    let style = item.style
    let margin = style.margin()
    let (ml, mla) = resolve_margin_side(margin.left, Some(aw))
    let (mr, mra) = resolve_margin_side(margin.right, Some(aw))
    let (mt, mta) = resolve_margin_side(margin.top, Some(aw))
    let (mb, mba) = resolve_margin_side(margin.bottom, Some(aw))
    ml_arr[i] = ml
    mr_arr[i] = mr
    mt_arr[i] = mt
    mb_arr[i] = mb
    ml_auto_arr[i] = mla
    mr_auto_arr[i] = mra
    mt_auto_arr[i] = mta
    mb_auto_arr[i] = mba

    let align = style.align_self().resolve(container_style.align_items())
    align_arr[i] = align

    let pad = resolve_lp_edges(style.padding(), aw)
    let brd = resolve_lp_edges(style.border(), aw)
    let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
    let v_inset = pad.vertical_sum() + brd.vertical_sum()
    let box_sizing = style.box_sizing()

    let min_w = resolve_dim_border_box(
      style.min_width(),
      Some(aw),
      h_inset,
      box_sizing,
    )
    let max_w = resolve_dim_border_box(
      style.max_width(),
      Some(aw),
      h_inset,
      box_sizing,
    )
    let min_h = resolve_dim_border_box(
      style.min_height(),
      Some(ah),
      v_inset,
      box_sizing,
    )
    let max_h = resolve_dim_border_box(
      style.max_height(),
      Some(ah),
      v_inset,
      box_sizing,
    )

    let raw_w : Double? = match
      resolve_dim_border_box(style.width(), Some(aw), h_inset, box_sizing) {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None => None
    }
    let raw_h : Double? = match
      resolve_dim_border_box(style.height(), Some(ah), v_inset, box_sizing) {
      Some(h) => Some(clamp_min_max(h, min_h, max_h))
      None => None
    }
    let (ar_w, ar_h) = apply_aspect_ratio(
      raw_w,
      raw_h,
      style.aspect_ratio(),
      h_inset,
      v_inset,
      box_sizing,
    )

    let mut known_w : Double? = match ar_w {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None =>
        if !mla && !mra {
          let stretched = non_negative(aw - ml - mr)
          Some(max_double(clamp_min_max(stretched, min_w, max_w), h_inset))
        } else {
          None
        }
    }
    let mut known_h : Double? = match ar_h {
      Some(h) => Some(clamp_min_max(h, min_h, max_h))
      None =>
        if style.aspect_ratio() is Some(_) && known_w is Some(_) {
          // Dual-Auto + aspect_ratio: preserve aspect ratio by deriving block
          // height from stretched inline width instead of stretching height.
          None
        } else if align == @style.AlignItems::Stretch && !mta && !mba {
          let stretched = non_negative(ah - mt - mb)
          Some(max_double(clamp_min_max(stretched, min_h, max_h), v_inset))
        } else {
          None
        }
    }

    // If aspect_ratio is present and only one axis was stretched/known, derive the other.
    if style.aspect_ratio() is Some(_) &&
      (known_w is Some(_)) != (known_h is Some(_)) {
      let (dw, dh) = apply_aspect_ratio(
        known_w,
        known_h,
        style.aspect_ratio(),
        h_inset,
        v_inset,
        box_sizing,
      )
      known_w = match dw {
        Some(w) => Some(clamp_min_max(w, min_w, max_w))
        None => None
      }
      known_h = match dh {
        Some(h) => Some(clamp_min_max(h, min_h, max_h))
        None => None
      }
    }

    let avail_w = match known_w {
      Some(w) => @style.AvailableSpace::definite(w)
      None => @style.AvailableSpace::definite(non_negative(aw - ml - mr))
    }
    let avail_h = match known_h {
      Some(h) => @style.AvailableSpace::definite(h)
      None => @style.AvailableSpace::definite(non_negative(ah - mt - mb))
    }

    let child_out = ctx.compute_child(
      item.node_id,
      @tree.LayoutInput::new(
        run_mode~,
        sizing_mode=@tree.SizingMode::InherentSize,
        known_width=known_w,
        known_height=known_h,
        parent_width=Some(aw),
        parent_height=Some(ah),
        available_width=avail_w,
        available_height=avail_h,
      ),
    )

    let cw = child_out.size().width()
    let ch = child_out.size().height()
    child_w_arr[i] = cw
    child_h_arr[i] = ch
    child_cw_arr[i] = child_out.content_size().width()
    child_ch_arr[i] = child_out.content_size().height()
    child_base_arr[i] = child_out.first_baseline()

    if align == @style.AlignItems::Baseline &&
      !mta &&
      !mba &&
      item.row_start >= 0 &&
      item.row_start < row_count {
      let b = child_out.first_baseline().unwrap_or(ch)
      let ascent = mt + b
      if !row_has_baseline[item.row_start] ||
        ascent > row_max_ascent[item.row_start] {
        row_max_ascent[item.row_start] = ascent
        row_has_baseline[item.row_start] = true
      }
    }
  }

  // Position every item and compute container overflow content_size and first_baseline.
  let mut content_w = 0.0
  let mut content_h = 0.0
  if !col_tracks.is_empty() {
    let last_col = col_tracks[col_tracks.length() - 1]
    content_w = max_double(
      content_w,
      non_negative(last_col.position + last_col.base_size - start_x),
    )
  }
  if !row_tracks.is_empty() {
    let last_row = row_tracks[row_tracks.length() - 1]
    content_h = max_double(
      content_h,
      non_negative(last_row.position + last_row.base_size - start_y),
    )
  }

  // Container first_baseline: prefer first row with baseline-aligned items (D-05).
  let mut first_baseline : Double? = None
  for r = 0; r < row_count; r = r + 1 {
    if row_has_baseline[r] {
      first_baseline = Some(row_tracks[r].position + row_max_ascent[r])
      break
    }
  }
  let mut fallback_row = 2147483647
  let mut fallback_col = 2147483647
  let mut fallback_baseline : Double? = None

  for i = 0; i < n; i = i + 1 {
    let item = items[i]
    let ax = area_x_arr[i]
    let ay = area_y_arr[i]
    let aw = area_w_arr[i]
    let ah = area_h_arr[i]
    let cw = child_w_arr[i]
    let ch = child_h_arr[i]
    let ml = ml_arr[i]
    let mr = mr_arr[i]
    let mt = mt_arr[i]
    let mb = mb_arr[i]
    let mla = ml_auto_arr[i]
    let mra = mr_auto_arr[i]
    let mta = mt_auto_arr[i]
    let mba = mb_auto_arr[i]

    // Horizontal positioning (margin: auto takes precedence, else start-aligned).
    let free_x = aw - cw - ml - mr
    let child_x = if mla && mra {
      ax + ml + non_negative(free_x) * 0.5
    } else if mla {
      ax + ml + non_negative(free_x)
    } else {
      ax + ml
    }

    // Vertical positioning (margin: auto takes precedence, else AlignItems/AlignSelf).
    let free_y = ah - ch - mt - mb
    let child_y = if mta && mba {
      ay + mt + non_negative(free_y) * 0.5
    } else if mta {
      ay + mt + non_negative(free_y)
    } else if mba {
      ay + mt
    } else {
      match align_arr[i] {
        @style.AlignItems::Stretch | @style.AlignItems::FlexStart => ay + mt
        @style.AlignItems::FlexEnd => ay + ah - mb - ch
        @style.AlignItems::Center => ay + mt + free_y * 0.5
        @style.AlignItems::Baseline => {
          let b = child_base_arr[i].unwrap_or(ch)
          if item.row_start >= 0 && item.row_start < row_count {
            ay + row_max_ascent[item.row_start] - b
          } else {
            ay + mt
          }
        }
      }
    }

    if run_mode == @tree.RunMode::PerformLayout {
      ctx.set_child_position(item.node_id, @geom.Point::new(child_x, child_y))
    }

    // Overflow content_size contribution (relative to container content box origin).
    let pad = resolve_lp_edges(item.style.padding(), aw)
    let brd = resolve_lp_edges(item.style.border(), aw)
    let child_ov = item.style.overflow()
    let child_right = if child_ov.x == @style.Overflow::Visible {
      max_double(
        child_x + cw,
        child_x + brd.left() + pad.left() + child_cw_arr[i],
      )
    } else {
      child_x + cw
    }
    let child_bottom = if child_ov.y == @style.Overflow::Visible {
      max_double(
        child_y + ch,
        child_y + brd.top() + pad.top() + child_ch_arr[i],
      )
    } else {
      child_y + ch
    }
    content_w = max_double(content_w, non_negative(child_right - start_x))
    content_h = max_double(content_h, non_negative(child_bottom - start_y))

    // Track fallback first_baseline ordered by (row_start, col_start).
    if first_baseline is None {
      if item.row_start < fallback_row ||
        (item.row_start == fallback_row && item.col_start < fallback_col) {
        fallback_row = item.row_start
        fallback_col = item.col_start
        fallback_baseline = Some(child_y + child_base_arr[i].unwrap_or(ch))
      }
    }
  }

  let resolved_baseline = match first_baseline {
    Some(_) => first_baseline
    None => fallback_baseline
  }

  { content_w, content_h, first_baseline: resolved_baseline, }
}

///|
/// Resolves a single axis containing block `(cb_start, cb_size)` for a
/// `Position::Absolute` grid child per W3C CSS Grid §9.1 (D-06).
///
/// Distinguishes start edges (`tracks[i].position`) from end edges
/// (`tracks[j - 1].position + tracks[j - 1].base_size`) so inter-track gaps
/// are excluded from adjacent edges; `Auto` and out-of-range lines fall back
/// to the container padding box `[pad_start, pad_end]`.
fn resolve_abs_axis_cb(
  raw_start : @style.GridLine,
  raw_end : @style.GridLine,
  tracks : Array[GridTrack],
  explicit_count : Int32,
  neg_implicit : Int32,
  pad_start : Double,
  pad_end : Double,
) -> (Double, Double) {
  let total = tracks.length()
  let start = match raw_start {
    @style.GridLine::Index(0) => @style.GridLine::auto()
    other => other
  }
  let end = match raw_end {
    @style.GridLine::Index(0) => @style.GridLine::auto()
    other => other
  }
  let start_edge = fn(line : Int32) -> Double? {
    if total == 0 || line < 0 || line > total {
      None
    } else if line == total {
      let last = tracks[total - 1]
      Some(last.position + last.base_size)
    } else {
      Some(tracks[line].position)
    }
  }
  let end_edge = fn(line : Int32) -> Double? {
    if total == 0 || line < 0 || line > total {
      None
    } else if line == 0 {
      Some(tracks[0].position)
    } else {
      let prev = tracks[line - 1]
      Some(prev.position + prev.base_size)
    }
  }
  let (cb_s, cb_e) = match (start, end) {
    (@style.GridLine::Index(s), @style.GridLine::Index(e)) => {
      let ls = resolve_origin_zero_line(s, explicit_count) + neg_implicit
      let le = resolve_origin_zero_line(e, explicit_count) + neg_implicit
      (start_edge(ls).unwrap_or(pad_start), end_edge(le).unwrap_or(pad_end))
    }
    (@style.GridLine::Index(s), @style.GridLine::Span(n)) => {
      let ls = resolve_origin_zero_line(s, explicit_count) + neg_implicit
      let le = ls + clamp_span_int(n)
      (start_edge(ls).unwrap_or(pad_start), end_edge(le).unwrap_or(pad_end))
    }
    (@style.GridLine::Span(n), @style.GridLine::Index(e)) => {
      let le = resolve_origin_zero_line(e, explicit_count) + neg_implicit
      let ls = le - clamp_span_int(n)
      (start_edge(ls).unwrap_or(pad_start), end_edge(le).unwrap_or(pad_end))
    }
    (@style.GridLine::Index(s), @style.GridLine::Auto) => {
      let ls = resolve_origin_zero_line(s, explicit_count) + neg_implicit
      (start_edge(ls).unwrap_or(pad_start), pad_end)
    }
    (@style.GridLine::Auto, @style.GridLine::Index(e)) => {
      let le = resolve_origin_zero_line(e, explicit_count) + neg_implicit
      (pad_start, end_edge(le).unwrap_or(pad_end))
    }
    _ => (pad_start, pad_end)
  }
  (cb_s, non_negative(cb_e - cb_s))
}

///|
fn resolve_inset_side(dim : @style.Dimension, cb_size : Double) -> Double? {
  match dim {
    @style.Dimension::Auto => None
    @style.Dimension::Px(v) => Some(@geom.sanitize_finite(v))
    @style.Dimension::Percent(p) => Some(@geom.sanitize_finite(p * cb_size))
  }
}

///|
/// Solves and positions all `Position::Absolute` grid children per W3C §9.1
/// and updates container overflow `(content_w, content_h)` (D-06).
fn layout_absolute_items(
  ctx : @tree.LayoutContext,
  container_style : @style.BoxStyle,
  placed : PlacedGrid,
  run_mode : @tree.RunMode,
  brd : @geom.Edges,
  outer_w : Double,
  outer_h : Double,
  start_x : Double,
  start_y : Double,
  base_content_w : Double,
  base_content_h : Double,
) -> (Double, Double) {
  let mut content_w = base_content_w
  let mut content_h = base_content_h
  if placed.abs_items.is_empty() {
    return (content_w, content_h)
  }
  let pad_left = brd.left()
  let pad_right = max_double(pad_left, outer_w - brd.right())
  let pad_top = brd.top()
  let pad_bottom = max_double(pad_top, outer_h - brd.bottom())

  for abs in placed.abs_items {
    let style = abs.style
    let gp = style.grid_placement()
    let (cb_x, cb_w) = resolve_abs_axis_cb(
      gp.column_start,
      gp.column_end,
      placed.col_tracks,
      placed.explicit_cols,
      placed.col_neg_implicit,
      pad_left,
      pad_right,
    )
    let (cb_y, cb_h) = resolve_abs_axis_cb(
      gp.row_start,
      gp.row_end,
      placed.row_tracks,
      placed.explicit_rows,
      placed.row_neg_implicit,
      pad_top,
      pad_bottom,
    )

    let inset = style.inset()
    let ins_l = resolve_inset_side(inset.left, cb_w)
    let ins_r = resolve_inset_side(inset.right, cb_w)
    let ins_t = resolve_inset_side(inset.top, cb_h)
    let ins_b = resolve_inset_side(inset.bottom, cb_h)

    let margin = style.margin()
    let (ml, mla) = resolve_margin_side(margin.left, Some(cb_w))
    let (mr, mra) = resolve_margin_side(margin.right, Some(cb_w))
    let (mt, mta) = resolve_margin_side(margin.top, Some(cb_w))
    let (mb, mba) = resolve_margin_side(margin.bottom, Some(cb_w))

    let pad = resolve_lp_edges(style.padding(), cb_w)
    let cbrd = resolve_lp_edges(style.border(), cb_w)
    let h_inset = pad.horizontal_sum() + cbrd.horizontal_sum()
    let v_inset = pad.vertical_sum() + cbrd.vertical_sum()
    let box_sizing = style.box_sizing()

    let min_w = resolve_dim_border_box(
      style.min_width(),
      Some(cb_w),
      h_inset,
      box_sizing,
    )
    let max_w = resolve_dim_border_box(
      style.max_width(),
      Some(cb_w),
      h_inset,
      box_sizing,
    )
    let min_h = resolve_dim_border_box(
      style.min_height(),
      Some(cb_h),
      v_inset,
      box_sizing,
    )
    let max_h = resolve_dim_border_box(
      style.max_height(),
      Some(cb_h),
      v_inset,
      box_sizing,
    )

    let raw_w : Double? = match
      resolve_dim_border_box(style.width(), Some(cb_w), h_inset, box_sizing) {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None => None
    }
    let raw_h : Double? = match
      resolve_dim_border_box(style.height(), Some(cb_h), v_inset, box_sizing) {
      Some(h) => Some(clamp_min_max(h, min_h, max_h))
      None => None
    }
    let (ar_w, ar_h) = apply_aspect_ratio(
      raw_w,
      raw_h,
      style.aspect_ratio(),
      h_inset,
      v_inset,
      box_sizing,
    )

    let mut known_w : Double? = match ar_w {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None =>
        match (ins_l, ins_r) {
          (Some(l), Some(r)) => {
            let stretched = non_negative(cb_w - l - r - ml - mr)
            Some(max_double(clamp_min_max(stretched, min_w, max_w), h_inset))
          }
          _ => None
        }
    }
    let mut known_h : Double? = match ar_h {
      Some(h) => Some(clamp_min_max(h, min_h, max_h))
      None =>
        match (ins_t, ins_b) {
          (Some(t), Some(b)) if style.aspect_ratio() is None || known_w is None => {
            let stretched = non_negative(cb_h - t - b - mt - mb)
            Some(max_double(clamp_min_max(stretched, min_h, max_h), v_inset))
          }
          _ => None
        }
    }
    if style.aspect_ratio() is Some(_) &&
      (known_w is Some(_)) != (known_h is Some(_)) {
      let (dw, dh) = apply_aspect_ratio(
        known_w,
        known_h,
        style.aspect_ratio(),
        h_inset,
        v_inset,
        box_sizing,
      )
      known_w = match dw {
        Some(w) => Some(clamp_min_max(w, min_w, max_w))
        None => None
      }
      known_h = match dh {
        Some(h) => Some(clamp_min_max(h, min_h, max_h))
        None => None
      }
    }

    let child_out = ctx.compute_child(
      abs.node_id,
      @tree.LayoutInput::new(
        run_mode~,
        sizing_mode=@tree.SizingMode::InherentSize,
        known_width=known_w,
        known_height=known_h,
        parent_width=Some(cb_w),
        parent_height=Some(cb_h),
        available_width=@style.AvailableSpace::definite(cb_w),
        available_height=@style.AvailableSpace::definite(cb_h),
      ),
    )
    let cw = child_out.size().width()
    let ch = child_out.size().height()

    let child_x = match (ins_l, ins_r) {
      (Some(l), Some(r)) => {
        let free = cb_w - l - r - cw - ml - mr
        if mla && mra {
          cb_x + l + ml + non_negative(free) * 0.5
        } else if mla {
          cb_x + l + ml + non_negative(free)
        } else {
          cb_x + l + ml
        }
      }
      (Some(l), None) => cb_x + l + ml
      (None, Some(r)) => cb_x + cb_w - r - mr - cw
      (None, None) => {
        let free = cb_w - cw - ml - mr
        if mla && mra {
          cb_x + ml + non_negative(free) * 0.5
        } else if mla {
          cb_x + ml + non_negative(free)
        } else {
          cb_x + ml
        }
      }
    }

    let align = style.align_self().resolve(container_style.align_items())
    let child_y = match (ins_t, ins_b) {
      (Some(t), Some(b)) => {
        let free = cb_h - t - b - ch - mt - mb
        if mta && mba {
          cb_y + t + mt + non_negative(free) * 0.5
        } else if mta {
          cb_y + t + mt + non_negative(free)
        } else {
          cb_y + t + mt
        }
      }
      (Some(t), None) => cb_y + t + mt
      (None, Some(b)) => cb_y + cb_h - b - mb - ch
      (None, None) => {
        let free = cb_h - ch - mt - mb
        if mta && mba {
          cb_y + mt + non_negative(free) * 0.5
        } else if mta {
          cb_y + mt + non_negative(free)
        } else {
          match align {
            @style.AlignItems::FlexEnd => cb_y + cb_h - mb - ch
            @style.AlignItems::Center => cb_y + mt + free * 0.5
            @style.AlignItems::Stretch
            | @style.AlignItems::FlexStart
            | @style.AlignItems::Baseline => cb_y + mt
          }
        }
      }
    }

    if run_mode == @tree.RunMode::PerformLayout {
      ctx.set_child_position(abs.node_id, @geom.Point::new(child_x, child_y))
    }

    let child_ov = style.overflow()
    let child_right = if child_ov.x == @style.Overflow::Visible {
      max_double(
        child_x + cw,
        child_x + cbrd.left() + pad.left() + child_out.content_size().width(),
      )
    } else {
      child_x + cw
    }
    let child_bottom = if child_ov.y == @style.Overflow::Visible {
      max_double(
        child_y + ch,
        child_y + cbrd.top() + pad.top() + child_out.content_size().height(),
      )
    } else {
      child_y + ch
    }
    content_w = max_double(content_w, non_negative(child_right - start_x))
    content_h = max_double(content_h, non_negative(child_bottom - start_y))
  }

  (content_w, content_h)
}
