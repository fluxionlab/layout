///|
/// Public W3C CSS Flexbox Level 1 solver implementing `@tree.ChildSolver`.

///|
/// Stateless W3C CSS Flexbox Level 1 container solver.
///
/// Holds no references to `LayoutTree` or `TextMeasurer`, guaranteeing zero
/// Perceus reference cycles.
pub struct FlexSolver {}

///|
/// Creates a stateless `FlexSolver`.
pub fn FlexSolver::new() -> FlexSolver {
  FlexSolver::{ }
}

///|
pub impl @tree.ChildSolver for FlexSolver with fn compute_container(
  _self,
  ctx,
  node_id,
  input,
) {
  compute_flex_layout(ctx, node_id, input)
}

///|
/// Computes `(initial_offset, extra_gap)` for `JustifyContent` along a single
/// flex line, applying CSS Box Alignment §5.3 overflow fallback when
/// `free_space < 0.0` (D-06).
fn justify_offsets(
  justify : @style.JustifyContent,
  free_space : Double,
  count : Int32,
) -> (Double, Double) {
  if count <= 0 {
    return (0.0, 0.0)
  }
  if free_space < 0.0 {
    match justify {
      @style.JustifyContent::FlexStart | @style.JustifyContent::SpaceBetween =>
        (0.0, 0.0)
      @style.JustifyContent::FlexEnd => (free_space, 0.0)
      @style.JustifyContent::Center
      | @style.JustifyContent::SpaceAround
      | @style.JustifyContent::SpaceEvenly => (free_space * 0.5, 0.0)
    }
  } else {
    match justify {
      @style.JustifyContent::FlexStart => (0.0, 0.0)
      @style.JustifyContent::FlexEnd => (free_space, 0.0)
      @style.JustifyContent::Center => (free_space * 0.5, 0.0)
      @style.JustifyContent::SpaceBetween =>
        if count > 1 {
          (0.0, free_space / (count - 1).to_double())
        } else {
          (0.0, 0.0)
        }
      @style.JustifyContent::SpaceAround => {
        let step = free_space / count.to_double()
        (step * 0.5, step)
      }
      @style.JustifyContent::SpaceEvenly => {
        let step = free_space / (count + 1).to_double()
        (step, step)
      }
    }
  }
}

///|
/// Computes `(initial_offset, extra_gap)` for `AlignContent` across flex
/// lines in multi-line containers (`Wrap` / `WrapReverse`), applying overflow
/// safe fallback when `free_space < 0.0` (D-06).
fn align_content_offsets(
  align_content : @style.AlignContent,
  free_space : Double,
  num_lines : Int32,
) -> (Double, Double) {
  if num_lines <= 0 {
    return (0.0, 0.0)
  }
  if free_space < 0.0 {
    match align_content {
      @style.AlignContent::FlexStart
      | @style.AlignContent::Stretch
      | @style.AlignContent::SpaceBetween => (0.0, 0.0)
      @style.AlignContent::FlexEnd => (free_space, 0.0)
      @style.AlignContent::Center
      | @style.AlignContent::SpaceAround
      | @style.AlignContent::SpaceEvenly => (free_space * 0.5, 0.0)
    }
  } else {
    match align_content {
      @style.AlignContent::FlexStart | @style.AlignContent::Stretch =>
        (0.0, 0.0)
      @style.AlignContent::FlexEnd => (free_space, 0.0)
      @style.AlignContent::Center => (free_space * 0.5, 0.0)
      @style.AlignContent::SpaceBetween =>
        if num_lines > 1 {
          (0.0, free_space / (num_lines - 1).to_double())
        } else {
          (0.0, 0.0)
        }
      @style.AlignContent::SpaceAround => {
        let step = free_space / num_lines.to_double()
        (step * 0.5, step)
      }
      @style.AlignContent::SpaceEvenly => {
        let step = free_space / (num_lines + 1).to_double()
        (step, step)
      }
    }
  }
}

///|
/// Computes the unclipped child extent along one axis relative to the child's
/// border-box origin for container `content_size` aggregation (D-07, N-01).
fn child_overflow_extent(
  child_size : Double,
  child_content : Double,
  child_overflow : @style.Overflow,
  child_is_text_leaf : Bool,
  border_start : Double,
  pad_start : Double,
  pad_end : Double,
) -> Double {
  if child_overflow != @style.Overflow::Visible {
    child_size
  } else if child_is_text_leaf {
    max_double(child_size, border_start + pad_start + child_content + pad_end)
  } else {
    max_double(child_size, border_start + child_content)
  }
}

///|
/// Basic M-01 placeholder layout for `Position::Absolute` children separated
/// out of flex lines (full padding-box `inset`/static-position/centering
/// matrix lands in `src/flex/absolute.mbt` in M-02).
fn layout_absolute_placeholder(
  ctx : @tree.LayoutContext,
  abs_children : Array[@geom.LayoutNodeId],
  geom : ContainerGeometry,
  outer_w : Double,
  outer_h : Double,
  content_w : Double,
  content_h : Double,
) -> (Double, Double) {
  let cb_w = max_double(0.0, outer_w - geom.brd.horizontal_sum())
  let cb_h = max_double(0.0, outer_h - geom.brd.vertical_sum())
  let origin_x = geom.brd.left() + geom.pad.left()
  let origin_y = geom.brd.top() + geom.pad.top()
  let mut max_cw = content_w
  let mut max_ch = content_h

  for child_id in abs_children {
    let c_style = match ctx.style(child_id) {
      Some(s) => s
      None => continue
    }
    let c_pad = resolve_lp_edges(c_style.padding(), cb_w)
    let c_brd = resolve_lp_edges(c_style.border(), cb_w)
    let c_h_inset = c_pad.horizontal_sum() + c_brd.horizontal_sum()
    let c_v_inset = c_pad.vertical_sum() + c_brd.vertical_sum()
    let c_box = c_style.box_sizing()
    let min_w = resolve_dim_border_box(
      c_style.min_width(),
      Some(cb_w),
      c_h_inset,
      c_box,
    )
    let max_w = resolve_dim_border_box(
      c_style.max_width(),
      Some(cb_w),
      c_h_inset,
      c_box,
    )
    let min_h = resolve_dim_border_box(
      c_style.min_height(),
      Some(cb_h),
      c_v_inset,
      c_box,
    )
    let max_h = resolve_dim_border_box(
      c_style.max_height(),
      Some(cb_h),
      c_v_inset,
      c_box,
    )
    let style_w = resolve_dim_border_box(
      c_style.width(),
      Some(cb_w),
      c_h_inset,
      c_box,
    )
    let style_h = resolve_dim_border_box(
      c_style.height(),
      Some(cb_h),
      c_v_inset,
      c_box,
    )
    let mut kw = match style_w {
      Some(w) => Some(clamp_border_box(w, min_w, max_w, c_h_inset))
      None => None
    }
    let mut kh = match style_h {
      Some(h) => Some(clamp_border_box(h, min_h, max_h, c_v_inset))
      None => None
    }
    if kw is None || kh is None {
      let child_leaf = is_text_leaf(ctx, child_id)
      let probe_avail_w = match kw {
        Some(w) => @style.AvailableSpace::definite(w)
        None => @style.AvailableSpace::definite(cb_w)
      }
      let probe_avail_h = match kh {
        Some(h) => @style.AvailableSpace::definite(h)
        None =>
          if child_leaf {
            @style.AvailableSpace::max_content()
          } else {
            @style.AvailableSpace::definite(cb_h)
          }
      }
      let probed = ctx.compute_child(
        child_id,
        @tree.LayoutInput::new(
          run_mode=@tree.RunMode::ComputeSize,
          sizing_mode=@tree.SizingMode::ContentSize,
          known_width=kw,
          known_height=kh,
          parent_width=Some(cb_w),
          parent_height=Some(cb_h),
          available_width=probe_avail_w,
          available_height=probe_avail_h,
        ),
      )
      if kw is None {
        kw = Some(
          clamp_border_box(probed.size().width(), min_w, max_w, c_h_inset),
        )
      }
      if kh is None {
        kh = Some(
          clamp_border_box(probed.size().height(), min_h, max_h, c_v_inset),
        )
      }
    }
    let fw = kw.unwrap_or(c_h_inset)
    let fh = kh.unwrap_or(c_v_inset)
    let out = ctx.compute_child(
      child_id,
      @tree.LayoutInput::new(
        run_mode=@tree.RunMode::PerformLayout,
        sizing_mode=@tree.SizingMode::ContentSize,
        known_width=Some(fw),
        known_height=Some(fh),
        parent_width=Some(cb_w),
        parent_height=Some(cb_h),
        available_width=@style.AvailableSpace::definite(fw),
        available_height=@style.AvailableSpace::definite(fh),
      ),
    )
    ctx.set_child_position(child_id, @geom.Point::new(origin_x, origin_y))
    let child_leaf = is_text_leaf(ctx, child_id)
    let eff_w = child_overflow_extent(
      fw,
      out.content_size().width(),
      c_style.overflow().x,
      child_leaf,
      c_brd.left(),
      c_pad.left(),
      c_pad.right(),
    )
    let eff_h = child_overflow_extent(
      fh,
      out.content_size().height(),
      c_style.overflow().y,
      child_leaf,
      c_brd.top(),
      c_pad.top(),
      c_pad.bottom(),
    )
    max_cw = max_double(
      max_cw,
      max_double(0.0, origin_x - geom.brd.left() + eff_w),
    )
    max_ch = max_double(
      max_ch,
      max_double(0.0, origin_y - geom.brd.top() + eff_h),
    )
  }
  (max_cw, max_ch)
}

///|
/// Computes W3C CSS Flexible Box Layout Level 1 layout for container `node_id`.
///
/// Exposed directly so downstream root dispatchers (e.g. `Display::Flex` /
/// `Display::Grid` unified facade) can invoke Flexbox without wrapper overhead.
pub fn compute_flex_layout(
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  input : @tree.LayoutInput,
) -> @tree.LayoutOutput {
  let style = match ctx.style(node_id) {
    Some(s) => s
    None => return @tree.LayoutOutput::zero()
  }

  let axis = FlexAxis::new(style.flex_direction(), style.flex_wrap())
  let geom = resolve_container_geometry(style, input, axis)
  let perform_layout = input.run_mode() == @tree.RunMode::PerformLayout

  if perform_layout {
    ctx.set_node_edges(node_id, padding=geom.pad, border=geom.brd)
  }

  // O(1) early exit in ComputeSize when leaf/empty container has both outer
  // dimensions known (D-06: containers with children continue to preserve
  // nested first_baseline propagation).
  if !perform_layout && ctx.child_count(node_id) == 0 {
    match (geom.node_outer_w, geom.node_outer_h) {
      (Some(w), Some(h)) =>
        return @tree.LayoutOutput::new(
          size=@geom.Size::new(w, h),
          content_size=@geom.Size::zero(),
          first_baseline=None,
        )
      _ => ()
    }
  }

  // Step 1: Collect in-flow items (sorted stably by order) & separate absolute
  let (items, abs_children) = collect_and_size_items(
    ctx, node_id, style, geom, axis,
  )

  // Step 2: Collect flex lines (W3C §9.3)
  let lines = collect_flex_lines(
    items,
    style.flex_wrap(),
    geom.avail_inner_main,
    geom.main_gap,
  )

  // Step 3: Resolve flexible lengths (W3C §9.7)
  let target_main = compute_target_main(lines, items, geom)
  resolve_flexible_lengths(ctx, lines, items, geom, axis, target_main)

  // Step 4: Determine hypothetical cross sizes & line cross sizes (W3C §9.4)
  for line in lines {
    let mut max_non_bl = 0.0
    for i = line.start; i < line.end; i = i + 1 {
      let it = items[i]
      match it.style_cross {
        Some(sc) =>
          it.hypothetical_cross = clamp_border_box(
            sc,
            it.min_cross,
            it.max_cross,
            it.cross_inset,
          )
        None =>
          match it.aspect_ratio {
            Some(r) => {
              let derived = cross_from_main(
                it.target_main,
                r,
                axis.is_row,
                it.box_sizing,
                it.h_inset,
                it.v_inset,
              )
              it.hypothetical_cross = clamp_border_box(
                derived,
                it.min_cross,
                it.max_cross,
                it.cross_inset,
              )
            }
            None =>
              match (it.definite_cross, it.can_stretch_cross) {
                (Some(dc), true) => it.hypothetical_cross = dc
                _ => {
                  let can_reuse = if it.is_leaf {
                    match it.cached_leaf_probe_out {
                      Some(out) => {
                        let m = axis.main_val(
                          out.size().width(),
                          out.size().height(),
                        )
                        abs_double(m - it.target_main) <= 1.0e-6
                      }
                      None => false
                    }
                  } else {
                    false
                  }
                  if can_reuse {
                    match it.cached_leaf_probe_out {
                      Some(out) => {
                        let c = axis.cross_val(
                          out.size().width(),
                          out.size().height(),
                        )
                        it.hypothetical_cross = clamp_border_box(
                          c,
                          it.min_cross,
                          it.max_cross,
                          it.cross_inset,
                        )
                        it.probed_baseline = out.first_baseline()
                      }
                      None => ()
                    }
                  } else {
                    let out = probe_child_size(
                      ctx,
                      it.id,
                      it.is_text_leaf,
                      axis,
                      Some(it.target_main),
                      None,
                      geom.node_inner_w,
                      geom.node_inner_h,
                      @style.AvailableSpace::definite(it.target_main),
                      it.probe_avail_cross,
                    )
                    let c = axis.cross_val(
                      out.size().width(),
                      out.size().height(),
                    )
                    it.hypothetical_cross = clamp_border_box(
                      c,
                      it.min_cross,
                      it.max_cross,
                      it.cross_inset,
                    )
                    it.probed_baseline = out.first_baseline()
                  }
                }
              }
          }
      }

      let participates_baseline = axis.is_row &&
        it.resolved_align == @style.AlignItems::Baseline &&
        !it.margin_cross_start_auto &&
        !it.margin_cross_end_auto
      if participates_baseline &&
        it.probed_baseline is None &&
        (it.is_text_leaf || ctx.child_count(it.id) > 0) {
        let bl_out = probe_child_size(
          ctx,
          it.id,
          it.is_text_leaf,
          axis,
          Some(it.target_main),
          Some(it.hypothetical_cross),
          geom.node_inner_w,
          geom.node_inner_h,
          @style.AvailableSpace::definite(it.target_main),
          @style.AvailableSpace::definite(it.hypothetical_cross),
        )
        it.probed_baseline = bl_out.first_baseline()
      }

      if participates_baseline {
        let item_bl = it.probed_baseline.unwrap_or(it.hypothetical_cross)
        let ascent = it.margins.top + item_bl
        let descent = it.hypothetical_cross - item_bl + it.margins.bottom
        if !line.has_baseline {
          line.has_baseline = true
          line.max_ascent = ascent
          line.max_descent = descent
        } else {
          if ascent > line.max_ascent {
            line.max_ascent = ascent
          }
          if descent > line.max_descent {
            line.max_descent = descent
          }
        }
      } else {
        let outer_cross = it.hypothetical_cross + it.margin_cross_sum
        if outer_cross > max_non_bl {
          max_non_bl = outer_cross
        }
      }
    }

    if style.flex_wrap() == @style.FlexWrap::NoWrap {
      match geom.node_inner_cross {
        Some(nic) => line.cross_size = nic
        None => {
          let bl_span = if line.has_baseline {
            line.max_ascent + line.max_descent
          } else {
            0.0
          }
          let raw_line = max_double(0.0, max_double(max_non_bl, bl_span))
          line.cross_size = max_double(
            0.0,
            clamp_opt(raw_line, geom.min_inner_cross, geom.max_inner_cross),
          )
        }
      }
    } else {
      let bl_span = if line.has_baseline {
        line.max_ascent + line.max_descent
      } else {
        0.0
      }
      line.cross_size = max_double(0.0, max_double(max_non_bl, bl_span))
    }
  }

  // Step 5: Final container inner & outer dimensions
  let container_inner_main = match geom.node_inner_main {
    Some(m) => m
    None => {
      let mut max_actual_main = 0.0
      for line in lines {
        let count = line.end - line.start
        let mut span = if count > 1 {
          geom.main_gap * (count - 1).to_double()
        } else {
          0.0
        }
        for i = line.start; i < line.end; i = i + 1 {
          span = span + items[i].target_main + items[i].margin_main_sum
        }
        if span > max_actual_main {
          max_actual_main = span
        }
      }
      max_double(
        0.0,
        clamp_opt(max_actual_main, geom.min_inner_main, geom.max_inner_main),
      )
    }
  }

  let num_lines = lines.length()
  let mut total_lines_cross = if num_lines > 1 {
    geom.cross_gap * (num_lines - 1).to_double()
  } else {
    0.0
  }
  for line in lines {
    total_lines_cross = total_lines_cross + line.cross_size
  }

  let container_inner_cross = match geom.node_inner_cross {
    Some(c) => c
    None =>
      max_double(
        0.0,
        clamp_opt(total_lines_cross, geom.min_inner_cross, geom.max_inner_cross),
      )
  }

  // W3C §9.4 Step 9: AlignContent::Stretch distributes excess cross space
  if style.flex_wrap() != @style.FlexWrap::NoWrap &&
    style.align_content() == @style.AlignContent::Stretch &&
    num_lines > 0 {
    let extra = container_inner_cross - total_lines_cross
    if extra > 0.0 {
      let add = extra / num_lines.to_double()
      for line in lines {
        line.cross_size = line.cross_size + add
      }
      total_lines_cross = container_inner_cross
    }
  }

  // W3C §9.4 Step 11: Used cross size per item
  for line in lines {
    for i = line.start; i < line.end; i = i + 1 {
      let it = items[i]
      if it.can_stretch_cross {
        it.target_cross = clamp_border_box(
          line.cross_size - it.margin_cross_sum,
          it.min_cross,
          it.max_cross,
          it.cross_inset,
        )
      } else {
        it.target_cross = it.hypothetical_cross
      }
    }
  }

  let (container_inner_w, container_inner_h) = axis.to_wh(
    container_inner_main, container_inner_cross,
  )
  let outer_w = match geom.node_outer_w {
    Some(w) => w
    None => container_inner_w + geom.h_inset
  }
  let outer_h = match geom.node_outer_h {
    Some(h) => h
    None => container_inner_h + geom.v_inset
  }

  // Step 6: Main-axis alignment (W3C §9.5)
  let content_main_start = if axis.is_row {
    geom.brd.left() + geom.pad.left()
  } else {
    geom.brd.top() + geom.pad.top()
  }
  let content_cross_start = if axis.is_row {
    geom.brd.top() + geom.pad.top()
  } else {
    geom.brd.left() + geom.pad.left()
  }

  for line in lines {
    let count = line.end - line.start
    let line_gaps = if count > 1 {
      geom.main_gap * (count - 1).to_double()
    } else {
      0.0
    }
    let mut used_main = line_gaps
    let mut auto_main_count = 0
    for i = line.start; i < line.end; i = i + 1 {
      let it = items[i]
      used_main = used_main + it.target_main + it.margin_main_sum
      if it.margin_main_start_auto {
        auto_main_count = auto_main_count + 1
      }
      if it.margin_main_end_auto {
        auto_main_count = auto_main_count + 1
      }
    }
    let free_main = container_inner_main - used_main
    let auto_margin_val = if free_main > 0.0 && auto_main_count > 0 {
      free_main / auto_main_count.to_double()
    } else {
      0.0
    }
    let rem_free_main = if free_main > 0.0 && auto_main_count > 0 {
      0.0
    } else {
      free_main
    }
    let (init_main, extra_main_gap) = justify_offsets(
      style.justify_content(),
      rem_free_main,
      count,
    )
    let mut cursor = init_main
    for i = line.start; i < line.end; i = i + 1 {
      let it = items[i]
      let m_start = if it.margin_main_start_auto {
        auto_margin_val
      } else {
        it.margin_main_start
      }
      let m_end = if it.margin_main_end_auto {
        auto_margin_val
      } else {
        it.margin_main_end
      }
      let logical_offset = cursor + m_start
      it.phys_main = axis.phys_main_pos(
        content_main_start,
        container_inner_main,
        logical_offset,
        it.target_main,
      )
      cursor = logical_offset +
        it.target_main +
        m_end +
        geom.main_gap +
        extra_main_gap
    }
  }

  // Step 7: Cross-axis line & item alignment (W3C §9.6)
  let (init_line_cross, extra_line_gap) = if style.flex_wrap() ==
    @style.FlexWrap::NoWrap {
    (0.0, 0.0)
  } else {
    let free_cross = container_inner_cross - total_lines_cross
    align_content_offsets(style.align_content(), free_cross, num_lines)
  }

  let mut line_cursor = init_line_cross
  for line in lines {
    line.phys_cross_start = axis.phys_cross_line_start(
      content_cross_start,
      container_inner_cross,
      line_cursor,
      line.cross_size,
    )
    for i = line.start; i < line.end; i = i + 1 {
      let it = items[i]
      let item_free_cross = line.cross_size -
        it.target_cross -
        it.margin_cross_sum
      if it.margin_cross_start_auto || it.margin_cross_end_auto {
        let eff_free = max_double(0.0, item_free_cross)
        let in_line = if it.margin_cross_start_auto && it.margin_cross_end_auto {
          it.margin_cross_start + eff_free * 0.5
        } else if it.margin_cross_start_auto {
          it.margin_cross_start + eff_free
        } else {
          it.margin_cross_start
        }
        it.phys_cross = axis.phys_cross_item_pos(
          line.phys_cross_start,
          line.cross_size,
          in_line,
          it.target_cross,
        )
      } else if axis.is_row && it.resolved_align == @style.AlignItems::Baseline {
        let item_bl = it.probed_baseline.unwrap_or(it.target_cross)
        it.phys_cross = line.phys_cross_start + line.max_ascent - item_bl
      } else {
        let in_line = match it.resolved_align {
          @style.AlignItems::FlexStart
          | @style.AlignItems::Stretch
          | @style.AlignItems::Baseline => it.margin_cross_start
          @style.AlignItems::FlexEnd =>
            line.cross_size - it.target_cross - it.margin_cross_end
          @style.AlignItems::Center =>
            it.margin_cross_start + item_free_cross * 0.5
        }
        it.phys_cross = axis.phys_cross_item_pos(
          line.phys_cross_start,
          line.cross_size,
          in_line,
          it.target_cross,
        )
      }
    }
    line_cursor = line_cursor +
      line.cross_size +
      geom.cross_gap +
      extra_line_gap
  }

  // Step 8: Final PerformLayout pass (or ComputeSize baseline resolution)
  let mut content_w = 0.0
  let mut content_h = 0.0

  if perform_layout {
    for it in items {
      let (fw, fh) = axis.to_wh(it.target_main, it.target_cross)
      let (px, py) = axis.to_wh(it.phys_main, it.phys_cross)
      let out = ctx.compute_child(
        it.id,
        @tree.LayoutInput::new(
          run_mode=@tree.RunMode::PerformLayout,
          sizing_mode=@tree.SizingMode::ContentSize,
          known_width=Some(fw),
          known_height=Some(fh),
          parent_width=Some(container_inner_w),
          parent_height=Some(container_inner_h),
          available_width=@style.AvailableSpace::definite(fw),
          available_height=@style.AvailableSpace::definite(fh),
        ),
      )
      ctx.set_child_position(it.id, @geom.Point::new(px, py))
      it.final_baseline = out.first_baseline()
      it.final_content_size = out.content_size()

      let eff_w = child_overflow_extent(
        fw,
        it.final_content_size.width(),
        it.style.overflow().x,
        it.is_text_leaf,
        it.brd.left(),
        it.pad.left(),
        it.pad.right(),
      )
      let eff_h = child_overflow_extent(
        fh,
        it.final_content_size.height(),
        it.style.overflow().y,
        it.is_text_leaf,
        it.brd.top(),
        it.pad.top(),
        it.pad.bottom(),
      )
      let right_edge = max_double(
        0.0,
        px -
        geom.brd.left() +
        eff_w +
        max_double(0.0, it.margins.right) +
        geom.pad.right(),
      )
      let bottom_edge = max_double(
        0.0,
        py -
        geom.brd.top() +
        eff_h +
        max_double(0.0, it.margins.bottom) +
        geom.pad.bottom(),
      )
      if right_edge > content_w {
        content_w = right_edge
      }
      if bottom_edge > content_h {
        content_h = bottom_edge
      }
    }

    if !abs_children.is_empty() {
      let (cw, ch) = layout_absolute_placeholder(
        ctx, abs_children, geom, outer_w, outer_h, content_w, content_h,
      )
      content_w = cw
      content_h = ch
    }
  } else if !lines.is_empty() {
    // In ComputeSize, populate final_baseline only for the container's baseline
    // propagation candidate (first item of first line when not using line0
    // baseline group) without triggering redundant child probes.
    let line0 = lines[0]
    let need_item0_bl = !(axis.is_row && line0.has_baseline)
    if need_item0_bl && line0.start < line0.end {
      let it0 = items[line0.start]
      match it0.probed_baseline {
        Some(bl) => it0.final_baseline = Some(bl)
        None =>
          if it0.is_text_leaf || ctx.child_count(it0.id) > 0 {
            let (fw, fh) = axis.to_wh(it0.target_main, it0.target_cross)
            let out = ctx.compute_child(
              it0.id,
              @tree.LayoutInput::new(
                run_mode=@tree.RunMode::ComputeSize,
                sizing_mode=@tree.SizingMode::ContentSize,
                known_width=Some(fw),
                known_height=Some(fh),
                parent_width=Some(container_inner_w),
                parent_height=Some(container_inner_h),
                available_width=@style.AvailableSpace::definite(fw),
                available_height=@style.AvailableSpace::definite(fh),
              ),
            )
            it0.final_baseline = out.first_baseline()
          }
      }
    }
  }

  // Step 9: Propagate container first_baseline (W3C §8.5, D-06)
  let container_first_baseline : Double? = if lines.is_empty() {
    None
  } else if axis.is_row {
    let line0 = lines[0]
    if line0.has_baseline {
      Some(line0.phys_cross_start + line0.max_ascent)
    } else if line0.start < line0.end {
      let it0 = items[line0.start]
      let bl = match it0.final_baseline {
        Some(b) => b
        None => it0.probed_baseline.unwrap_or(it0.target_cross)
      }
      Some(it0.phys_cross + bl)
    } else {
      None
    }
  } else if !items.is_empty() {
    let it0 = items[0]
    let bl = match it0.final_baseline {
      Some(b) => b
      None => it0.probed_baseline.unwrap_or(it0.target_main)
    }
    Some(it0.phys_main + bl)
  } else {
    None
  }

  @tree.LayoutOutput::new(
    size=@geom.Size::new(outer_w, outer_h),
    content_size=@geom.Size::new(content_w, content_h),
    first_baseline=container_first_baseline,
  )
}
