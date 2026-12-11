///|
/// Resolves a CSS Grid track gap against an optional definite container inner
/// dimension. Indefinite percentage gaps evaluate to `0.0` until re-resolved.
fn resolve_gap(gap : @style.LengthPercentage, inner_size : Double?) -> Double {
  match gap {
    @style.LengthPercentage::Px(v) => non_negative(v)
    @style.LengthPercentage::Percent(p) =>
      match inner_size {
        Some(s) => non_negative(p * s)
        None => 0.0
      }
  }
}

///|
fn is_percent_min(min_fn : @style.GridMinTrack) -> Bool {
  match min_fn {
    @style.GridMinTrack::Percent(_) => true
    _ => false
  }
}

///|
fn is_percent_max(max_fn : @style.GridMaxTrack) -> Bool {
  match max_fn {
    @style.GridMaxTrack::Percent(_) => true
    _ => false
  }
}

///|
fn has_percent_tracks(tracks : Array[GridTrack]) -> Bool {
  for t in tracks {
    if is_percent_min(t.min_fn) || is_percent_max(t.max_fn) {
      return true
    }
  }
  false
}

///|
fn has_flex_tracks(tracks : Array[GridTrack]) -> Bool {
  for t in tracks {
    if track_flex_factor(t.max_fn) is Some(_) {
      return true
    }
  }
  false
}

///|
fn has_growable_tracks(tracks : Array[GridTrack]) -> Bool {
  for t in tracks {
    match t.growth_limit {
      Some(lim) if lim > t.base_size + 1.0e-9 => return true
      _ => ()
    }
    if !(t.min_fn is @style.GridMinTrack::Px(_)) ||
      !(t.max_fn is @style.GridMaxTrack::Px(_)) {
      match (t.min_fn, t.max_fn) {
        (@style.GridMinTrack::Px(a), @style.GridMaxTrack::Px(b)) if b <= a => ()
        (@style.GridMinTrack::MinContent, @style.GridMaxTrack::MinContent)
        | (@style.GridMinTrack::MaxContent, @style.GridMaxTrack::MaxContent) =>
          ()
        _ => return true
      }
    }
  }
  false
}

///|
fn has_stretchable_auto_tracks(
  tracks : Array[GridTrack],
  has_inner : Bool,
) -> Bool {
  for t in tracks {
    if track_has_auto_max(t.max_fn, has_inner) {
      return true
    }
  }
  false
}

///|
fn is_percent_lp(lp : @style.LengthPercentage) -> Bool {
  match lp {
    @style.LengthPercentage::Percent(_) => true
    @style.LengthPercentage::Px(_) => false
  }
}

///|
fn track_flex_factor(max_fn : @style.GridMaxTrack) -> Double? {
  match max_fn {
    @style.GridMaxTrack::Fr(f) => Some(f)
    _ => None
  }
}

///|
fn track_has_intrinsic_min(
  min_fn : @style.GridMinTrack,
  has_inner : Bool,
) -> Bool {
  match min_fn {
    @style.GridMinTrack::Auto
    | @style.GridMinTrack::MinContent
    | @style.GridMinTrack::MaxContent => true
    @style.GridMinTrack::Percent(_) => !has_inner
    @style.GridMinTrack::Px(_) => false
  }
}

///|
fn track_has_min_or_max_content_min(min_fn : @style.GridMinTrack) -> Bool {
  match min_fn {
    @style.GridMinTrack::MinContent | @style.GridMinTrack::MaxContent => true
    _ => false
  }
}

///|
fn track_has_max_content_min(min_fn : @style.GridMinTrack) -> Bool {
  match min_fn {
    @style.GridMinTrack::MaxContent => true
    _ => false
  }
}

///|
fn track_has_auto_min(min_fn : @style.GridMinTrack, has_inner : Bool) -> Bool {
  match min_fn {
    @style.GridMinTrack::Auto => true
    @style.GridMinTrack::Percent(_) => !has_inner
    _ => false
  }
}

///|
fn track_has_intrinsic_max(
  max_fn : @style.GridMaxTrack,
  has_inner : Bool,
) -> Bool {
  match max_fn {
    @style.GridMaxTrack::Auto
    | @style.GridMaxTrack::MinContent
    | @style.GridMaxTrack::MaxContent => true
    @style.GridMaxTrack::Percent(_) => !has_inner
    @style.GridMaxTrack::Px(_) | @style.GridMaxTrack::Fr(_) => false
  }
}

///|
fn track_has_max_content_max(
  max_fn : @style.GridMaxTrack,
  has_inner : Bool,
) -> Bool {
  match max_fn {
    @style.GridMaxTrack::Auto | @style.GridMaxTrack::MaxContent => true
    @style.GridMaxTrack::Percent(_) => !has_inner
    _ => false
  }
}

///|
fn track_has_auto_max(max_fn : @style.GridMaxTrack, has_inner : Bool) -> Bool {
  match max_fn {
    @style.GridMaxTrack::Auto => true
    @style.GridMaxTrack::Percent(_) => !has_inner
    _ => false
  }
}

///|
/// Total length spanned by `tracks` including inter-track `gap`.
fn total_tracks_size(tracks : Array[GridTrack], gap : Double) -> Double {
  let n = tracks.length()
  if n == 0 {
    return 0.0
  }
  let mut sum = 0.0
  for t in tracks {
    sum = sum + t.base_size
  }
  sum + gap * (n - 1).to_double()
}

///|
/// W3C CSS Grid §11.4: Initialize `base_size` and `growth_limit` for each track.
fn initialize_tracks(tracks : Array[GridTrack], inner_size : Double?) -> Unit {
  for t in tracks {
    let base : Double = match t.min_fn {
      @style.GridMinTrack::Px(v) => non_negative(v)
      @style.GridMinTrack::Percent(p) =>
        match inner_size {
          Some(s) => non_negative(p * s)
          None => 0.0
        }
      @style.GridMinTrack::Auto
      | @style.GridMinTrack::MinContent
      | @style.GridMinTrack::MaxContent => 0.0
    }
    let limit : Double? = match t.max_fn {
      @style.GridMaxTrack::Px(v) => Some(max_double(non_negative(v), base))
      @style.GridMaxTrack::Percent(p) =>
        match inner_size {
          Some(s) => Some(max_double(non_negative(p * s), base))
          None => None
        }
      @style.GridMaxTrack::Auto
      | @style.GridMaxTrack::MinContent
      | @style.GridMaxTrack::MaxContent
      | @style.GridMaxTrack::Fr(_) => None
    }
    t.base_size = base
    t.growth_limit = limit
    t.planned_increase = 0.0
    t.frozen = false
  }
}

///|
/// Contributions of a grid item along one axis for W3C §11.5 intrinsic sizing.
priv struct ItemContributions {
  min_contrib : Double
  min_content_contrib : Double
  max_content_contrib : Double
  /// Outer margin-top + first_baseline for row-axis Baseline-aligned items.
  baseline_ascent : Double?
}

///|
/// Computes a grid item's `(min, min-content, max-content)` contributions along
/// either the column axis (`is_col == true`) or row axis (`is_col == false`).
fn measure_item_contributions(
  ctx : @tree.LayoutContext,
  item : GridItem,
  is_col : Bool,
  inner_w : Double?,
  inner_h : Double?,
  need_min : Bool,
  need_max : Bool,
  container_align_items : @style.AlignItems,
) -> ItemContributions {
  let style = item.style
  let margin = style.margin()
  let pct_w = if is_col { inner_w } else { Some(item.col_area_w) }
  let (ml, _) = resolve_margin_side(margin.left, pct_w)
  let (mr, _) = resolve_margin_side(margin.right, pct_w)
  let (mt, mt_auto) = resolve_margin_side(margin.top, pct_w)
  let (mb, mb_auto) = resolve_margin_side(margin.bottom, pct_w)
  let h_margin = ml + mr
  let v_margin = mt + mb

  let pad_base = pct_w.unwrap_or(0.0)
  let pad = resolve_lp_edges(style.padding(), pad_base)
  let brd = resolve_lp_edges(style.border(), pad_base)
  let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
  let v_inset = pad.vertical_sum() + brd.vertical_sum()
  let box_sizing = style.box_sizing()

  if is_col {
    // Only non-percentage dimensions are definite during intrinsic column sizing
    // because percentage item sizes resolve relative to the grid area, which is
    // unknown during column track sizing.
    let min_w = resolve_dim_border_box(
      style.min_width(),
      None,
      h_inset,
      box_sizing,
    )
    let max_w = resolve_dim_border_box(
      style.max_width(),
      None,
      h_inset,
      box_sizing,
    )
    let min_h = resolve_dim_border_box(
      style.min_height(),
      inner_h,
      v_inset,
      box_sizing,
    )
    let max_h = resolve_dim_border_box(
      style.max_height(),
      inner_h,
      v_inset,
      box_sizing,
    )
    let explicit_w : Double? = match
      resolve_dim_border_box(style.width(), None, h_inset, box_sizing) {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None => None
    }
    let explicit_h : Double? = match
      resolve_dim_border_box(style.height(), inner_h, v_inset, box_sizing) {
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
    let resolved_w = match ar_w {
      Some(w) => Some(clamp_min_max(w, min_w, max_w))
      None => None
    }

    let (mc_w, xc_w) = match resolved_w {
      Some(w) => (w, w)
      None => {
        let avail_h = match inner_h {
          Some(h) => @style.AvailableSpace::definite(h)
          None => @style.AvailableSpace::max_content()
        }
        let mc = if need_min {
          let min_out = ctx.compute_child(
            item.node_id,
            @tree.LayoutInput::new(
              run_mode=@tree.RunMode::ComputeSize,
              sizing_mode=@tree.SizingMode::InherentSize,
              known_width=None,
              known_height=explicit_h,
              parent_width=None,
              parent_height=inner_h,
              available_width=@style.AvailableSpace::min_content(),
              available_height=avail_h,
            ),
          )
          clamp_min_max(min_out.size().width(), min_w, max_w)
        } else {
          0.0
        }
        let xc = if need_max {
          let max_out = ctx.compute_child(
            item.node_id,
            @tree.LayoutInput::new(
              run_mode=@tree.RunMode::ComputeSize,
              sizing_mode=@tree.SizingMode::InherentSize,
              known_width=None,
              known_height=explicit_h,
              parent_width=None,
              parent_height=inner_h,
              available_width=@style.AvailableSpace::max_content(),
              available_height=avail_h,
            ),
          )
          clamp_min_max(max_out.size().width(), min_w, max_w)
        } else {
          mc
        }
        (mc, xc)
      }
    }

    // CSS Grid §6.6: automatic minimum size is 0 when overflow != Visible
    // unless an explicit min-width is specified.
    let overflow_x = style.overflow().x
    let auto_min = if overflow_x == @style.Overflow::Visible {
      match resolved_w {
        Some(w) => w
        None => mc_w
      }
    } else {
      min_w.unwrap_or(0.0)
    }
    let eff_min = clamp_min_max(auto_min, min_w, max_w)
    {
      min_contrib: non_negative(eff_min + h_margin),
      min_content_contrib: non_negative(mc_w + h_margin),
      max_content_contrib: non_negative(xc_w + h_margin),
      baseline_ascent: None,
    }
  } else {
    // Row axis: column area width and target width are already known!
    let area_w = item.col_area_w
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
    let explicit_h : Double? = match
      resolve_dim_border_box(style.height(), None, v_inset, box_sizing) {
      Some(h) => Some(clamp_min_max(h, min_h, max_h))
      None => None
    }
    let (_, ar_h) = apply_aspect_ratio(
      item.col_target_w,
      explicit_h,
      style.aspect_ratio(),
      h_inset,
      v_inset,
      box_sizing,
    )
    let resolved_h = match ar_h {
      Some(h) => Some(clamp_min_max(h, min_h, max_h))
      None => None
    }

    let avail_w_for_child = match item.col_target_w {
      Some(tw) => @style.AvailableSpace::definite(tw)
      None => @style.AvailableSpace::definite(non_negative(area_w - h_margin))
    }

    let align = style.align_self().resolve(container_align_items)
    let is_baseline_item = align == @style.AlignItems::Baseline &&
      !mt_auto &&
      !mb_auto

    let (measured_h, child_baseline) : (Double, Double?) = match resolved_h {
      Some(h) =>
        if is_baseline_item &&
          (ctx.is_text_node(item.node_id) || ctx.child_count(item.node_id) > 0) {
          let out = ctx.compute_child(
            item.node_id,
            @tree.LayoutInput::new(
              run_mode=@tree.RunMode::ComputeSize,
              sizing_mode=@tree.SizingMode::InherentSize,
              known_width=item.col_target_w,
              known_height=Some(h),
              parent_width=Some(area_w),
              parent_height=None,
              available_width=avail_w_for_child,
              available_height=@style.AvailableSpace::definite(h),
            ),
          )
          (h, out.first_baseline())
        } else {
          (h, None)
        }
      None => {
        // Use AvailableSpace::MaxContent on height so MeasureCache entries
        // are reused during PerformLayout (D-04).
        let out = ctx.compute_child(
          item.node_id,
          @tree.LayoutInput::new(
            run_mode=@tree.RunMode::ComputeSize,
            sizing_mode=@tree.SizingMode::InherentSize,
            known_width=item.col_target_w,
            known_height=None,
            parent_width=Some(area_w),
            parent_height=None,
            available_width=avail_w_for_child,
            available_height=@style.AvailableSpace::max_content(),
          ),
        )
        (clamp_min_max(out.size().height(), min_h, max_h), out.first_baseline())
      }
    }

    let baseline_ascent : Double? = if is_baseline_item {
      let b = child_baseline.unwrap_or(measured_h)
      Some(mt + b)
    } else {
      None
    }

    let overflow_y = style.overflow().y
    let auto_min = if overflow_y == @style.Overflow::Visible {
      measured_h
    } else {
      min_h.unwrap_or(0.0)
    }
    let eff_min = clamp_min_max(auto_min, min_h, max_h)
    {
      min_contrib: non_negative(eff_min + v_margin),
      min_content_contrib: non_negative(measured_h + v_margin),
      max_content_contrib: non_negative(measured_h + v_margin),
      baseline_ascent,
    }
  }
}

///|
/// Distributes `extra_space` fairly across `affected_indices` in `tracks` per
/// W3C §11.5.1, accumulating `planned_increase = max(...)` without breaching
/// finite `growth_limit` when `for_base_size` is true (unless `beyond_limit`
/// tracks are allowed).
fn distribute_extra_space_to_tracks(
  tracks : Array[GridTrack],
  affected : Array[Int32],
  extra_space : Double,
  for_base_size : Bool,
  beyond_limit_indices : Array[Int32],
) -> Unit {
  if extra_space <= 0.0 || affected.is_empty() {
    return
  }
  let n = affected.length()
  let item_incurred = Array::make(n, 0.0)
  let frozen = Array::make(n, false)
  let mut remaining = extra_space
  let mut unfrozen_count = n

  // Phase 1: Distribute up to finite growth_limit (when growing base_size).
  while remaining > 1.0e-9 && unfrozen_count > 0 {
    let share = remaining / unfrozen_count.to_double()
    let mut froze_any = false
    for k = 0; k < n; k = k + 1 {
      if frozen[k] {
        continue
      }
      let ti = affected[k]
      let tr = tracks[ti]
      if for_base_size {
        match tr.growth_limit {
          Some(lim) => {
            let cap = non_negative(lim - tr.base_size)
            if item_incurred[k] + share >= cap {
              let delta = non_negative(cap - item_incurred[k])
              item_incurred[k] = cap
              remaining = non_negative(remaining - delta)
              frozen[k] = true
              unfrozen_count = unfrozen_count - 1
              froze_any = true
            }
          }
          None => ()
        }
      }
    }
    if !froze_any {
      for k = 0; k < n; k = k + 1 {
        if !frozen[k] {
          item_incurred[k] = item_incurred[k] + share
        }
      }
      remaining = 0.0
      break
    }
  }

  // Phase 2: If extra space still remains after hitting finite limits,
  // distribute across `beyond_limit_indices` (per W3C §11.5.1).
  if remaining > 1.0e-9 && !beyond_limit_indices.is_empty() {
    let share = remaining / beyond_limit_indices.length().to_double()
    for ti in beyond_limit_indices {
      let tr = tracks[ti]
      // Combine with any incurred amount from phase 1 if `ti` was in `affected`.
      let mut found = false
      for k = 0; k < n; k = k + 1 {
        if affected[k] == ti {
          item_incurred[k] = item_incurred[k] + share
          found = true
          break
        }
      }
      if !found {
        tr.planned_increase = max_double(tr.planned_increase, share)
      }
    }
  }

  for k = 0; k < n; k = k + 1 {
    let ti = affected[k]
    let tr = tracks[ti]
    tr.planned_increase = max_double(tr.planned_increase, item_incurred[k])
  }
}

///|
/// Distributes `extra_space` across flexible tracks in proportion to their
/// `fr` factors per W3C CSS Grid §11.5 Step 4 (falling back to equal split
/// when all spanned flexible tracks have `0fr`).
fn distribute_extra_space_to_flex_tracks(
  tracks : Array[GridTrack],
  affected : Array[Int32],
  extra_space : Double,
) -> Unit {
  if extra_space <= 0.0 || affected.is_empty() {
    return
  }
  let mut sum_fr = 0.0
  for ti in affected {
    sum_fr = sum_fr + track_flex_factor(tracks[ti].max_fn).unwrap_or(0.0)
  }
  if sum_fr > 0.0 {
    for ti in affected {
      let f = track_flex_factor(tracks[ti].max_fn).unwrap_or(0.0)
      let share = extra_space * (f / sum_fr)
      tracks[ti].planned_increase = max_double(
        tracks[ti].planned_increase,
        share,
      )
    }
  } else {
    let share = extra_space / affected.length().to_double()
    for ti in affected {
      tracks[ti].planned_increase = max_double(
        tracks[ti].planned_increase,
        share,
      )
    }
  }
}

///|
fn apply_planned_to_base(tracks : Array[GridTrack]) -> Unit {
  for t in tracks {
    if t.planned_increase > 0.0 {
      t.base_size = t.base_size + t.planned_increase
      t.planned_increase = 0.0
    }
  }
}

///|
fn apply_planned_to_growth(tracks : Array[GridTrack]) -> Unit {
  for t in tracks {
    if t.planned_increase > 0.0 {
      match t.growth_limit {
        Some(lim) => t.growth_limit = Some(lim + t.planned_increase)
        None => t.growth_limit = Some(t.base_size + t.planned_increase)
      }
      t.planned_increase = 0.0
    }
  }
}

///|
fn clamp_growth_limits_to_base(tracks : Array[GridTrack]) -> Unit {
  for t in tracks {
    match t.growth_limit {
      Some(lim) if lim < t.base_size => t.growth_limit = Some(t.base_size)
      _ => ()
    }
  }
}

///|
fn span_crosses_flex(
  tracks : Array[GridTrack],
  start : Int32,
  end : Int32,
) -> Bool {
  for i = start; i < end; i = i + 1 {
    if track_flex_factor(tracks[i].max_fn) is Some(_) {
      return true
    }
  }
  false
}

///|
fn spanned_base_sum(
  tracks : Array[GridTrack],
  start : Int32,
  end : Int32,
  gap : Double,
) -> Double {
  let mut sum = 0.0
  for i = start; i < end; i = i + 1 {
    sum = sum + tracks[i].base_size
  }
  if end - start > 1 {
    sum = sum + gap * (end - start - 1).to_double()
  }
  sum
}

///|
fn spanned_growth_sum(
  tracks : Array[GridTrack],
  start : Int32,
  end : Int32,
  gap : Double,
) -> Double {
  let mut sum = 0.0
  for i = start; i < end; i = i + 1 {
    let eff = match tracks[i].growth_limit {
      Some(lim) => lim
      None => tracks[i].base_size
    }
    sum = sum + eff
  }
  if end - start > 1 {
    sum = sum + gap * (end - start - 1).to_double()
  }
  sum
}

///|
/// Determines whether an item spanning `[start, end)` needs `(min, max)`
/// intrinsic measurements on this axis, avoiding unnecessary `MeasureCache`
/// probes (e.g., skipping `MaxContent` probe on `Definite` `1fr` columns).
fn item_axis_measure_needs(
  tracks : Array[GridTrack],
  start : Int32,
  end : Int32,
  has_inner : Bool,
  avail : @style.AvailableSpace,
) -> (Bool, Bool) {
  let is_max_content = avail is @style.AvailableSpace::MaxContent
  let hi = min_int(end, tracks.length())
  let lo = max_int(start, 0)
  let mut need_min = false
  let mut need_max = false
  for ti = lo; ti < hi; ti = ti + 1 {
    let tr = tracks[ti]
    if track_has_intrinsic_min(tr.min_fn, has_inner) ||
      tr.max_fn is @style.GridMaxTrack::MinContent {
      need_min = true
    }
    if track_has_max_content_min(tr.min_fn) ||
      track_has_max_content_max(tr.max_fn, has_inner) ||
      (is_max_content && track_flex_factor(tr.max_fn) is Some(_)) {
      need_max = true
    }
  }
  (need_min, need_max)
}

///|
/// W3C CSS Grid §11.5: Resolve intrinsic track sizes for `tracks`.
fn resolve_intrinsic_track_sizes(
  ctx : @tree.LayoutContext,
  tracks : Array[GridTrack],
  items : Array[GridItem],
  is_col : Bool,
  gap : Double,
  inner_w : Double?,
  inner_h : Double?,
  avail : @style.AvailableSpace,
  container_align_items : @style.AlignItems,
) -> Array[ItemContributions] {
  let has_inner = if is_col { inner_w is Some(_) } else { inner_h is Some(_) }
  let row_needs_baseline_group = if !is_col {
    let flags = Array::make(tracks.length(), false)
    for item in items {
      let (nmin, nmax) = item_axis_measure_needs(
        tracks,
        item.row_start,
        item.row_end,
        has_inner,
        avail,
      )
      if (nmin || nmax) &&
        item.row_start >= 0 &&
        item.row_start < flags.length() {
        flags[item.row_start] = true
      }
    }
    flags
  } else {
    []
  }
  let contribs : Array[ItemContributions] = Array(capacity=items.length())
  let mut max_span = 1
  for item in items {
    let (s, e) = if is_col {
      (item.col_start, item.col_end)
    } else {
      (item.row_start, item.row_end)
    }
    let span = e - s
    if span > max_span {
      max_span = span
    }
    let (need_min, need_max) = item_axis_measure_needs(
      tracks, s, e, has_inner, avail,
    )
    let force_row_baseline = !is_col &&
      s >= 0 &&
      s < row_needs_baseline_group.length() &&
      row_needs_baseline_group[s] &&
      item.style.align_self().resolve(container_align_items) ==
      @style.AlignItems::Baseline
    if need_min || need_max || force_row_baseline {
      contribs.push(
        measure_item_contributions(
          ctx, item, is_col, inner_w, inner_h, need_min, need_max, container_align_items,
        ),
      )
    } else {
      contribs.push({
        min_contrib: 0.0,
        min_content_contrib: 0.0,
        max_content_contrib: 0.0,
        baseline_ascent: None,
      })
    }
  }

  // Row-axis Baseline shim aggregation (D-05): add (row_max_ascent[r] - ascent_i)
  // to each baseline-aligned item's height contributions so the row track
  // accommodates `row_max_ascent[r] + row_max_descent[r]` without overflow.
  if !is_col && !tracks.is_empty() {
    let row_max_ascent = Array::make(tracks.length(), 0.0)
    let row_has_baseline = Array::make(tracks.length(), false)
    for idx = 0; idx < items.length(); idx = idx + 1 {
      let r = items[idx].row_start
      if r >= 0 && r < tracks.length() {
        if contribs[idx].baseline_ascent is Some(ascent) {
          if !row_has_baseline[r] || ascent > row_max_ascent[r] {
            row_max_ascent[r] = ascent
            row_has_baseline[r] = true
          }
        }
      }
    }
    for idx = 0; idx < items.length(); idx = idx + 1 {
      let r = items[idx].row_start
      if r >= 0 && r < tracks.length() && row_has_baseline[r] {
        if contribs[idx].baseline_ascent is Some(ascent) {
          let shim = non_negative(row_max_ascent[r] - ascent)
          if shim > 0.0 {
            let c = contribs[idx]
            contribs[idx] = {
              min_contrib: c.min_contrib + shim,
              min_content_contrib: c.min_content_contrib + shim,
              max_content_contrib: c.max_content_contrib + shim,
              baseline_ascent: c.baseline_ascent,
            }
          }
        }
      }
    }
  }

  // 1. Span == 1 items
  for idx = 0; idx < items.length(); idx = idx + 1 {
    let item = items[idx]
    let (s, e) = if is_col {
      (item.col_start, item.col_end)
    } else {
      (item.row_start, item.row_end)
    }
    if e - s != 1 || s < 0 || s >= tracks.length() {
      continue
    }
    let tr = tracks[s]
    let c = contribs[idx]
    // Min sizing function -> base_size
    if track_has_auto_min(tr.min_fn, has_inner) {
      tr.base_size = max_double(tr.base_size, c.min_contrib)
    } else if tr.min_fn is @style.GridMinTrack::MinContent {
      tr.base_size = max_double(tr.base_size, c.min_content_contrib)
    } else if tr.min_fn is @style.GridMinTrack::MaxContent {
      tr.base_size = max_double(tr.base_size, c.max_content_contrib)
    }
    // Max sizing function -> growth_limit
    if tr.max_fn is @style.GridMaxTrack::MinContent {
      let prev = tr.growth_limit.unwrap_or(0.0)
      tr.growth_limit = Some(max_double(prev, c.min_content_contrib))
    } else if track_has_max_content_max(tr.max_fn, has_inner) {
      let prev = tr.growth_limit.unwrap_or(0.0)
      tr.growth_limit = Some(max_double(prev, c.max_content_contrib))
    }
  }
  clamp_growth_limits_to_base(tracks)

  // 2. Span = 2..max_span ascending for items NOT crossing flexible tracks
  for span = 2; span <= max_span; span = span + 1 {
    // 2a. Minimum contributions -> intrinsic min tracks base_size
    for idx = 0; idx < items.length(); idx = idx + 1 {
      let item = items[idx]
      let (s, e) = if is_col {
        (item.col_start, item.col_end)
      } else {
        (item.row_start, item.row_end)
      }
      if e - s != span || span_crosses_flex(tracks, s, e) {
        continue
      }
      let affected : Array[Int32] = []
      let beyond : Array[Int32] = []
      for ti = s; ti < e; ti = ti + 1 {
        if track_has_intrinsic_min(tracks[ti].min_fn, has_inner) {
          affected.push(ti)
          if track_has_intrinsic_max(tracks[ti].max_fn, has_inner) {
            beyond.push(ti)
          }
        }
      }
      if !affected.is_empty() {
        let extra = non_negative(
          contribs[idx].min_contrib - spanned_base_sum(tracks, s, e, gap),
        )
        distribute_extra_space_to_tracks(
          tracks,
          affected,
          extra,
          true,
          if beyond.is_empty() {
            affected
          } else {
            beyond
          },
        )
      }
    }
    apply_planned_to_base(tracks)

    // 2a-ii. Min-content contributions -> min-content/max-content min tracks base_size
    for idx = 0; idx < items.length(); idx = idx + 1 {
      let item = items[idx]
      let (s, e) = if is_col {
        (item.col_start, item.col_end)
      } else {
        (item.row_start, item.row_end)
      }
      if e - s != span || span_crosses_flex(tracks, s, e) {
        continue
      }
      let affected : Array[Int32] = []
      let beyond : Array[Int32] = []
      for ti = s; ti < e; ti = ti + 1 {
        if track_has_min_or_max_content_min(tracks[ti].min_fn) {
          affected.push(ti)
          if track_has_intrinsic_max(tracks[ti].max_fn, has_inner) {
            beyond.push(ti)
          }
        }
      }
      if !affected.is_empty() {
        let extra = non_negative(
          contribs[idx].min_content_contrib -
          spanned_base_sum(tracks, s, e, gap),
        )
        distribute_extra_space_to_tracks(
          tracks,
          affected,
          extra,
          true,
          if beyond.is_empty() {
            affected
          } else {
            beyond
          },
        )
      }
    }
    apply_planned_to_base(tracks)

    // 2b. Max-content contributions -> max-content min tracks base_size
    for idx = 0; idx < items.length(); idx = idx + 1 {
      let item = items[idx]
      let (s, e) = if is_col {
        (item.col_start, item.col_end)
      } else {
        (item.row_start, item.row_end)
      }
      if e - s != span || span_crosses_flex(tracks, s, e) {
        continue
      }
      let affected : Array[Int32] = []
      let beyond : Array[Int32] = []
      for ti = s; ti < e; ti = ti + 1 {
        if track_has_max_content_min(tracks[ti].min_fn) {
          affected.push(ti)
          if track_has_max_content_max(tracks[ti].max_fn, has_inner) {
            beyond.push(ti)
          }
        }
      }
      if !affected.is_empty() {
        let extra = non_negative(
          contribs[idx].max_content_contrib -
          spanned_base_sum(tracks, s, e, gap),
        )
        distribute_extra_space_to_tracks(
          tracks,
          affected,
          extra,
          true,
          if beyond.is_empty() {
            affected
          } else {
            beyond
          },
        )
      }
    }
    apply_planned_to_base(tracks)
    clamp_growth_limits_to_base(tracks)

    // 2c. Min-content contributions -> intrinsic max tracks growth_limit
    for idx = 0; idx < items.length(); idx = idx + 1 {
      let item = items[idx]
      let (s, e) = if is_col {
        (item.col_start, item.col_end)
      } else {
        (item.row_start, item.row_end)
      }
      if e - s != span || span_crosses_flex(tracks, s, e) {
        continue
      }
      let affected : Array[Int32] = []
      for ti = s; ti < e; ti = ti + 1 {
        if track_has_intrinsic_max(tracks[ti].max_fn, has_inner) {
          affected.push(ti)
        }
      }
      if !affected.is_empty() {
        let extra = non_negative(
          contribs[idx].min_content_contrib -
          spanned_growth_sum(tracks, s, e, gap),
        )
        distribute_extra_space_to_tracks(
          tracks, affected, extra, false, affected,
        )
      }
    }
    apply_planned_to_growth(tracks)

    // 2d. Max-content contributions -> max-content/auto max tracks growth_limit
    for idx = 0; idx < items.length(); idx = idx + 1 {
      let item = items[idx]
      let (s, e) = if is_col {
        (item.col_start, item.col_end)
      } else {
        (item.row_start, item.row_end)
      }
      if e - s != span || span_crosses_flex(tracks, s, e) {
        continue
      }
      let affected : Array[Int32] = []
      for ti = s; ti < e; ti = ti + 1 {
        if track_has_max_content_max(tracks[ti].max_fn, has_inner) {
          affected.push(ti)
        }
      }
      if !affected.is_empty() {
        let extra = non_negative(
          contribs[idx].max_content_contrib -
          spanned_growth_sum(tracks, s, e, gap),
        )
        distribute_extra_space_to_tracks(
          tracks, affected, extra, false, affected,
        )
      }
    }
    apply_planned_to_growth(tracks)
  }

  // 3. W3C §11.5 Step 4: Items spanning flexible tracks distribute space ONLY
  // to spanned flexible tracks in proportion to their flex factors.
  // 3a. Minimum contributions -> intrinsic min flexible tracks
  for idx = 0; idx < items.length(); idx = idx + 1 {
    let item = items[idx]
    let (s, e) = if is_col {
      (item.col_start, item.col_end)
    } else {
      (item.row_start, item.row_end)
    }
    if e - s < 2 || !span_crosses_flex(tracks, s, e) {
      continue
    }
    let affected : Array[Int32] = []
    for ti = s; ti < e; ti = ti + 1 {
      if track_has_intrinsic_min(tracks[ti].min_fn, has_inner) &&
        track_flex_factor(tracks[ti].max_fn) is Some(_) {
        affected.push(ti)
      }
    }
    if !affected.is_empty() {
      let extra = non_negative(
        contribs[idx].min_contrib - spanned_base_sum(tracks, s, e, gap),
      )
      distribute_extra_space_to_flex_tracks(tracks, affected, extra)
    }
  }
  apply_planned_to_base(tracks)

  // 3b. Min-content contributions -> min-content/max-content min flexible tracks
  for idx = 0; idx < items.length(); idx = idx + 1 {
    let item = items[idx]
    let (s, e) = if is_col {
      (item.col_start, item.col_end)
    } else {
      (item.row_start, item.row_end)
    }
    if e - s < 2 || !span_crosses_flex(tracks, s, e) {
      continue
    }
    let affected : Array[Int32] = []
    for ti = s; ti < e; ti = ti + 1 {
      if track_has_min_or_max_content_min(tracks[ti].min_fn) &&
        track_flex_factor(tracks[ti].max_fn) is Some(_) {
        affected.push(ti)
      }
    }
    if !affected.is_empty() {
      let extra = non_negative(
        contribs[idx].min_content_contrib - spanned_base_sum(tracks, s, e, gap),
      )
      distribute_extra_space_to_flex_tracks(tracks, affected, extra)
    }
  }
  apply_planned_to_base(tracks)

  // 3c. Max-content contributions -> max-content min flexible tracks
  for idx = 0; idx < items.length(); idx = idx + 1 {
    let item = items[idx]
    let (s, e) = if is_col {
      (item.col_start, item.col_end)
    } else {
      (item.row_start, item.row_end)
    }
    if e - s < 2 || !span_crosses_flex(tracks, s, e) {
      continue
    }
    let affected : Array[Int32] = []
    for ti = s; ti < e; ti = ti + 1 {
      if track_has_max_content_min(tracks[ti].min_fn) &&
        track_flex_factor(tracks[ti].max_fn) is Some(_) {
        affected.push(ti)
      }
    }
    if !affected.is_empty() {
      let extra = non_negative(
        contribs[idx].max_content_contrib - spanned_base_sum(tracks, s, e, gap),
      )
      distribute_extra_space_to_flex_tracks(tracks, affected, extra)
    }
  }
  apply_planned_to_base(tracks)
  clamp_growth_limits_to_base(tracks)

  // Replace any remaining infinite growth limits with base_size (W3C §11.5 final step).
  for t in tracks {
    if t.growth_limit is None {
      t.growth_limit = Some(t.base_size)
    }
  }

  contribs
}

///|
/// W3C CSS Grid §11.6: Maximize Tracks.
fn maximize_tracks(
  tracks : Array[GridTrack],
  gap : Double,
  avail : @style.AvailableSpace,
) -> Unit {
  let avail_px = match avail {
    @style.AvailableSpace::Definite(v) => v
    @style.AvailableSpace::MinContent | @style.AvailableSpace::MaxContent => {
      // Under MaxContent, intrinsic tracks naturally take their growth_limit.
      if avail is @style.AvailableSpace::MaxContent {
        for t in tracks {
          if t.growth_limit is Some(lim) && lim > t.base_size {
            t.base_size = lim
          }
        }
      }
      return
    }
  }
  let mut free = avail_px - total_tracks_size(tracks, gap)
  if free <= 1.0e-9 {
    return
  }
  let growable : Array[Int32] = []
  for i = 0; i < tracks.length(); i = i + 1 {
    match tracks[i].growth_limit {
      Some(lim) if lim > tracks[i].base_size + 1.0e-9 => growable.push(i)
      _ => ()
    }
  }
  if growable.is_empty() {
    return
  }
  let frozen = Array::make(growable.length(), false)
  let mut unfrozen = growable.length()
  while free > 1.0e-9 && unfrozen > 0 {
    let share = free / unfrozen.to_double()
    let mut froze_any = false
    for k = 0; k < growable.length(); k = k + 1 {
      if frozen[k] {
        continue
      }
      let tr = tracks[growable[k]]
      let lim = tr.growth_limit.unwrap_or(tr.base_size)
      let room = non_negative(lim - tr.base_size)
      if share >= room {
        tr.base_size = lim
        free = non_negative(free - room)
        frozen[k] = true
        unfrozen = unfrozen - 1
        froze_any = true
      }
    }
    if !froze_any {
      for k = 0; k < growable.length(); k = k + 1 {
        if !frozen[k] {
          let tr = tracks[growable[k]]
          tr.base_size = tr.base_size + share
        }
      }
      free = 0.0
      break
    }
  }
}

///|
/// W3C CSS Grid §11.7: Expand Flexible (`fr`) Tracks with iterative freezing
/// and indefinite intrinsic `fr` back-derivation.
fn expand_flexible_tracks(
  tracks : Array[GridTrack],
  gap : Double,
  avail : @style.AvailableSpace,
  items : Array[GridItem],
  contribs : Array[ItemContributions],
  is_col : Bool,
) -> Unit {
  let n = tracks.length()
  if n == 0 {
    return
  }
  let flex_indices : Array[Int32] = []
  for i = 0; i < n; i = i + 1 {
    if track_flex_factor(tracks[i].max_fn) is Some(_) {
      flex_indices.push(i)
    }
  }
  if flex_indices.is_empty() {
    return
  }

  match avail {
    @style.AvailableSpace::MinContent => ()
    @style.AvailableSpace::Definite(avail_px) => {
      let total_gap = gap * (n - 1).to_double()
      let mut fixed_sum = 0.0
      for i = 0; i < n; i = i + 1 {
        tracks[i].frozen = false
        if track_flex_factor(tracks[i].max_fn) is None {
          fixed_sum = fixed_sum + tracks[i].base_size
          tracks[i].frozen = true
        }
      }
      let mut leftover = non_negative(avail_px - total_gap - fixed_sum)
      // Iterative freeze loop (W3C §11.7.1)
      let mut unit_fr = 0.0
      while true {
        let mut sum_fr = 0.0
        for fi in flex_indices {
          if !tracks[fi].frozen {
            sum_fr = sum_fr +
              track_flex_factor(tracks[fi].max_fn).unwrap_or(0.0)
          }
        }
        if sum_fr <= 0.0 {
          unit_fr = 0.0
          break
        }
        let denom = if sum_fr < 1.0 { 1.0 } else { sum_fr }
        unit_fr = leftover / denom
        let mut froze_any = false
        for fi in flex_indices {
          if tracks[fi].frozen {
            continue
          }
          let f = track_flex_factor(tracks[fi].max_fn).unwrap_or(0.0)
          if unit_fr * f < tracks[fi].base_size {
            tracks[fi].frozen = true
            leftover = non_negative(leftover - tracks[fi].base_size)
            froze_any = true
          }
        }
        if !froze_any {
          break
        }
      }
      for fi in flex_indices {
        if !tracks[fi].frozen {
          let f = track_flex_factor(tracks[fi].max_fn).unwrap_or(0.0)
          tracks[fi].base_size = max_double(tracks[fi].base_size, unit_fr * f)
        }
      }
    }
    @style.AvailableSpace::MaxContent => {
      // W3C §11.7.1 indefinite container: back-derive flex fraction from
      // positive-fr track base sizes and spanning items without micro-fr blowup.
      let mut flex_fraction = 0.0
      for fi in flex_indices {
        let f = track_flex_factor(tracks[fi].max_fn).unwrap_or(0.0)
        if f <= 0.0 {
          continue
        }
        let cand = if f > 1.0 {
          tracks[fi].base_size / f
        } else {
          tracks[fi].base_size
        }
        flex_fraction = max_double(flex_fraction, cand)
      }
      for idx = 0; idx < items.length(); idx = idx + 1 {
        let item = items[idx]
        let (s, e) = if is_col {
          (item.col_start, item.col_end)
        } else {
          (item.row_start, item.row_end)
        }
        if !span_crosses_flex(tracks, s, e) {
          continue
        }
        let mut sum_fr = 0.0
        let mut non_flex_sum = if e - s > 1 {
          gap * (e - s - 1).to_double()
        } else {
          0.0
        }
        for ti = s; ti < e; ti = ti + 1 {
          match track_flex_factor(tracks[ti].max_fn) {
            Some(f) if f > 0.0 => sum_fr = sum_fr + f
            _ => non_flex_sum = non_flex_sum + tracks[ti].base_size
          }
        }
        if sum_fr > 0.0 {
          let needed = non_negative(
            contribs[idx].max_content_contrib - non_flex_sum,
          )
          let denom = if sum_fr < 1.0 { 1.0 } else { sum_fr }
          flex_fraction = max_double(flex_fraction, needed / denom)
        }
      }
      for fi in flex_indices {
        let f = track_flex_factor(tracks[fi].max_fn).unwrap_or(0.0)
        if f > 0.0 {
          tracks[fi].base_size = max_double(
            tracks[fi].base_size,
            flex_fraction * f,
          )
        }
      }
    }
  }
}

///|
/// W3C CSS Grid §11.8: Stretch `Auto` tracks when axis distribution is `Stretch`
/// and a definite container target inner size (definite size or `min_*` floor)
/// exists.
fn stretch_auto_tracks(
  tracks : Array[GridTrack],
  gap : Double,
  stretch_target : Double?,
  has_inner : Bool,
  allow_stretch : Bool,
) -> Unit {
  if !allow_stretch {
    return
  }
  let target_px = match stretch_target {
    Some(v) => v
    None => return
  }
  let free = target_px - total_tracks_size(tracks, gap)
  if free <= 1.0e-9 {
    return
  }
  let auto_indices : Array[Int32] = []
  for i = 0; i < tracks.length(); i = i + 1 {
    if track_has_auto_max(tracks[i].max_fn, has_inner) {
      auto_indices.push(i)
    }
  }
  if auto_indices.is_empty() {
    return
  }
  let share = free / auto_indices.length().to_double()
  for idx in auto_indices {
    tracks[idx].base_size = tracks[idx].base_size + share
  }
}

///|
/// Runs the complete W3C §11.4–11.8 sizing pipeline on one axis.
fn size_axis_tracks(
  ctx : @tree.LayoutContext,
  tracks : Array[GridTrack],
  items : Array[GridItem],
  is_col : Bool,
  gap : Double,
  inner_w : Double?,
  inner_h : Double?,
  avail : @style.AvailableSpace,
  allow_stretch : Bool,
  stretch_target : Double?,
  container_align_items : @style.AlignItems,
) -> Unit {
  if tracks.is_empty() {
    return
  }
  let inner_size = if is_col { inner_w } else { inner_h }
  let has_inner = inner_size is Some(_)
  initialize_tracks(tracks, inner_size)
  let contribs = resolve_intrinsic_track_sizes(
    ctx, tracks, items, is_col, gap, inner_w, inner_h, avail, container_align_items,
  )
  maximize_tracks(tracks, gap, avail)
  expand_flexible_tracks(tracks, gap, avail, items, contribs, is_col)
  stretch_auto_tracks(tracks, gap, stretch_target, has_inner, allow_stretch)
}
