///|
/// Standard box-model solver for non-`Display::Grid` nodes when `GridSolver` is
/// used standalone (e.g., leaf boxes or wrapper containers with default
/// `Display::Flex` or `Display::Block` in unit tests) (D-01).
fn compute_non_grid_box(
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  style : @style.BoxStyle,
  input : @tree.LayoutInput,
) -> @tree.LayoutOutput {
  let pct_w = input.parent_width().unwrap_or(0.0)
  let pad = resolve_lp_edges(style.padding(), pct_w)
  let brd = resolve_lp_edges(style.border(), pct_w)
  if input.run_mode() == @tree.RunMode::PerformLayout {
    ctx.set_node_edges(node_id, padding=pad, border=brd)
  }
  let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
  let v_inset = pad.vertical_sum() + brd.vertical_sum()
  let box_sizing = style.box_sizing()
  let use_inherent = input.sizing_mode() == @tree.SizingMode::InherentSize

  let min_w : Double? = if use_inherent {
    resolve_dim_border_box(
      style.min_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let max_w : Double? = if use_inherent {
    resolve_dim_border_box(
      style.max_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let min_h : Double? = if use_inherent {
    resolve_dim_border_box(
      style.min_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }
  let max_h : Double? = if use_inherent {
    resolve_dim_border_box(
      style.max_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }

  let raw_w : Double? = match input.known_width() {
    Some(w) => Some(w)
    None =>
      if use_inherent {
        match
          resolve_dim_border_box(
            style.width(),
            input.parent_width(),
            h_inset,
            box_sizing,
          ) {
          Some(w) => Some(clamp_min_max(w, min_w, max_w))
          None => None
        }
      } else {
        None
      }
  }
  let raw_h : Double? = match input.known_height() {
    Some(h) => Some(h)
    None =>
      if use_inherent {
        match
          resolve_dim_border_box(
            style.height(),
            input.parent_height(),
            v_inset,
            box_sizing,
          ) {
          Some(h) => Some(clamp_min_max(h, min_h, max_h))
          None => None
        }
      } else {
        None
      }
  }
  let (ar_w, ar_h) = apply_aspect_ratio(
    raw_w,
    raw_h,
    style.aspect_ratio(),
    h_inset,
    v_inset,
    box_sizing,
  )
  let definite_w : Double? = match ar_w {
    Some(w) =>
      match input.known_width() {
        Some(_) => Some(w)
        None => Some(clamp_min_max(w, min_w, max_w))
      }
    None => None
  }
  let definite_h : Double? = match ar_h {
    Some(h) =>
      match input.known_height() {
        Some(_) => Some(h)
        None => Some(clamp_min_max(h, min_h, max_h))
      }
    None => None
  }

  // Leaf box fast path (no children)
  if ctx.child_count(node_id) == 0 {
    let outer_w = match definite_w {
      Some(w) => w
      None => max_double(clamp_min_max(h_inset, min_w, max_w), h_inset)
    }
    let outer_h = match definite_h {
      Some(h) => h
      None => max_double(clamp_min_max(v_inset, min_h, max_h), v_inset)
    }
    return @tree.LayoutOutput::new(
      size=@geom.Size::new(outer_w, outer_h),
      content_size=@geom.Size::zero(),
    )
  }

  // Simple vertical block stacking fallback for non-Grid wrapper containers.
  let inner_w : Double? = match definite_w {
    Some(w) => Some(non_negative(w - h_inset))
    None =>
      match input.available_width().into_option() {
        Some(aw) => Some(non_negative(aw - h_inset))
        None => None
      }
  }
  let inner_h : Double? = match definite_h {
    Some(h) => Some(non_negative(h - v_inset))
    None =>
      match input.available_height().into_option() {
        Some(ah) => Some(non_negative(ah - v_inset))
        None => None
      }
  }
  let child_avail_w = match inner_w {
    Some(w) => @style.AvailableSpace::definite(w)
    None => input.available_width()
  }
  let child_avail_h = match inner_h {
    Some(h) => @style.AvailableSpace::definite(h)
    None => input.available_height()
  }
  let gap = resolve_gap(style.row_gap(), inner_h)
  let start_x = brd.left() + pad.left()
  let start_y = brd.top() + pad.top()
  let mut cursor_y = start_y
  let mut content_w = 0.0
  let mut content_h = 0.0
  let mut first_baseline : Double? = None
  let mut visible_idx = 0

  ctx.for_each_child(node_id, fn(cid) {
    let cs = ctx.style(cid).unwrap_or(@style.BoxStyle::default())
    if cs.display() == @style.Display::None {
      return
    }
    if visible_idx > 0 {
      cursor_y = cursor_y + gap
    }
    let child_out = ctx.compute_child(
      cid,
      @tree.LayoutInput::new(
        run_mode=input.run_mode(),
        sizing_mode=@tree.SizingMode::InherentSize,
        parent_width=inner_w,
        parent_height=inner_h,
        available_width=child_avail_w,
        available_height=child_avail_h,
      ),
    )
    if input.run_mode() == @tree.RunMode::PerformLayout {
      ctx.set_child_position(cid, @geom.Point::new(start_x, cursor_y))
    }
    if first_baseline is None {
      if child_out.first_baseline() is Some(cb) {
        first_baseline = Some(cursor_y + cb)
      }
    }
    let cw = child_out.size().width()
    let ch = child_out.size().height()
    content_w = max_double(content_w, cw)
    content_h = max_double(content_h, non_negative(cursor_y - start_y + ch))
    cursor_y = cursor_y + ch
    visible_idx = visible_idx + 1
  })

  let natural_w = max_double(
    clamp_min_max(content_w + h_inset, min_w, max_w),
    h_inset,
  )
  let natural_h = max_double(
    clamp_min_max(content_h + v_inset, min_h, max_h),
    v_inset,
  )
  let outer_w = definite_w.unwrap_or(natural_w)
  let outer_h = definite_h.unwrap_or(natural_h)
  @tree.LayoutOutput::new(
    size=@geom.Size::new(outer_w, outer_h),
    content_size=@geom.Size::new(content_w, content_h),
    first_baseline~,
  )
}

///|
fn col_initial_available(
  definite_inner : Double?,
  max_outer : Double?,
  avail : @style.AvailableSpace,
  inset : Double,
) -> @style.AvailableSpace {
  match definite_inner {
    Some(inner) => @style.AvailableSpace::definite(inner)
    None =>
      match avail {
        @style.AvailableSpace::MinContent =>
          @style.AvailableSpace::min_content()
        // Do NOT convert MaxContent + max_outer into Definite(max_outer);
        // intrinsic sizing must run under MaxContent first, then clamp and
        // re-solve only if the intrinsic total exceeds max_outer.
        @style.AvailableSpace::MaxContent =>
          @style.AvailableSpace::max_content()
        @style.AvailableSpace::Definite(aw) => {
          let capped = match max_outer {
            Some(mw) => min_double(aw, mw)
            None => aw
          }
          @style.AvailableSpace::definite(non_negative(capped - inset))
        }
      }
  }
}

///|
/// For the block (row) axis, an indefinite container height (`definite_inner ==
/// None`) has indefinite free space per W3C CSS Grid §11.2 even when the outer
/// viewport passes `AvailableSpace::Definite(vh)`.
fn row_initial_available(
  definite_inner : Double?,
  avail : @style.AvailableSpace,
) -> @style.AvailableSpace {
  match definite_inner {
    Some(inner) => @style.AvailableSpace::definite(inner)
    None =>
      match avail {
        @style.AvailableSpace::MinContent =>
          @style.AvailableSpace::min_content()
        @style.AvailableSpace::MaxContent
        | @style.AvailableSpace::Definite(_) =>
          @style.AvailableSpace::max_content()
      }
  }
}

///|
/// Computes W3C CSS Grid Layout Level 1 for container `node_id` using `ctx`
/// and `input` (D-01..D-06).
///
/// Exported directly so root/mixed dispatchers (e.g., Flexbox <-> Grid) can
/// invoke the grid algorithm without wrapper allocations.
pub fn compute_grid_layout(
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  input : @tree.LayoutInput,
) -> @tree.LayoutOutput {
  let style = ctx.style(node_id).unwrap_or(@style.BoxStyle::default())
  if style.display() == @style.Display::None {
    return @tree.LayoutOutput::zero()
  }

  let pct_w = input.parent_width().unwrap_or(0.0)
  let pad = resolve_lp_edges(style.padding(), pct_w)
  let brd = resolve_lp_edges(style.border(), pct_w)
  if input.run_mode() == @tree.RunMode::PerformLayout {
    ctx.set_node_edges(node_id, padding=pad, border=brd)
  }
  let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
  let v_inset = pad.vertical_sum() + brd.vertical_sum()
  let start_x = brd.left() + pad.left()
  let start_y = brd.top() + pad.top()
  let box_sizing = style.box_sizing()
  let use_inherent = input.sizing_mode() == @tree.SizingMode::InherentSize

  let min_w : Double? = if use_inherent {
    resolve_dim_border_box(
      style.min_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let max_w : Double? = if use_inherent {
    resolve_dim_border_box(
      style.max_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let min_h : Double? = if use_inherent {
    resolve_dim_border_box(
      style.min_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }
  let max_h : Double? = if use_inherent {
    resolve_dim_border_box(
      style.max_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }

  let raw_w : Double? = match input.known_width() {
    Some(w) => Some(w)
    None =>
      if use_inherent {
        match
          resolve_dim_border_box(
            style.width(),
            input.parent_width(),
            h_inset,
            box_sizing,
          ) {
          Some(w) => Some(clamp_min_max(w, min_w, max_w))
          None => None
        }
      } else {
        None
      }
  }
  let raw_h : Double? = match input.known_height() {
    Some(h) => Some(h)
    None =>
      if use_inherent {
        match
          resolve_dim_border_box(
            style.height(),
            input.parent_height(),
            v_inset,
            box_sizing,
          ) {
          Some(h) => Some(clamp_min_max(h, min_h, max_h))
          None => None
        }
      } else {
        None
      }
  }
  let (ar_w, ar_h) = apply_aspect_ratio(
    raw_w,
    raw_h,
    style.aspect_ratio(),
    h_inset,
    v_inset,
    box_sizing,
  )
  let definite_outer_w : Double? = match ar_w {
    Some(w) =>
      match input.known_width() {
        Some(_) => Some(w)
        None => Some(clamp_min_max(w, min_w, max_w))
      }
    None => None
  }
  let definite_outer_h : Double? = match ar_h {
    Some(h) =>
      match input.known_height() {
        Some(_) => Some(h)
        None => Some(clamp_min_max(h, min_h, max_h))
      }
    None => None
  }

  let inner_w : Double? = match definite_outer_w {
    Some(w) => Some(non_negative(w - h_inset))
    None => None
  }
  let inner_h : Double? = match definite_outer_h {
    Some(h) => Some(non_negative(h - v_inset))
    None => None
  }

  let avail_inner_w = col_initial_available(
    inner_w,
    max_w,
    input.available_width(),
    h_inset,
  )
  let avail_inner_h = row_initial_available(inner_h, input.available_height())

  // 1. W3C §7–§8 Topology and auto-placement
  let placed = place_grid_items(ctx, node_id, style)
  let container_align_items = style.align_items()

  // 2. Column track sizing (W3C §11)
  let mut col_gap = resolve_gap(style.column_gap(), inner_w)
  size_axis_tracks(
    ctx,
    placed.col_tracks,
    placed.in_flow_items,
    true,
    col_gap,
    inner_w,
    inner_h,
    avail_inner_w,
    false,
    None,
    container_align_items,
  )

  let mut raw_cols_total = total_tracks_size(placed.col_tracks, col_gap)
  // Single bounded re-resolve when width was indefinite and either:
  // (a) percent column tracks or percent column_gap exist (D-04), or
  // (b) container min_width/max_width clamped the derived width away from
  //     raw_cols_total with flexible or growable tracks present (D-04).
  if inner_w is None {
    let clamped_outer_w = max_double(
      clamp_min_max(raw_cols_total + h_inset, min_w, max_w),
      h_inset,
    )
    let clamped_inner_w = non_negative(clamped_outer_w - h_inset)
    let need_pct = has_percent_tracks(placed.col_tracks) ||
      is_percent_lp(style.column_gap())
    let clamped_changed = abs_double(clamped_inner_w - raw_cols_total) > 1.0e-6
    let need_clamp = clamped_changed &&
      (
        has_flex_tracks(placed.col_tracks) ||
        has_growable_tracks(placed.col_tracks)
      )
    if need_pct || need_clamp {
      let resolve_inner_w : Double? = if need_pct {
        col_gap = resolve_gap(style.column_gap(), Some(clamped_inner_w))
        Some(clamped_inner_w)
      } else {
        None
      }
      size_axis_tracks(
        ctx,
        placed.col_tracks,
        placed.in_flow_items,
        true,
        col_gap,
        resolve_inner_w,
        inner_h,
        @style.AvailableSpace::definite(clamped_inner_w),
        false,
        None,
        container_align_items,
      )
      raw_cols_total = total_tracks_size(placed.col_tracks, col_gap)
    }
  }

  let outer_w = match definite_outer_w {
    Some(w) => w
    None =>
      max_double(clamp_min_max(raw_cols_total + h_inset, min_w, max_w), h_inset)
  }
  let final_inner_w = non_negative(outer_w - h_inset)

  // Distribute column tracks to determine merged column area widths for row sizing.
  let col_free = final_inner_w - raw_cols_total
  let (col_init_off, col_extra_gap) = justify_distribution(
    style.justify_content(),
    placed.col_tracks.length(),
    col_free,
  )
  assign_track_positions(
    placed.col_tracks,
    col_gap,
    start_x,
    col_init_off,
    col_extra_gap,
  )
  prepare_item_column_targets(placed.col_tracks, placed.in_flow_items, start_x)

  // 3. Row track sizing (W3C §11) using resolved column widths
  let allow_row_stretch = style.align_content() == @style.AlignContent::Stretch
  let mut row_gap = resolve_gap(style.row_gap(), inner_h)
  size_axis_tracks(
    ctx,
    placed.row_tracks,
    placed.in_flow_items,
    false,
    row_gap,
    Some(final_inner_w),
    inner_h,
    avail_inner_h,
    allow_row_stretch,
    inner_h,
    container_align_items,
  )

  let mut raw_rows_total = total_tracks_size(placed.row_tracks, row_gap)
  // Single bounded re-resolve when height was indefinite and either:
  // (a) percent row tracks or percent row_gap exist (D-04), or
  // (b) container min_height/max_height clamped the derived height away from
  //     raw_rows_total with flexible, growable, or stretchable Auto tracks.
  if inner_h is None {
    let clamped_outer_h = max_double(
      clamp_min_max(raw_rows_total + v_inset, min_h, max_h),
      v_inset,
    )
    let clamped_inner_h = non_negative(clamped_outer_h - v_inset)
    let need_pct = has_percent_tracks(placed.row_tracks) ||
      is_percent_lp(style.row_gap())
    let clamped_changed = abs_double(clamped_inner_h - raw_rows_total) > 1.0e-6
    let need_clamp = clamped_changed &&
      (
        has_flex_tracks(placed.row_tracks) ||
        has_growable_tracks(placed.row_tracks) ||
        (
          allow_row_stretch &&
          has_stretchable_auto_tracks(placed.row_tracks, false)
        )
      )
    if need_pct || need_clamp {
      let resolve_inner_h : Double? = if need_pct {
        row_gap = resolve_gap(style.row_gap(), Some(clamped_inner_h))
        Some(clamped_inner_h)
      } else {
        None
      }
      let row_stretch_target : Double? = if clamped_changed {
        Some(clamped_inner_h)
      } else {
        None
      }
      size_axis_tracks(
        ctx,
        placed.row_tracks,
        placed.in_flow_items,
        false,
        row_gap,
        Some(final_inner_w),
        resolve_inner_h,
        @style.AvailableSpace::definite(clamped_inner_h),
        allow_row_stretch,
        row_stretch_target,
        container_align_items,
      )
      raw_rows_total = total_tracks_size(placed.row_tracks, row_gap)
    }
  }

  let outer_h = match definite_outer_h {
    Some(h) => h
    None =>
      max_double(clamp_min_max(raw_rows_total + v_inset, min_h, max_h), v_inset)
  }
  let final_inner_h = non_negative(outer_h - v_inset)

  // Distribute row tracks across final_inner_h.
  let row_free = final_inner_h - raw_rows_total
  let (row_init_off, row_extra_gap) = align_content_distribution(
    style.align_content(),
    placed.row_tracks.length(),
    row_free,
  )
  assign_track_positions(
    placed.row_tracks,
    row_gap,
    start_y,
    row_init_off,
    row_extra_gap,
  )

  // 4. Final item sizing, alignment, baseline & content_size
  let summary = layout_and_align_in_flow_items(
    ctx,
    style,
    placed,
    input.run_mode(),
    start_x,
    start_y,
  )

  // 5. Out-of-flow Position::Absolute items (W3C §9.1)
  let (final_content_w, final_content_h) = layout_absolute_items(
    ctx,
    style,
    placed,
    input.run_mode(),
    brd,
    outer_w,
    outer_h,
    start_x,
    start_y,
    summary.content_w,
    summary.content_h,
  )

  @tree.LayoutOutput::new(
    size=@geom.Size::new(outer_w, outer_h),
    content_size=@geom.Size::new(final_content_w, final_content_h),
    first_baseline=summary.first_baseline,
  )
}

///|
/// Solves container `node_id` using CSS Grid for `Display::Grid`, zero output
/// for `Display::None`, and standard box-model sizing for non-Grid nodes.
pub fn GridSolver::compute_container(
  _self : GridSolver,
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  input : @tree.LayoutInput,
) -> @tree.LayoutOutput {
  let style = ctx.style(node_id).unwrap_or(@style.BoxStyle::default())
  match style.display() {
    @style.Display::None => @tree.LayoutOutput::zero()
    @style.Display::Grid => compute_grid_layout(ctx, node_id, input)
    @style.Display::Flex | @style.Display::Block =>
      compute_non_grid_box(ctx, node_id, style, input)
  }
}

///|
pub impl @tree.ChildSolver for GridSolver with fn compute_container(
  self,
  ctx,
  node_id,
  input,
) {
  self.compute_container(ctx, node_id, input)
}
