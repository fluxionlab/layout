///|
/// Full W3C CSS Flexbox §4.1 & CSS 2.1 §10.3.7 / §10.6.4 `Position::Absolute`
/// solver relative to the flex container's padding box (D-07).

///|
/// Computes the inset-modified available space along one axis for probing an
/// `Auto`-sized `Position::Absolute` child, honoring `min_limit`, `max_limit`
/// (with CSS `min` precedence over `max`), and `inset_floor` (`padding + border`).
fn abs_imcb_avail(
  cb_size : Double,
  start_inset : Double?,
  end_inset : Double?,
  non_auto_margin : Double,
  min_limit : Double?,
  max_limit : Double?,
  inset_floor : Double,
) -> @style.AvailableSpace {
  let raw = match (start_inset, end_inset) {
    (Some(s), None) => cb_size - s - non_auto_margin
    (None, Some(e)) => cb_size - e - non_auto_margin
    (Some(s), Some(e)) => cb_size - s - e - non_auto_margin
    (None, None) => cb_size - non_auto_margin
  }
  let bounded = clamp_border_box(
    max_double(0.0, raw),
    min_limit,
    max_limit,
    inset_floor,
  )
  @style.AvailableSpace::definite(bounded)
}

///|
/// Resolves a single physical axis position (`x` or `y`) for a
/// `Position::Absolute` child given its resolved border-box size, padding-box
/// containing block `(cb_origin, cb_size)`, resolved `inset`s, margins, and
/// precomputed static position fallback (CSS 2.1 §10.3.7 / §10.6.4, D-07).
fn resolve_abs_axis_pos(
  cb_origin : Double,
  cb_size : Double,
  start_inset : Double?,
  end_inset : Double?,
  size : Double,
  margin_start : Double,
  margin_end : Double,
  margin_start_auto : Bool,
  margin_end_auto : Bool,
  static_pos : Double,
) -> Double {
  match (start_inset, end_inset) {
    (Some(s), Some(e)) => {
      let free = cb_size - s - e - size - margin_start - margin_end
      let resolved_start_margin = if margin_start_auto && margin_end_auto {
        if free >= 0.0 {
          free * 0.5
        } else {
          0.0
        }
      } else if margin_start_auto {
        free
      } else {
        margin_start
      }
      cb_origin + s + resolved_start_margin
    }
    (Some(s), None) => cb_origin + s + margin_start
    (None, Some(e)) => cb_origin + cb_size - e - size - margin_end
    (None, None) => static_pos
  }
}

///|
/// Computes the static position `(x, y)` of a `Position::Absolute` child as if
/// it were the sole fixed-size flex item in the flex container's content box
/// with `auto` margins treated as `0.0` (W3C Flexbox §4.1, D-07).
fn resolve_abs_static_pos(
  container_style : @style.BoxStyle,
  c_style : @style.BoxStyle,
  axis : FlexAxis,
  c_margins : ResolvedMargins,
  fw : Double,
  fh : Double,
  content_main_start : Double,
  content_cross_start : Double,
  container_inner_main : Double,
  container_inner_cross : Double,
) -> (Double, Double) {
  let item_main = axis.main_val(fw, fh)
  let item_cross = axis.cross_val(fw, fh)

  // Main axis: align via container's justify_content (respecting Reverse)
  let m_main_start = c_margins.main_start(axis)
  let m_main_sum = c_margins.main_sum(axis)
  let free_main = container_inner_main - item_main - m_main_sum
  let (init_main, _) = justify_offsets(
    container_style.justify_content(),
    free_main,
    1,
  )
  let static_main = axis.phys_main_pos(
    content_main_start,
    container_inner_main,
    init_main + m_main_start,
    item_main,
  )

  // Cross axis: align via align_self.resolve(container.align_items)
  // (respecting WrapReverse)
  let m_cross_start = c_margins.cross_start(axis)
  let m_cross_end = c_margins.cross_end(axis)
  let m_cross_sum = c_margins.cross_sum(axis)
  let free_cross = container_inner_cross - item_cross - m_cross_sum
  let resolved_align = c_style
    .align_self()
    .resolve(container_style.align_items())
  let in_line_cross = match resolved_align {
    @style.AlignItems::FlexStart
    | @style.AlignItems::Stretch
    | @style.AlignItems::Baseline => m_cross_start
    @style.AlignItems::FlexEnd =>
      container_inner_cross - item_cross - m_cross_end
    @style.AlignItems::Center => m_cross_start + free_cross * 0.5
  }
  let static_cross = axis.phys_cross_item_pos(
    content_cross_start, container_inner_cross, in_line_cross, item_cross,
  )

  axis.to_wh(static_main, static_cross)
}

///|
/// Lays out all `Position::Absolute` children of a flex container during
/// `PerformLayout` and folds their unclipped overflow extents into
/// `(content_w, content_h)` (D-07).
fn layout_absolute_children(
  ctx : @tree.LayoutContext,
  abs_children : Array[@geom.LayoutNodeId],
  container_style : @style.BoxStyle,
  geom : ContainerGeometry,
  axis : FlexAxis,
  outer_w : Double,
  outer_h : Double,
  container_inner_main : Double,
  container_inner_cross : Double,
  content_main_start : Double,
  content_cross_start : Double,
  content_w : Double,
  content_h : Double,
) -> (Double, Double) {
  let cb_origin_x = geom.brd.left()
  let cb_origin_y = geom.brd.top()
  let cb_w = max_double(0.0, outer_w - geom.brd.horizontal_sum())
  let cb_h = max_double(0.0, outer_h - geom.brd.vertical_sum())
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
    let c_margins = resolve_margin_edges(c_style.margin(), cb_w)
    let c_box = c_style.box_sizing()
    let c_aspect = c_style.aspect_ratio()

    let inset = c_style.inset()
    let left = inset.left.resolve(cb_w)
    let right = inset.right.resolve(cb_w)
    let top = inset.top.resolve(cb_h)
    let bottom = inset.bottom.resolve(cb_h)

    let raw_min_w = resolve_dim_border_box(
      c_style.min_width(),
      Some(cb_w),
      c_h_inset,
      c_box,
    )
    let raw_max_w = resolve_dim_border_box(
      c_style.max_width(),
      Some(cb_w),
      c_h_inset,
      c_box,
    )
    let raw_min_h = resolve_dim_border_box(
      c_style.min_height(),
      Some(cb_h),
      c_v_inset,
      c_box,
    )
    let raw_max_h = resolve_dim_border_box(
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

    let mut eff_min_w = raw_min_w
    let mut eff_max_w = raw_max_w
    let mut eff_min_h = raw_min_h
    let mut eff_max_h = raw_max_h

    // Step 1: Explicit width/height
    let mut kw : Double? = match style_w {
      Some(w) => Some(clamp_border_box(w, raw_min_w, raw_max_w, c_h_inset))
      None => None
    }
    let mut kh : Double? = match style_h {
      Some(h) => Some(clamp_border_box(h, raw_min_h, raw_max_h, c_v_inset))
      None => None
    }

    // Step 2: Opposite-edge inset stretching when style size is Auto (D-07)
    let non_auto_mx = c_margins.left + c_margins.right
    let non_auto_my = c_margins.top + c_margins.bottom
    if kw is None {
      match (left, right) {
        (Some(l), Some(r)) => {
          let stretched = cb_w - l - r - non_auto_mx
          kw = Some(
            clamp_border_box(stretched, raw_min_w, raw_max_w, c_h_inset),
          )
        }
        _ => ()
      }
    }
    if kh is None {
      match (top, bottom) {
        (Some(t), Some(b)) => {
          let stretched = cb_h - t - b - non_auto_my
          kh = Some(
            clamp_border_box(stretched, raw_min_h, raw_max_h, c_v_inset),
          )
        }
        _ => ()
      }
    }

    // Step 3: aspect_ratio cross-axis derivation & transferred min/max (D-03)
    match c_aspect {
      Some(ratio) =>
        match (kw, kh) {
          (Some(w), None) => {
            let derived_h = height_from_width(
              w, ratio, c_box, c_h_inset, c_v_inset,
            )
            kh = Some(
              clamp_border_box(derived_h, raw_min_h, raw_max_h, c_v_inset),
            )
          }
          (None, Some(h)) => {
            let derived_w = width_from_height(
              h, ratio, c_box, c_h_inset, c_v_inset,
            )
            kw = Some(
              clamp_border_box(derived_w, raw_min_w, raw_max_w, c_h_inset),
            )
          }
          (None, None) => {
            let eff_raw_max_w = effective_max_opt(raw_min_w, raw_max_w)
            let eff_raw_max_h = effective_max_opt(raw_min_h, raw_max_h)
            let t_min_w = match raw_min_h {
              Some(mh) =>
                Some(width_from_height(mh, ratio, c_box, c_h_inset, c_v_inset))
              None => None
            }
            let t_max_w = match eff_raw_max_h {
              Some(xh) =>
                Some(width_from_height(xh, ratio, c_box, c_h_inset, c_v_inset))
              None => None
            }
            let t_min_h = match raw_min_w {
              Some(mw) =>
                Some(height_from_width(mw, ratio, c_box, c_h_inset, c_v_inset))
              None => None
            }
            let t_max_h = match eff_raw_max_w {
              Some(xw) =>
                Some(height_from_width(xw, ratio, c_box, c_h_inset, c_v_inset))
              None => None
            }
            let (cw_min, cw_max) = combine_transferred_min_max(
              raw_min_w, raw_max_w, t_min_w, t_max_w,
            )
            let (ch_min, ch_max) = combine_transferred_min_max(
              raw_min_h, raw_max_h, t_min_h, t_max_h,
            )
            eff_min_w = cw_min
            eff_max_w = cw_max
            eff_min_h = ch_min
            eff_max_h = ch_max
          }
          (Some(_), Some(_)) => ()
        }
      None => ()
    }

    // Step 4: Intrinsic probe for any remaining indefinite axis
    let child_leaf = is_text_leaf(ctx, child_id)
    if kw is None || kh is None {
      let kw_was_none = kw is None
      let kh_was_none = kh is None
      let cap_max_w = effective_max_opt(eff_min_w, eff_max_w)
      let cap_max_h = effective_max_opt(eff_min_h, eff_max_h)
      let probe_avail_w = match kw {
        Some(w) => @style.AvailableSpace::definite(w)
        None =>
          abs_imcb_avail(
            cb_w, left, right, non_auto_mx, eff_min_w, cap_max_w, c_h_inset,
          )
      }
      let probe_avail_h = match kh {
        Some(h) => @style.AvailableSpace::definite(h)
        None =>
          if child_leaf {
            @style.AvailableSpace::max_content()
          } else {
            abs_imcb_avail(
              cb_h, top, bottom, non_auto_my, eff_min_h, cap_max_h, c_v_inset,
            )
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
      let probed_w = probed.size().width()
      let probed_h = probed.size().height()
      if kw_was_none {
        kw = Some(clamp_border_box(probed_w, eff_min_w, eff_max_w, c_h_inset))
      }
      if kh_was_none {
        match (c_aspect, kw_was_none, kw) {
          (Some(ratio), true, Some(cw)) if cw > c_h_inset => {
            let derived_h = height_from_width(
              cw, ratio, c_box, c_h_inset, c_v_inset,
            )
            kh = Some(
              clamp_border_box(derived_h, eff_min_h, eff_max_h, c_v_inset),
            )
          }
          (Some(ratio), true, _) => {
            let ch = clamp_border_box(probed_h, eff_min_h, eff_max_h, c_v_inset)
            kh = Some(ch)
            if ch > c_v_inset {
              let derived_w = width_from_height(
                ch, ratio, c_box, c_h_inset, c_v_inset,
              )
              kw = Some(
                clamp_border_box(derived_w, eff_min_w, eff_max_w, c_h_inset),
              )
            }
          }
          _ => {
            let cw = kw.unwrap_or(probed_w)
            let need_height_reprobe = if kw_was_none {
              if child_leaf {
                match probe_avail_w {
                  @style.AvailableSpace::Definite(aw) =>
                    cw > aw + 1.0e-6 || cw < probed_w - 1.0e-6
                  _ => cw < probed_w - 1.0e-6
                }
              } else {
                abs_double(cw - probed_w) > 1.0e-6
              }
            } else {
              false
            }
            if need_height_reprobe {
              let reprobed = ctx.compute_child(
                child_id,
                @tree.LayoutInput::new(
                  run_mode=@tree.RunMode::ComputeSize,
                  sizing_mode=@tree.SizingMode::ContentSize,
                  known_width=Some(cw),
                  known_height=None,
                  parent_width=Some(cb_w),
                  parent_height=Some(cb_h),
                  available_width=@style.AvailableSpace::definite(cw),
                  available_height=probe_avail_h,
                ),
              )
              kh = Some(
                clamp_border_box(
                  reprobed.size().height(),
                  eff_min_h,
                  eff_max_h,
                  c_v_inset,
                ),
              )
            } else {
              kh = Some(
                clamp_border_box(probed_h, eff_min_h, eff_max_h, c_v_inset),
              )
            }
          }
        }
      }
    }

    let fw = kw.unwrap_or(c_h_inset)
    let fh = kh.unwrap_or(c_v_inset)

    // Step 5: Compute final (x, y) via inset / auto-margin / static fallback
    let (static_x, static_y) = resolve_abs_static_pos(
      container_style, c_style, axis, c_margins, fw, fh, content_main_start, content_cross_start,
      container_inner_main, container_inner_cross,
    )
    let x = resolve_abs_axis_pos(
      cb_origin_x,
      cb_w,
      left,
      right,
      fw,
      c_margins.left,
      c_margins.right,
      c_margins.left_auto,
      c_margins.right_auto,
      static_x,
    )
    let y = resolve_abs_axis_pos(
      cb_origin_y,
      cb_h,
      top,
      bottom,
      fh,
      c_margins.top,
      c_margins.bottom,
      c_margins.top_auto,
      c_margins.bottom_auto,
      static_y,
    )

    // Step 6: PerformLayout & commit position + overflow content_size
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
    ctx.set_child_position(child_id, @geom.Point::new(x, y))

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
    max_cw = max_double(max_cw, max_double(0.0, x - geom.brd.left() + eff_w))
    max_ch = max_double(max_ch, max_double(0.0, y - geom.brd.top() + eff_h))
  }

  (max_cw, max_ch)
}
