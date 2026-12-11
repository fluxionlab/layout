///|
/// Container geometry resolution, FlexItem initialization (W3C §9.2 & §4.5),
/// line collection (W3C §9.3), and flexible length freeze loop (W3C §9.7).

///|
priv struct ContainerGeometry {
  pad : @geom.Edges
  brd : @geom.Edges
  h_inset : Double
  v_inset : Double
  node_outer_w : Double?
  node_outer_h : Double?
  node_inner_w : Double?
  node_inner_h : Double?
  node_inner_main : Double?
  node_inner_cross : Double?
  min_inner_main : Double?
  max_inner_main : Double?
  min_inner_cross : Double?
  max_inner_cross : Double?
  avail_inner_main : @style.AvailableSpace
  avail_inner_cross : @style.AvailableSpace
  main_gap : Double
  cross_gap : Double
}

///|
fn resolve_container_geometry(
  style : @style.BoxStyle,
  input : @tree.LayoutInput,
  axis : FlexAxis,
) -> ContainerGeometry {
  let pct_base_w = input.parent_width().unwrap_or(0.0)
  let pad = resolve_lp_edges(style.padding(), pct_base_w)
  let brd = resolve_lp_edges(style.border(), pct_base_w)
  let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
  let v_inset = pad.vertical_sum() + brd.vertical_sum()
  let box_sizing = style.box_sizing()
  let inherent = input.sizing_mode() == @tree.SizingMode::InherentSize

  let raw_min_w : Double? = if inherent {
    resolve_dim_border_box(
      style.min_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let raw_max_w : Double? = if inherent {
    resolve_dim_border_box(
      style.max_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let raw_min_h : Double? = if inherent {
    resolve_dim_border_box(
      style.min_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }
  let raw_max_h : Double? = if inherent {
    resolve_dim_border_box(
      style.max_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }

  let mut min_w = raw_min_w
  let mut max_w = raw_max_w
  let mut min_h = raw_min_h
  let mut max_h = raw_max_h

  let mut node_outer_w : Double? = match input.known_width() {
    Some(kw) => Some(max_double(0.0, @geom.sanitize_finite(kw)))
    None =>
      if inherent {
        match
          resolve_dim_border_box(
            style.width(),
            input.parent_width(),
            h_inset,
            box_sizing,
          ) {
          Some(sw) => Some(clamp_border_box(sw, min_w, max_w, h_inset))
          None => None
        }
      } else {
        None
      }
  }
  let mut node_outer_h : Double? = match input.known_height() {
    Some(kh) => Some(max_double(0.0, @geom.sanitize_finite(kh)))
    None =>
      if inherent {
        match
          resolve_dim_border_box(
            style.height(),
            input.parent_height(),
            v_inset,
            box_sizing,
          ) {
          Some(sh) => Some(clamp_border_box(sh, min_h, max_h, v_inset))
          None => None
        }
      } else {
        None
      }
  }

  if inherent {
    match style.aspect_ratio() {
      Some(ratio) =>
        match (node_outer_w, node_outer_h) {
          (Some(w), None) => {
            let derived_h = height_from_width(
              w, ratio, box_sizing, h_inset, v_inset,
            )
            node_outer_h = Some(
              clamp_border_box(derived_h, min_h, max_h, v_inset),
            )
          }
          (None, Some(h)) => {
            let derived_w = width_from_height(
              h, ratio, box_sizing, h_inset, v_inset,
            )
            node_outer_w = Some(
              clamp_border_box(derived_w, min_w, max_w, h_inset),
            )
          }
          (None, None) => {
            let eff_raw_max_w = effective_max_opt(raw_min_w, raw_max_w)
            let eff_raw_max_h = effective_max_opt(raw_min_h, raw_max_h)
            let t_min_w = match raw_min_h {
              Some(mh) =>
                Some(width_from_height(mh, ratio, box_sizing, h_inset, v_inset))
              None => None
            }
            let t_max_w = match eff_raw_max_h {
              Some(xh) =>
                Some(width_from_height(xh, ratio, box_sizing, h_inset, v_inset))
              None => None
            }
            let t_min_h = match raw_min_w {
              Some(mw) =>
                Some(height_from_width(mw, ratio, box_sizing, h_inset, v_inset))
              None => None
            }
            let t_max_h = match eff_raw_max_w {
              Some(xw) =>
                Some(height_from_width(xw, ratio, box_sizing, h_inset, v_inset))
              None => None
            }
            let (cw_min, cw_max) = combine_transferred_min_max(
              raw_min_w, raw_max_w, t_min_w, t_max_w,
            )
            let (ch_min, ch_max) = combine_transferred_min_max(
              raw_min_h, raw_max_h, t_min_h, t_max_h,
            )
            min_w = cw_min
            max_w = cw_max
            min_h = ch_min
            max_h = ch_max
          }
          (Some(_), Some(_)) => ()
        }
      None => ()
    }
  }

  let eff_max_w = effective_max_opt(min_w, max_w)
  let eff_max_h = effective_max_opt(min_h, max_h)

  let avail_inner_w = inner_available_space(
    node_outer_w,
    eff_max_w,
    input.available_width(),
    h_inset,
  )
  let avail_inner_h = inner_available_space(
    node_outer_h,
    eff_max_h,
    input.available_height(),
    v_inset,
  )

  let node_inner_w : Double? = match node_outer_w {
    Some(w) => Some(max_double(0.0, w - h_inset))
    None => None
  }
  let node_inner_h : Double? = match node_outer_h {
    Some(h) => Some(max_double(0.0, h - v_inset))
    None => None
  }

  let min_inner_w : Double? = match min_w {
    Some(v) => Some(max_double(0.0, v - h_inset))
    None => None
  }
  let max_inner_w : Double? = match eff_max_w {
    Some(v) => Some(max_double(0.0, v - h_inset))
    None => None
  }
  let min_inner_h : Double? = match min_h {
    Some(v) => Some(max_double(0.0, v - v_inset))
    None => None
  }
  let max_inner_h : Double? = match eff_max_h {
    Some(v) => Some(max_double(0.0, v - v_inset))
    None => None
  }

  let col_gap = max_double(
    0.0,
    style.column_gap().resolve(node_inner_w.unwrap_or(0.0)),
  )
  let row_gap = max_double(
    0.0,
    style.row_gap().resolve(node_inner_h.unwrap_or(0.0)),
  )

  {
    pad,
    brd,
    h_inset,
    v_inset,
    node_outer_w,
    node_outer_h,
    node_inner_w,
    node_inner_h,
    node_inner_main: axis.main_opt(node_inner_w, node_inner_h),
    node_inner_cross: axis.cross_opt(node_inner_w, node_inner_h),
    min_inner_main: axis.main_opt(min_inner_w, min_inner_h),
    max_inner_main: axis.main_opt(max_inner_w, max_inner_h),
    min_inner_cross: axis.cross_opt(min_inner_w, min_inner_h),
    max_inner_cross: axis.cross_opt(max_inner_w, max_inner_h),
    avail_inner_main: axis.main_avail(avail_inner_w, avail_inner_h),
    avail_inner_cross: axis.cross_avail(avail_inner_w, avail_inner_h),
    main_gap: axis.main_val(col_gap, row_gap),
    cross_gap: axis.cross_val(col_gap, row_gap),
  }
}

///|
/// Probes a child's intrinsic content size via `ComputeSize(ContentSize)`.
///
/// Enforces D-08: for any text leaf (`child_count == 0 && is_text_node &&
/// text_style is Some(_)`), whenever `known_height` is `None`,
/// `available_height` is forced to `MaxContent` so subsequent `PerformLayout`
/// passes hit `@text.MeasureCache` across all `final_h >= actual_h` outcomes.
fn probe_child_size(
  ctx : @tree.LayoutContext,
  child_id : @geom.LayoutNodeId,
  child_is_text_leaf : Bool,
  axis : FlexAxis,
  known_main : Double?,
  known_cross : Double?,
  cb_w : Double?,
  cb_h : Double?,
  avail_main : @style.AvailableSpace,
  avail_cross : @style.AvailableSpace,
) -> @tree.LayoutOutput {
  let (known_w, known_h) = axis.to_wh_opt(known_main, known_cross)
  let (avail_w, raw_avail_h) = axis.to_wh_avail(avail_main, avail_cross)
  let avail_h = if child_is_text_leaf && known_h is None {
    @style.AvailableSpace::max_content()
  } else {
    raw_avail_h
  }
  ctx.compute_child(
    child_id,
    @tree.LayoutInput::new(
      run_mode=@tree.RunMode::ComputeSize,
      sizing_mode=@tree.SizingMode::ContentSize,
      known_width=known_w,
      known_height=known_h,
      parent_width=cb_w,
      parent_height=cb_h,
      available_width=avail_w,
      available_height=avail_h,
    ),
  )
}

///|
priv struct FlexItem {
  id : @geom.LayoutNodeId
  dom_index : Int32
  order : Int32
  style : @style.BoxStyle
  is_text_leaf : Bool
  pad : @geom.Edges
  brd : @geom.Edges
  h_inset : Double
  v_inset : Double
  main_inset : Double
  cross_inset : Double
  margins : ResolvedMargins
  margin_main_start : Double
  margin_main_end : Double
  margin_main_start_auto : Bool
  margin_main_end_auto : Bool
  margin_main_sum : Double
  margin_cross_start : Double
  margin_cross_end : Double
  margin_cross_start_auto : Bool
  margin_cross_end_auto : Bool
  margin_cross_sum : Double
  flex_grow : Double
  flex_shrink : Double
  box_sizing : @style.BoxSizing
  aspect_ratio : Double?
  resolved_align : @style.AlignItems
  style_cross : Double?
  min_cross : Double?
  max_cross : Double?
  definite_cross : Double?
  can_stretch_cross : Bool
  probe_avail_cross : @style.AvailableSpace
  flex_base_size : Double
  mut min_main : Double
  eff_max_main : Double?
  spec_or_trans_min : Double?
  mut needs_lazy_min : Bool
  hypothetical_main : Double
  outer_hypothetical_main : Double
  is_leaf : Bool
  cached_leaf_probe_out : @tree.LayoutOutput?
  mut target_main : Double
  mut hypothetical_cross : Double
  mut target_cross : Double
  mut probed_baseline : Double?
  mut final_baseline : Double?
  mut final_content_size : @geom.Size
  mut phys_main : Double
  mut phys_cross : Double
}

///|
priv struct FlexLine {
  start : Int32
  end : Int32
  mut cross_size : Double
  mut max_ascent : Double
  mut max_descent : Double
  mut has_baseline : Bool
  mut phys_cross_start : Double
}

///|
fn FlexLine::new(start : Int32, end : Int32) -> FlexLine {
  {
    start,
    end,
    cross_size: 0.0,
    max_ascent: 0.0,
    max_descent: 0.0,
    has_baseline: false,
    phys_cross_start: 0.0,
  }
}

///|
/// Computes W3C §4.5 automatic content minimum size (orthogonal to the
/// authoritative explicit/transferred `base_min_main` floor).
fn compute_auto_min_size(
  spec_or_trans : Double?,
  content_min : Double,
  eff_max_main : Double?,
  main_inset : Double,
) -> Double {
  let content_capped = match eff_max_main {
    Some(hi) => min_double(content_min, hi)
    None => content_min
  }
  let raw_auto = match spec_or_trans {
    Some(s) => min_double(s, content_capped)
    None => content_capped
  }
  let bounded = match eff_max_main {
    Some(hi) => min_double(raw_auto, hi)
    None => raw_auto
  }
  max_double(main_inset, bounded)
}

///|
/// Collects visible in-flow flex items (sorted stably by `(order, dom_index)`)
/// and separates `Position::Absolute` children, computing W3C §9.2 flex base
/// sizes, §4.5 automatic minimum sizes (with lazy `MinContent` deferral), and
/// hypothetical main sizes.
fn collect_and_size_items(
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  container_style : @style.BoxStyle,
  geom : ContainerGeometry,
  axis : FlexAxis,
) -> (Array[FlexItem], Array[@geom.LayoutNodeId]) {
  let flex_items : Array[FlexItem] = []
  let abs_children : Array[@geom.LayoutNodeId] = []
  let container_align = container_style.align_items()
  let single_line = container_style.flex_wrap() == @style.FlexWrap::NoWrap
  let cb_w = geom.node_inner_w
  let cb_h = geom.node_inner_h
  let pct_base_w = cb_w.unwrap_or(0.0)
  let cb_main = axis.main_opt(cb_w, cb_h)
  let mut dom_index = 0

  ctx.for_each_child(node_id, fn(child_id) {
    let cur_index = dom_index
    dom_index = dom_index + 1
    let c_style = match ctx.style(child_id) {
      Some(s) => s
      None => return
    }
    if c_style.display() == @style.Display::None {
      return
    }
    if c_style.position() == @style.Position::Absolute {
      abs_children.push(child_id)
      return
    }

    let c_pad = resolve_lp_edges(c_style.padding(), pct_base_w)
    let c_brd = resolve_lp_edges(c_style.border(), pct_base_w)
    let c_h_inset = c_pad.horizontal_sum() + c_brd.horizontal_sum()
    let c_v_inset = c_pad.vertical_sum() + c_brd.vertical_sum()
    let c_main_inset = axis.main_val(c_h_inset, c_v_inset)
    let c_cross_inset = axis.cross_val(c_h_inset, c_v_inset)

    let margins = resolve_margin_edges(c_style.margin(), pct_base_w)
    let margin_main_start = margins.main_start(axis)
    let margin_main_end = margins.main_end(axis)
    let margin_main_start_auto = margins.main_start_auto(axis)
    let margin_main_end_auto = margins.main_end_auto(axis)
    let margin_main_sum = margins.main_sum(axis)
    let margin_cross_start = margins.cross_start(axis)
    let margin_cross_end = margins.cross_end(axis)
    let margin_cross_start_auto = margins.cross_start_auto(axis)
    let margin_cross_end_auto = margins.cross_end_auto(axis)
    let margin_cross_sum = margins.cross_sum(axis)

    let c_box_sizing = c_style.box_sizing()
    let c_aspect = c_style.aspect_ratio()
    let resolved_align = c_style.align_self().resolve(container_align)

    let raw_style_w = resolve_dim_border_box(
      c_style.width(),
      cb_w,
      c_h_inset,
      c_box_sizing,
    )
    let raw_min_w = resolve_dim_border_box(
      c_style.min_width(),
      cb_w,
      c_h_inset,
      c_box_sizing,
    )
    let raw_max_w = resolve_dim_border_box(
      c_style.max_width(),
      cb_w,
      c_h_inset,
      c_box_sizing,
    )
    let raw_style_h = resolve_dim_border_box(
      c_style.height(),
      cb_h,
      c_v_inset,
      c_box_sizing,
    )
    let raw_min_h = resolve_dim_border_box(
      c_style.min_height(),
      cb_h,
      c_v_inset,
      c_box_sizing,
    )
    let raw_max_h = resolve_dim_border_box(
      c_style.max_height(),
      cb_h,
      c_v_inset,
      c_box_sizing,
    )

    let style_main = axis.main_opt(raw_style_w, raw_style_h)
    let explicit_min_main = axis.main_opt(raw_min_w, raw_min_h)
    let explicit_max_main = axis.main_opt(raw_max_w, raw_max_h)
    let style_cross = axis.cross_opt(raw_style_w, raw_style_h)
    let explicit_min_cross = axis.cross_opt(raw_min_w, raw_min_h)
    let explicit_max_cross = axis.cross_opt(raw_max_w, raw_max_h)
    let resolved_basis = resolve_dim_border_box(
      c_style.flex_basis(),
      cb_main,
      c_main_inset,
      c_box_sizing,
    )

    let eff_max_cross = effective_max_opt(
      explicit_min_cross, explicit_max_cross,
    )
    let indefinite_both = style_main is None && style_cross is None
    let (transferred_min_main, transferred_max_main) = match c_aspect {
      Some(r) =>
        (
          match explicit_min_cross {
            Some(mc) =>
              Some(
                main_from_cross(
                  mc,
                  r,
                  axis.is_row,
                  c_box_sizing,
                  c_h_inset,
                  c_v_inset,
                ),
              )
            None => None
          },
          match eff_max_cross {
            Some(xc) =>
              Some(
                main_from_cross(
                  xc,
                  r,
                  axis.is_row,
                  c_box_sizing,
                  c_h_inset,
                  c_v_inset,
                ),
              )
            None => None
          },
        )
      None => (None, None)
    }

    let (eff_explicit_min_main, eff_max_main) = if indefinite_both {
      combine_transferred_min_max(
        explicit_min_main, explicit_max_main, transferred_min_main, transferred_max_main,
      )
    } else {
      (explicit_min_main, explicit_max_main)
    }

    let can_stretch_cross = resolved_align == @style.AlignItems::Stretch &&
      style_cross is None &&
      !margin_cross_start_auto &&
      !margin_cross_end_auto

    let definite_cross : Double? = match style_cross {
      Some(sc) =>
        Some(
          clamp_border_box(
            sc, explicit_min_cross, explicit_max_cross, c_cross_inset,
          ),
        )
      None =>
        if single_line && can_stretch_cross {
          match geom.node_inner_cross {
            Some(nic) =>
              Some(
                clamp_border_box(
                  nic - margin_cross_sum,
                  explicit_min_cross,
                  explicit_max_cross,
                  c_cross_inset,
                ),
              )
            None => None
          }
        } else {
          None
        }
    }

    let probe_avail_cross : @style.AvailableSpace = match definite_cross {
      Some(dc) => @style.AvailableSpace::definite(dc)
      None =>
        cap_available_space(
          subtract_margin_from_avail(geom.avail_inner_cross, margin_cross_sum),
          eff_max_cross,
        )
    }

    let child_is_leaf = ctx.child_count(child_id) == 0
    let child_is_text_leaf = child_is_leaf &&
      ctx.is_text_node(child_id) &&
      ctx.text_style(child_id) is Some(_)

    // W3C §9.2.3: Determine Flex Base Size
    let mut flex_base_size = c_main_inset
    let mut cached_leaf_probe_out : @tree.LayoutOutput? = None
    let mut base_from_min_content = false
    let mut base_from_max_content = false
    let mut base_from_definite_basis = false
    let mut base_from_style_main = false
    let mut base_from_aspect_ratio = false

    // W3C §9.2.3: Only `flex_basis: Auto` falls back to `style_main`; an
    // unresolvable percentage `flex_basis` resolves as `content`.
    let fallback_style_main = if c_style.flex_basis().is_auto() {
      style_main
    } else {
      None
    }

    match resolved_basis {
      Some(fb) => {
        flex_base_size = max_double(c_main_inset, fb)
        base_from_definite_basis = true
      }
      None =>
        match fallback_style_main {
          Some(sm) => {
            flex_base_size = max_double(c_main_inset, sm)
            base_from_style_main = true
          }
          None =>
            match (c_aspect, definite_cross) {
              (Some(r), Some(dc)) => {
                flex_base_size = max_double(
                  c_main_inset,
                  main_from_cross(
                    dc,
                    r,
                    axis.is_row,
                    c_box_sizing,
                    c_h_inset,
                    c_v_inset,
                  ),
                )
                base_from_aspect_ratio = true
              }
              _ => {
                let probe_avail_main = match geom.avail_inner_main {
                  @style.AvailableSpace::MinContent =>
                    @style.AvailableSpace::min_content()
                  _ => @style.AvailableSpace::max_content()
                }
                let out = probe_child_size(
                  ctx,
                  child_id,
                  child_is_text_leaf,
                  axis,
                  None,
                  definite_cross,
                  cb_w,
                  cb_h,
                  probe_avail_main,
                  probe_avail_cross,
                )
                let measured_main = axis.main_val(
                  out.size().width(),
                  out.size().height(),
                )
                flex_base_size = max_double(c_main_inset, measured_main)
                // Structural guard (DEF-03): only cache `known_main = None`
                // probe outputs for leaf nodes (`child_count == 0`). Non-empty
                // containers may contain percentage-sized descendants whose
                // cross size and baseline change once `known_main` is definite.
                if child_is_leaf {
                  cached_leaf_probe_out = Some(out)
                }
                if probe_avail_main is @style.AvailableSpace::MinContent {
                  base_from_min_content = true
                } else {
                  base_from_max_content = true
                }
              }
            }
        }
    }

    // W3C §4.5: Automatic Minimum Size with lazy MinContent deferral (D-04)
    let main_overflow = if axis.is_row {
      c_style.overflow().x
    } else {
      c_style.overflow().y
    }
    let spec_or_trans_min : Double? = match style_main {
      Some(sm) => Some(sm)
      None =>
        match (c_aspect, definite_cross) {
          (Some(r), Some(dc)) =>
            Some(
              main_from_cross(
                dc,
                r,
                axis.is_row,
                c_box_sizing,
                c_h_inset,
                c_v_inset,
              ),
            )
          _ => None
        }
    }

    // Structural single-authority minimum floor (DEF-02): explicit `min_main`
    // and aspect-ratio-transferred `min_cross` (already capped by explicit
    // `max_main` in `eff_explicit_min_main`) apply uniformly across ALL
    // `Overflow` modes and `flex_basis` forms; W3C §4.5 automatic minimum size
    // is composed orthogonally via `max(base_min_main, auto_min)`.
    let base_min_main = max_double(
      c_main_inset,
      eff_explicit_min_main.unwrap_or(c_main_inset),
    )
    let mut min_main = base_min_main
    let mut needs_lazy_min = false

    if explicit_min_main is None && main_overflow == @style.Overflow::Visible {
      if base_from_min_content {
        let auto_min = compute_auto_min_size(
          spec_or_trans_min, flex_base_size, eff_max_main, c_main_inset,
        )
        min_main = max_double(base_min_main, auto_min)
      } else if base_from_max_content ||
        base_from_style_main ||
        base_from_aspect_ratio {
        // auto_min <= flex_base_size is mathematically guaranteed, so defer
        // `MinContent` probing until §9.7 if this line actually shrinks.
        needs_lazy_min = true
      } else if base_from_definite_basis {
        let can_defer = match spec_or_trans_min {
          Some(s) => s <= flex_base_size
          None => false
        }
        if can_defer {
          needs_lazy_min = true
        } else {
          let min_out = probe_child_size(
            ctx,
            child_id,
            child_is_text_leaf,
            axis,
            None,
            definite_cross,
            cb_w,
            cb_h,
            @style.AvailableSpace::min_content(),
            probe_avail_cross,
          )
          let content_min = max_double(
            c_main_inset,
            axis.main_val(min_out.size().width(), min_out.size().height()),
          )
          let auto_min = compute_auto_min_size(
            spec_or_trans_min, content_min, eff_max_main, c_main_inset,
          )
          min_main = max_double(base_min_main, auto_min)
        }
      }
    }

    let hypothetical_main = clamp_border_box(
      flex_base_size,
      Some(min_main),
      eff_max_main,
      c_main_inset,
    )
    let outer_hypothetical_main = hypothetical_main + margin_main_sum

    let initial_probed_bl : Double? = match cached_leaf_probe_out {
      Some(out) => out.first_baseline()
      None => None
    }

    flex_items.push({
      id: child_id,
      dom_index: cur_index,
      order: c_style.order(),
      style: c_style,
      is_text_leaf: child_is_text_leaf,
      pad: c_pad,
      brd: c_brd,
      h_inset: c_h_inset,
      v_inset: c_v_inset,
      main_inset: c_main_inset,
      cross_inset: c_cross_inset,
      margins,
      margin_main_start,
      margin_main_end,
      margin_main_start_auto,
      margin_main_end_auto,
      margin_main_sum,
      margin_cross_start,
      margin_cross_end,
      margin_cross_start_auto,
      margin_cross_end_auto,
      margin_cross_sum,
      flex_grow: c_style.flex_grow(),
      flex_shrink: c_style.flex_shrink(),
      box_sizing: c_box_sizing,
      aspect_ratio: c_aspect,
      resolved_align,
      style_cross,
      min_cross: explicit_min_cross,
      max_cross: explicit_max_cross,
      definite_cross,
      can_stretch_cross,
      probe_avail_cross,
      flex_base_size,
      min_main,
      eff_max_main,
      spec_or_trans_min,
      needs_lazy_min,
      hypothetical_main,
      outer_hypothetical_main,
      is_leaf: child_is_leaf,
      cached_leaf_probe_out,
      target_main: hypothetical_main,
      hypothetical_cross: c_cross_inset,
      target_cross: c_cross_inset,
      probed_baseline: initial_probed_bl,
      final_baseline: None,
      final_content_size: @geom.Size::zero(),
      phys_main: 0.0,
      phys_cross: 0.0,
    })
  })

  // Stable order sort by `(order, dom_index)` without Int32 subtraction overflow
  flex_items.sort_by(fn(a, b) {
    if a.order != b.order {
      if a.order < b.order {
        -1
      } else {
        1
      }
    } else if a.dom_index < b.dom_index {
      -1
    } else if a.dom_index > b.dom_index {
      1
    } else {
      0
    }
  })

  (flex_items, abs_children)
}

///|
/// W3C §9.3: Collects flex items into one or more flex lines.
fn collect_flex_lines(
  items : Array[FlexItem],
  flex_wrap : @style.FlexWrap,
  avail_inner_main : @style.AvailableSpace,
  main_gap : Double,
) -> Array[FlexLine] {
  let n = items.length()
  if n == 0 {
    return []
  }
  let lines : Array[FlexLine] = []
  if flex_wrap == @style.FlexWrap::NoWrap {
    lines.push(FlexLine::new(0, n))
    return lines
  }
  match avail_inner_main {
    @style.AvailableSpace::MaxContent => lines.push(FlexLine::new(0, n))
    @style.AvailableSpace::MinContent =>
      for i = 0; i < n; i = i + 1 {
        lines.push(FlexLine::new(i, i + 1))
      }
    @style.AvailableSpace::Definite(limit) => {
      let mut line_start = 0
      let mut line_main = 0.0
      for i = 0; i < n; i = i + 1 {
        let item_outer = items[i].outer_hypothetical_main
        if i == line_start {
          line_main = item_outer
        } else {
          let next_main = line_main + main_gap + item_outer
          if next_main > limit + 1.0e-6 {
            lines.push(FlexLine::new(line_start, i))
            line_start = i
            line_main = item_outer
          } else {
            line_main = next_main
          }
        }
      }
      lines.push(FlexLine::new(line_start, n))
    }
  }
  lines
}

///|
/// Computes the unified §9.7 target inner main size for single-line and
/// multi-line containers (D-04, B-02).
fn compute_target_main(
  lines : Array[FlexLine],
  items : Array[FlexItem],
  geom : ContainerGeometry,
) -> Double {
  match geom.node_inner_main {
    Some(m) => m
    None => {
      let mut max_line_hyp = 0.0
      for line in lines {
        let count = line.end - line.start
        let mut span = if count > 1 {
          geom.main_gap * (count - 1).to_double()
        } else {
          0.0
        }
        for i = line.start; i < line.end; i = i + 1 {
          span = span + items[i].outer_hypothetical_main
        }
        if span > max_line_hyp {
          max_line_hyp = span
        }
      }
      let upper_cap : Double? = match geom.avail_inner_main {
        @style.AvailableSpace::Definite(lim) =>
          min_opt(geom.max_inner_main, Some(lim))
        @style.AvailableSpace::MaxContent | @style.AvailableSpace::MinContent =>
          geom.max_inner_main
      }
      max_double(0.0, clamp_opt(max_line_hyp, geom.min_inner_main, upper_cap))
    }
  }
}

///|
/// Pure W3C §9.7 freeze-loop item descriptor (used both by the solver and by
/// direct whitebox boundary tests).
priv struct FlexFreezeSpec {
  flex_base_size : Double
  hypothetical_main : Double
  min_main : Double
  max_main : Double?
  main_inset : Double
  margin_main_sum : Double
  flex_grow : Double
  flex_shrink : Double
  mut frozen : Bool
  mut violation : Double
  mut target_main : Double
}

///|
/// Executes W3C CSS Flexbox Level 1 §9.7 Resolving Flexible Lengths on a
/// single flex line (D-05, N-02).
fn solve_flex_line_freeze_loop(
  specs : Array[FlexFreezeSpec],
  target_main : Double,
  line_gaps : Double,
) -> Unit {
  let count = specs.length()
  if count == 0 {
    return
  }

  let mut sum_outer_hyp = line_gaps
  for i = 0; i < count; i = i + 1 {
    sum_outer_hyp = sum_outer_hyp +
      specs[i].hypothetical_main +
      specs[i].margin_main_sum
  }
  let growing = sum_outer_hyp < target_main

  // Step 2: Size inflexible items
  let mut initial_used = line_gaps
  for i = 0; i < count; i = i + 1 {
    let it = specs[i]
    let inflexible = if growing {
      it.flex_grow <= 0.0 || it.flex_base_size > it.hypothetical_main
    } else {
      it.flex_shrink <= 0.0 || it.flex_base_size < it.hypothetical_main
    }
    if inflexible {
      it.frozen = true
      it.target_main = it.hypothetical_main
      initial_used = initial_used + it.target_main + it.margin_main_sum
    } else {
      it.frozen = false
      it.target_main = it.flex_base_size
      initial_used = initial_used + it.flex_base_size + it.margin_main_sum
    }
  }

  // Step 3: Calculate initial free space
  let initial_free_space = target_main - initial_used

  // Step 4: Iterative freeze loop (bounded by count + 1 iterations)
  let max_iters = count + 1
  for _iter = 0; _iter < max_iters; _iter = _iter + 1 {
    let mut unfrozen_count = 0
    let mut used_now = line_gaps
    let mut sum_factors = 0.0
    for i = 0; i < count; i = i + 1 {
      let it = specs[i]
      if it.frozen {
        used_now = used_now + it.target_main + it.margin_main_sum
      } else {
        unfrozen_count = unfrozen_count + 1
        used_now = used_now + it.flex_base_size + it.margin_main_sum
        sum_factors = sum_factors +
          (if growing { it.flex_grow } else { it.flex_shrink })
      }
    }
    if unfrozen_count == 0 {
      break
    }

    let mut remaining_free_space = target_main - used_now
    if sum_factors < 1.0 {
      let scaled = initial_free_space * sum_factors
      if abs_double(scaled) < abs_double(remaining_free_space) {
        remaining_free_space = scaled
      }
    }

    // Step 4c (N-02): reset unfrozen target_main to flex_base_size and only
    // distribute when remaining_free_space matches the active flex direction.
    for i = 0; i < count; i = i + 1 {
      let it = specs[i]
      if !it.frozen {
        it.target_main = it.flex_base_size
      }
    }
    if growing && remaining_free_space > 0.0 && sum_factors > 0.0 {
      for i = 0; i < count; i = i + 1 {
        let it = specs[i]
        if !it.frozen {
          let num = remaining_free_space * it.flex_grow
          let delta = if num.is_inf() {
            remaining_free_space * (it.flex_grow / sum_factors)
          } else {
            num / sum_factors
          }
          it.target_main = it.flex_base_size + delta
        }
      }
    } else if !growing && remaining_free_space < 0.0 {
      let mut sum_scaled_shrink = 0.0
      for i = 0; i < count; i = i + 1 {
        let it = specs[i]
        if !it.frozen {
          let inner_base = max_double(0.0, it.flex_base_size - it.main_inset)
          sum_scaled_shrink = sum_scaled_shrink + it.flex_shrink * inner_base
        }
      }
      if sum_scaled_shrink > 0.0 {
        for i = 0; i < count; i = i + 1 {
          let it = specs[i]
          if !it.frozen {
            let inner_base = max_double(0.0, it.flex_base_size - it.main_inset)
            let scaled_shrink = it.flex_shrink * inner_base
            let num = remaining_free_space * scaled_shrink
            let delta = if num.is_inf() {
              remaining_free_space * (scaled_shrink / sum_scaled_shrink)
            } else {
              num / sum_scaled_shrink
            }
            it.target_main = it.flex_base_size + delta
          }
        }
      }
    }

    // Step 4d: Fix min/max violations
    let mut total_violation = 0.0
    for i = 0; i < count; i = i + 1 {
      let it = specs[i]
      if !it.frozen {
        let unclamped = it.target_main
        let clamped = clamp_border_box(
          unclamped,
          Some(it.min_main),
          it.max_main,
          it.main_inset,
        )
        let viol = clamped - unclamped
        it.violation = viol
        it.target_main = clamped
        total_violation = total_violation + viol
      }
    }

    // Step 4e: Freeze over-flexed items
    if abs_double(total_violation) <= 1.0e-9 {
      for i = 0; i < count; i = i + 1 {
        specs[i].frozen = true
      }
      break
    } else if total_violation > 0.0 {
      let mut froze_any = false
      for i = 0; i < count; i = i + 1 {
        let it = specs[i]
        if !it.frozen && it.violation > 0.0 {
          it.frozen = true
          froze_any = true
        }
      }
      if !froze_any {
        for i = 0; i < count; i = i + 1 {
          specs[i].frozen = true
        }
        break
      }
    } else {
      let mut froze_any = false
      for i = 0; i < count; i = i + 1 {
        let it = specs[i]
        if !it.frozen && it.violation < 0.0 {
          it.frozen = true
          froze_any = true
        }
      }
      if !froze_any {
        for i = 0; i < count; i = i + 1 {
          specs[i].frozen = true
        }
        break
      }
    }
  }
}

///|
/// Resolves flexible lengths across all flex lines, lazily probing `MinContent`
/// automatic minimum sizes only for shrinking lines with `flex_shrink > 0.0`.
fn resolve_flexible_lengths(
  ctx : @tree.LayoutContext,
  lines : Array[FlexLine],
  items : Array[FlexItem],
  geom : ContainerGeometry,
  axis : FlexAxis,
  target_main : Double,
) -> Unit {
  let cb_w = geom.node_inner_w
  let cb_h = geom.node_inner_h

  for line in lines {
    let count = line.end - line.start
    if count <= 0 {
      continue
    }
    let line_gaps = if count > 1 {
      geom.main_gap * (count - 1).to_double()
    } else {
      0.0
    }
    let mut sum_outer_hyp = line_gaps
    for i = line.start; i < line.end; i = i + 1 {
      sum_outer_hyp = sum_outer_hyp + items[i].outer_hypothetical_main
    }
    // Lazily resolve W3C §4.5 MinContent auto minimum size ONLY when this line
    // actually has negative free space to shrink (DEF-01): strictly shrinking
    // lines (`sum_outer_hyp > target_main`), or non-growing lines where an
    // unfrozen item's `flex_base_size > hypothetical_main` produces negative
    // initial free space. Non-shrinking Auto-width / exact-fit / growing lines
    // incur zero `MinContent` probes.
    let strictly_shrinking = sum_outer_hyp > target_main + 1.0e-9
    let line_may_shrink = if strictly_shrinking {
      true
    } else if sum_outer_hyp < target_main - 1.0e-9 {
      false
    } else {
      let mut init_used = line_gaps
      for i = line.start; i < line.end; i = i + 1 {
        let it = items[i]
        let inflexible = it.flex_shrink <= 0.0 ||
          it.flex_base_size < it.hypothetical_main
        if inflexible {
          init_used = init_used + it.hypothetical_main + it.margin_main_sum
        } else {
          init_used = init_used + it.flex_base_size + it.margin_main_sum
        }
      }
      target_main - init_used < -1.0e-9
    }

    if line_may_shrink {
      for i = line.start; i < line.end; i = i + 1 {
        let it = items[i]
        if it.needs_lazy_min && it.flex_shrink > 0.0 {
          let min_out = probe_child_size(
            ctx,
            it.id,
            it.is_text_leaf,
            axis,
            None,
            it.definite_cross,
            cb_w,
            cb_h,
            @style.AvailableSpace::min_content(),
            it.probe_avail_cross,
          )
          let content_min = max_double(
            it.main_inset,
            axis.main_val(min_out.size().width(), min_out.size().height()),
          )
          let auto_min = compute_auto_min_size(
            it.spec_or_trans_min,
            content_min,
            it.eff_max_main,
            it.main_inset,
          )
          it.min_main = max_double(it.min_main, auto_min)
          it.needs_lazy_min = false
        }
      }
    }

    let specs : Array[FlexFreezeSpec] = []
    for i = line.start; i < line.end; i = i + 1 {
      let it = items[i]
      specs.push({
        flex_base_size: it.flex_base_size,
        hypothetical_main: it.hypothetical_main,
        min_main: it.min_main,
        max_main: it.eff_max_main,
        main_inset: it.main_inset,
        margin_main_sum: it.margin_main_sum,
        flex_grow: it.flex_grow,
        flex_shrink: it.flex_shrink,
        frozen: false,
        violation: 0.0,
        target_main: it.hypothetical_main,
      })
    }

    solve_flex_line_freeze_loop(specs, target_main, line_gaps)

    for k = 0; k < count; k = k + 1 {
      let it = items[line.start + k]
      it.target_main = specs[k].target_main
    }
  }
}
