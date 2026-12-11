///|
/// Unified `@tree.ChildSolver` dispatcher routing `Display::Flex`,
/// `Display::Grid`, `Display::Block`, and `Display::None`, together with a
/// complete CSS Block box-model container solver (`compute_block_layout`).

///|
/// Stateless unified container solver dispatching `Display::Flex` to
/// `@flex.compute_flex_layout`, `Display::Grid` to `@grid.compute_grid_layout`,
/// `Display::Block` to `compute_block_layout`, and `Display::None` to zero.
///
/// Holds no references to `LayoutTree` or `TextMeasurer`, guaranteeing zero
/// Perceus reference cycles.
pub struct UnifiedSolver {}

///|
/// Creates a stateless `UnifiedSolver`.
pub fn UnifiedSolver::new() -> UnifiedSolver {
  UnifiedSolver::{ }
}

///|
/// Dispatches container `node_id` to the matching layout algorithm by
/// `BoxStyle::display()`.
pub fn UnifiedSolver::compute_container(
  _self : UnifiedSolver,
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  input : @tree.LayoutInput,
) -> @tree.LayoutOutput {
  let style = match ctx.style(node_id) {
    Some(s) => s
    None => return @tree.LayoutOutput::zero()
  }
  match style.display() {
    @style.Display::Flex => @flex.compute_flex_layout(ctx, node_id, input)
    @style.Display::Grid => @grid.compute_grid_layout(ctx, node_id, input)
    @style.Display::Block => compute_block_layout(ctx, node_id, input)
    @style.Display::None => @tree.LayoutOutput::zero()
  }
}

///|
pub impl @tree.ChildSolver for UnifiedSolver with fn compute_container(
  self,
  ctx,
  node_id,
  input,
) {
  self.compute_container(ctx, node_id, input)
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

///|
fn resolve_inset_side(dim : @style.Dimension, cb_size : Double) -> Double? {
  match dim {
    @style.Dimension::Auto => None
    @style.Dimension::Px(v) => Some(@geom.sanitize_finite(v))
    @style.Dimension::Percent(p) => Some(@geom.sanitize_finite(p * cb_size))
  }
}

///|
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
      let clean = non_negative(v)
      match box_sizing {
        @style.BoxSizing::ContentBox => Some(clean + inset)
        @style.BoxSizing::BorderBox => Some(max_double(clean, inset))
      }
    }
    None => None
  }
}

///|
/// Clamps a border-box dimension against optional `(min_v, max_v)` (CSS
/// precedence: `min` wins over `max`) and enforces `inset` (`padding + border`)
/// as the hard lower bound.
fn clamp_border_box(
  val : Double,
  min_v : Double?,
  max_v : Double?,
  inset : Double,
) -> Double {
  let after_max = match max_v {
    Some(hi) => min_double(val, hi)
    None => val
  }
  let after_min = match min_v {
    Some(lo) => max_double(after_max, lo)
    None => after_max
  }
  max_double(inset, after_min)
}

///|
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
fn effective_max_opt(min_v : Double?, max_v : Double?) -> Double? {
  match (min_v, max_v) {
    (Some(lo), Some(hi)) => Some(max_double(lo, hi))
    (None, Some(hi)) => Some(hi)
    _ => None
  }
}

///|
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
fn combine_transferred_min_max(
  own_min : Double?,
  own_max : Double?,
  trans_min : Double?,
  trans_max : Double?,
) -> (Double?, Double?) {
  let eff_max = match (own_max, trans_max) {
    (Some(a), Some(b)) => Some(min_double(a, b))
    (Some(a), None) => Some(a)
    (None, Some(b)) => Some(b)
    (None, None) => None
  }
  let capped_trans_min = match (trans_min, own_max) {
    (Some(tm), Some(om)) => Some(min_double(tm, om))
    _ => trans_min
  }
  let eff_min = match (own_min, capped_trans_min) {
    (Some(a), Some(b)) => Some(max_double(a, b))
    (Some(a), None) => Some(a)
    (None, Some(b)) => Some(b)
    (None, None) => None
  }
  (eff_min, eff_max)
}

///|
fn inner_available_space(
  known_outer : Double?,
  max_outer : Double?,
  avail : @style.AvailableSpace,
  inset : Double,
) -> @style.AvailableSpace {
  match known_outer {
    Some(kw) => @style.AvailableSpace::definite(non_negative(kw - inset))
    None =>
      match avail {
        @style.AvailableSpace::MinContent =>
          @style.AvailableSpace::min_content()
        @style.AvailableSpace::MaxContent =>
          match max_outer {
            Some(mw) =>
              @style.AvailableSpace::definite(non_negative(mw - inset))
            None => @style.AvailableSpace::max_content()
          }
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
fn is_text_leaf(ctx : @tree.LayoutContext, id : @geom.LayoutNodeId) -> Bool {
  ctx.child_count(id) == 0 &&
  ctx.is_text_node(id) &&
  ctx.text_style(id) is Some(_)
}

///|
/// Unclipped child extent along one axis relative to the child's border-box
/// origin, matching `src/flex/flex.mbt` (`child_overflow_extent`).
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
    non_negative(raw),
    min_limit,
    max_limit,
    inset_floor,
  )
  @style.AvailableSpace::definite(bounded)
}

///|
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
priv struct BlockChild {
  id : @geom.LayoutNodeId
  style : @style.BoxStyle
  is_text_leaf : Bool
  pad : @geom.Edges
  brd : @geom.Edges
  h_inset : Double
  v_inset : Double
  ml : Double
  mr : Double
  mt : Double
  mb : Double
  ml_auto : Bool
  mr_auto : Bool
  min_w : Double?
  max_w : Double?
  min_h : Double?
  max_h : Double?
  style_w : Double?
  style_h : Double?
  aspect : Double?
  mut width : Double
  mut height : Double
  mut content_size : @geom.Size
  mut first_baseline : Double?
}

///|
priv struct BlockAbsChild {
  id : @geom.LayoutNodeId
  in_flow_preceding_count : Int32
}

///|
fn resolve_block_child_known(
  item : BlockChild,
  stretch_inner_w : Double?,
) -> (Double?, Double?) {
  let box_sizing = item.style.box_sizing()
  let mut kw : Double? = match item.style_w {
    Some(sw) => Some(clamp_border_box(sw, item.min_w, item.max_w, item.h_inset))
    None =>
      match (item.aspect, item.style_h) {
        (Some(r), Some(sh)) => {
          let ch = clamp_border_box(sh, item.min_h, item.max_h, item.v_inset)
          let dw = width_from_height(
            ch,
            r,
            box_sizing,
            item.h_inset,
            item.v_inset,
          )
          Some(clamp_border_box(dw, item.min_w, item.max_w, item.h_inset))
        }
        _ =>
          if !item.ml_auto && !item.mr_auto {
            match stretch_inner_w {
              Some(iw) =>
                Some(
                  clamp_border_box(
                    iw - item.ml - item.mr,
                    item.min_w,
                    item.max_w,
                    item.h_inset,
                  ),
                )
              None => None
            }
          } else {
            None
          }
      }
  }
  let mut kh : Double? = match item.style_h {
    Some(sh) => Some(clamp_border_box(sh, item.min_h, item.max_h, item.v_inset))
    None => None
  }
  match item.aspect {
    Some(r) =>
      match (kw, kh) {
        (Some(w), None) => {
          let dh = height_from_width(
            w,
            r,
            box_sizing,
            item.h_inset,
            item.v_inset,
          )
          kh = Some(clamp_border_box(dh, item.min_h, item.max_h, item.v_inset))
        }
        (None, Some(h)) => {
          let dw = width_from_height(
            h,
            r,
            box_sizing,
            item.h_inset,
            item.v_inset,
          )
          kw = Some(clamp_border_box(dw, item.min_w, item.max_w, item.h_inset))
        }
        _ => ()
      }
    None => ()
  }
  (kw, kh)
}

///|
fn layout_block_absolute_children(
  ctx : @tree.LayoutContext,
  abs_children : Array[BlockAbsChild],
  static_y_checkpoints : Array[Double],
  brd : @geom.Edges,
  pad : @geom.Edges,
  outer_w : Double,
  outer_h : Double,
  base_content_w : Double,
  base_content_h : Double,
) -> (Double, Double) {
  let cb_origin_x = brd.left()
  let cb_origin_y = brd.top()
  let cb_w = non_negative(outer_w - brd.horizontal_sum())
  let cb_h = non_negative(outer_h - brd.vertical_sum())
  let content_start_x = brd.left() + pad.left()
  let mut max_cw = base_content_w
  let mut max_ch = base_content_h

  for entry in abs_children {
    let child_id = entry.id
    let c_style = match ctx.style(child_id) {
      Some(s) => s
      None => continue
    }
    let c_pad = resolve_lp_edges(c_style.padding(), cb_w)
    let c_brd = resolve_lp_edges(c_style.border(), cb_w)
    let c_h_inset = c_pad.horizontal_sum() + c_brd.horizontal_sum()
    let c_v_inset = c_pad.vertical_sum() + c_brd.vertical_sum()
    let c_box = c_style.box_sizing()
    let c_aspect = c_style.aspect_ratio()

    let m = c_style.margin()
    let (ml, ml_auto) = resolve_margin_side(m.left, Some(cb_w))
    let (mr, mr_auto) = resolve_margin_side(m.right, Some(cb_w))
    let (mt, mt_auto) = resolve_margin_side(m.top, Some(cb_w))
    let (mb, mb_auto) = resolve_margin_side(m.bottom, Some(cb_w))

    let inset = c_style.inset()
    let left = resolve_inset_side(inset.left, cb_w)
    let right = resolve_inset_side(inset.right, cb_w)
    let top = resolve_inset_side(inset.top, cb_h)
    let bottom = resolve_inset_side(inset.bottom, cb_h)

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

    let mut kw : Double? = match style_w {
      Some(w) => Some(clamp_border_box(w, raw_min_w, raw_max_w, c_h_inset))
      None => None
    }
    let mut kh : Double? = match style_h {
      Some(h) => Some(clamp_border_box(h, raw_min_h, raw_max_h, c_v_inset))
      None => None
    }

    let non_auto_mx = ml + mr
    let non_auto_my = mt + mb
    if kw is None {
      match (left, right) {
        (Some(l), Some(r)) =>
          kw = Some(
            clamp_border_box(
              cb_w - l - r - non_auto_mx,
              raw_min_w,
              raw_max_w,
              c_h_inset,
            ),
          )
        _ => ()
      }
    }
    if kh is None {
      match (top, bottom) {
        (Some(t), Some(b)) =>
          kh = Some(
            clamp_border_box(
              cb_h - t - b - non_auto_my,
              raw_min_h,
              raw_max_h,
              c_v_inset,
            ),
          )
        _ => ()
      }
    }

    match c_aspect {
      Some(ratio) =>
        match (kw, kh) {
          (Some(w), None) => {
            let dh = height_from_width(w, ratio, c_box, c_h_inset, c_v_inset)
            kh = Some(clamp_border_box(dh, raw_min_h, raw_max_h, c_v_inset))
          }
          (None, Some(h)) => {
            let dw = width_from_height(h, ratio, c_box, c_h_inset, c_v_inset)
            kw = Some(clamp_border_box(dw, raw_min_w, raw_max_w, c_h_inset))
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
            let dh = height_from_width(cw, ratio, c_box, c_h_inset, c_v_inset)
            kh = Some(clamp_border_box(dh, eff_min_h, eff_max_h, c_v_inset))
          }
          (Some(ratio), true, _) => {
            let ch = clamp_border_box(probed_h, eff_min_h, eff_max_h, c_v_inset)
            kh = Some(ch)
            if ch > c_v_inset {
              let dw = width_from_height(ch, ratio, c_box, c_h_inset, c_v_inset)
              kw = Some(clamp_border_box(dw, eff_min_w, eff_max_w, c_h_inset))
            }
          }
          _ => {
            let cw = kw.unwrap_or(probed_w)
            let need_reprobe = if kw_was_none {
              abs_double(cw - probed_w) > 1.0e-6
            } else {
              false
            }
            if need_reprobe {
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

    let checkpoint_idx = if entry.in_flow_preceding_count <
      static_y_checkpoints.length() {
      entry.in_flow_preceding_count
    } else {
      static_y_checkpoints.length() - 1
    }
    let static_x = content_start_x + ml
    let static_y = static_y_checkpoints[checkpoint_idx] + mt

    let x = resolve_abs_axis_pos(
      cb_origin_x, cb_w, left, right, fw, ml, mr, ml_auto, mr_auto, static_x,
    )
    let y = resolve_abs_axis_pos(
      cb_origin_y, cb_h, top, bottom, fh, mt, mb, mt_auto, mb_auto, static_y,
    )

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
    max_cw = max_double(max_cw, non_negative(x - brd.left() + eff_w))
    max_ch = max_double(max_ch, non_negative(y - brd.top() + eff_h))
  }

  (max_cw, max_ch)
}

///|
/// Computes CSS Block container layout for `node_id`.
///
/// Supports `padding`/`border`/`margin`, `BoxSizing`, `SizingMode` (honoring
/// `ContentSize` intrinsic probes from enclosing Flexbox/Grid containers),
/// `width`/`height`/`min_*`/`max_*`, `aspect_ratio`, horizontal stretching and
/// `margin: auto` centering/right-alignment, vertical stacking with `row_gap`,
/// `Position::Absolute` relative to the container padding box, first-baseline
/// upward propagation, and unclipped overflow `content_size`.
pub fn compute_block_layout(
  ctx : @tree.LayoutContext,
  node_id : @geom.LayoutNodeId,
  input : @tree.LayoutInput,
) -> @tree.LayoutOutput {
  let style = match ctx.style(node_id) {
    Some(s) => s
    None => return @tree.LayoutOutput::zero()
  }
  if style.display() == @style.Display::None {
    return @tree.LayoutOutput::zero()
  }

  let pct_base_w = input.parent_width().unwrap_or(0.0)
  let pad = resolve_lp_edges(style.padding(), pct_base_w)
  let brd = resolve_lp_edges(style.border(), pct_base_w)
  let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
  let v_inset = pad.vertical_sum() + brd.vertical_sum()
  let box_sizing = style.box_sizing()
  let perform_layout = input.run_mode() == @tree.RunMode::PerformLayout
  let inherent = input.sizing_mode() == @tree.SizingMode::InherentSize

  if perform_layout {
    ctx.set_node_edges(node_id, padding=pad, border=brd)
  }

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
    Some(kw) => Some(non_negative(kw))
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
    Some(kh) => Some(non_negative(kh))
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
            let dh = height_from_width(w, ratio, box_sizing, h_inset, v_inset)
            node_outer_h = Some(clamp_border_box(dh, min_h, max_h, v_inset))
          }
          (None, Some(h)) => {
            let dw = width_from_height(h, ratio, box_sizing, h_inset, v_inset)
            node_outer_w = Some(clamp_border_box(dw, min_w, max_w, h_inset))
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

  // Empty block leaf fast path.
  if ctx.child_count(node_id) == 0 {
    let outer_w = match node_outer_w {
      Some(w) => w
      None => clamp_border_box(h_inset, min_w, max_w, h_inset)
    }
    let outer_h = match node_outer_h {
      Some(h) => h
      None => clamp_border_box(v_inset, min_h, max_h, v_inset)
    }
    return @tree.LayoutOutput::new(
      size=@geom.Size::new(outer_w, outer_h),
      content_size=@geom.Size::zero(),
      first_baseline=None,
    )
  }

  let eff_max_w = effective_max_opt(min_w, max_w)
  let eff_max_h = effective_max_opt(min_h, max_h)
  let node_inner_w : Double? = match node_outer_w {
    Some(w) => Some(non_negative(w - h_inset))
    None => None
  }
  let node_inner_h : Double? = match node_outer_h {
    Some(h) => Some(non_negative(h - v_inset))
    None => None
  }
  let min_inner_w : Double? = match min_w {
    Some(v) => Some(non_negative(v - h_inset))
    None => None
  }
  let max_inner_w : Double? = match eff_max_w {
    Some(v) => Some(non_negative(v - h_inset))
    None => None
  }
  let min_inner_h : Double? = match min_h {
    Some(v) => Some(non_negative(v - v_inset))
    None => None
  }
  let max_inner_h : Double? = match eff_max_h {
    Some(v) => Some(non_negative(v - v_inset))
    None => None
  }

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

  let row_gap = non_negative(
    style.row_gap().resolve(node_inner_h.unwrap_or(0.0)),
  )
  let pct_child_w = node_inner_w.unwrap_or(0.0)

  // Step 1: Collect visible in-flow children & Position::Absolute children.
  let in_flow : Array[BlockChild] = []
  let abs_children : Array[BlockAbsChild] = []
  ctx.for_each_child(node_id, fn(cid) {
    let cs = match ctx.style(cid) {
      Some(s) => s
      None => return
    }
    if cs.display() == @style.Display::None {
      return
    }
    if cs.position() == @style.Position::Absolute {
      abs_children.push({ id: cid, in_flow_preceding_count: in_flow.length(), })
      return
    }
    let c_pad = resolve_lp_edges(cs.padding(), pct_child_w)
    let c_brd = resolve_lp_edges(cs.border(), pct_child_w)
    let c_h_inset = c_pad.horizontal_sum() + c_brd.horizontal_sum()
    let c_v_inset = c_pad.vertical_sum() + c_brd.vertical_sum()
    let m = cs.margin()
    let (ml, ml_auto) = resolve_margin_side(m.left, node_inner_w)
    let (mr, mr_auto) = resolve_margin_side(m.right, node_inner_w)
    let (mt, _) = resolve_margin_side(m.top, node_inner_w)
    let (mb, _) = resolve_margin_side(m.bottom, node_inner_w)
    let c_box = cs.box_sizing()
    in_flow.push({
      id: cid,
      style: cs,
      is_text_leaf: is_text_leaf(ctx, cid),
      pad: c_pad,
      brd: c_brd,
      h_inset: c_h_inset,
      v_inset: c_v_inset,
      ml,
      mr,
      mt,
      mb,
      ml_auto,
      mr_auto,
      min_w: resolve_dim_border_box(
        cs.min_width(),
        node_inner_w,
        c_h_inset,
        c_box,
      ),
      max_w: resolve_dim_border_box(
        cs.max_width(),
        node_inner_w,
        c_h_inset,
        c_box,
      ),
      min_h: resolve_dim_border_box(
        cs.min_height(),
        node_inner_h,
        c_v_inset,
        c_box,
      ),
      max_h: resolve_dim_border_box(
        cs.max_height(),
        node_inner_h,
        c_v_inset,
        c_box,
      ),
      style_w: resolve_dim_border_box(
        cs.width(),
        node_inner_w,
        c_h_inset,
        c_box,
      ),
      style_h: resolve_dim_border_box(
        cs.height(),
        node_inner_h,
        c_v_inset,
        c_box,
      ),
      aspect: cs.aspect_ratio(),
      width: 0.0,
      height: 0.0,
      content_size: @geom.Size::zero(),
      first_baseline: None,
    })
  })

  let start_x = brd.left() + pad.left()
  let start_y = brd.top() + pad.top()

  // Step 2: Solve in-flow children.
  // When `node_inner_w` is definite, children are solved in a single pass
  // (using `input.run_mode()` directly) with zero redundant text probes.
  // When `node_inner_w` is indefinite, compute intrinsic widths first so
  // `container_inner_w` is known before final `PerformLayout` positioning and
  // horizontal stretching / `margin: auto` centering.
  let container_inner_w = match node_inner_w {
    Some(iw) => {
      for item in in_flow {
        let (kw, kh) = resolve_block_child_known(item, Some(iw))
        let child_avail_w = match kw {
          Some(w) => @style.AvailableSpace::definite(w)
          None =>
            @style.AvailableSpace::definite(
              non_negative(iw - item.ml - item.mr),
            )
        }
        let child_avail_h = match kh {
          Some(h) => @style.AvailableSpace::definite(h)
          None =>
            if item.is_text_leaf {
              @style.AvailableSpace::max_content()
            } else {
              avail_inner_h
            }
        }
        let out = ctx.compute_child(
          item.id,
          @tree.LayoutInput::new(
            run_mode=input.run_mode(),
            sizing_mode=@tree.SizingMode::InherentSize,
            known_width=kw,
            known_height=kh,
            parent_width=Some(iw),
            parent_height=node_inner_h,
            available_width=child_avail_w,
            available_height=child_avail_h,
          ),
        )
        item.width = out.size().width()
        item.height = out.size().height()
        item.content_size = out.content_size()
        item.first_baseline = out.first_baseline()
      }
      iw
    }
    None => {
      let mut max_child_outer_w = 0.0
      for item in in_flow {
        let (kw, kh) = resolve_block_child_known(item, None)
        let child_avail_w = match kw {
          Some(w) => @style.AvailableSpace::definite(w)
          None =>
            match avail_inner_w {
              @style.AvailableSpace::Definite(aw) =>
                @style.AvailableSpace::definite(
                  non_negative(aw - item.ml - item.mr),
                )
              other => other
            }
        }
        let child_avail_h = match kh {
          Some(h) => @style.AvailableSpace::definite(h)
          None =>
            if item.is_text_leaf {
              @style.AvailableSpace::max_content()
            } else {
              avail_inner_h
            }
        }
        let out = ctx.compute_child(
          item.id,
          @tree.LayoutInput::new(
            run_mode=@tree.RunMode::ComputeSize,
            sizing_mode=@tree.SizingMode::InherentSize,
            known_width=kw,
            known_height=kh,
            parent_width=None,
            parent_height=node_inner_h,
            available_width=child_avail_w,
            available_height=child_avail_h,
          ),
        )
        item.width = out.size().width()
        item.height = out.size().height()
        item.content_size = out.content_size()
        item.first_baseline = out.first_baseline()
        let outer_item_w = item.width + item.ml + item.mr
        if outer_item_w > max_child_outer_w {
          max_child_outer_w = outer_item_w
        }
      }
      let resolved_iw = non_negative(
        clamp_opt(max_child_outer_w, min_inner_w, max_inner_w),
      )
      if perform_layout {
        for item in in_flow {
          let (kw, kh) = resolve_block_child_known(item, Some(resolved_iw))
          let child_avail_w = match kw {
            Some(w) => @style.AvailableSpace::definite(w)
            None =>
              @style.AvailableSpace::definite(
                non_negative(resolved_iw - item.ml - item.mr),
              )
          }
          let child_avail_h = match kh {
            Some(h) => @style.AvailableSpace::definite(h)
            None =>
              if item.is_text_leaf {
                @style.AvailableSpace::max_content()
              } else {
                avail_inner_h
              }
          }
          let out = ctx.compute_child(
            item.id,
            @tree.LayoutInput::new(
              run_mode=@tree.RunMode::PerformLayout,
              sizing_mode=@tree.SizingMode::InherentSize,
              known_width=kw,
              known_height=kh,
              parent_width=Some(resolved_iw),
              parent_height=node_inner_h,
              available_width=child_avail_w,
              available_height=child_avail_h,
            ),
          )
          item.width = out.size().width()
          item.height = out.size().height()
          item.content_size = out.content_size()
          item.first_baseline = out.first_baseline()
        }
      }
      resolved_iw
    }
  }

  // Step 3: Stack in-flow children vertically, position horizontally, collect
  // first baseline and padding-box overflow content_size.
  let static_y_checkpoints : Array[Double] = [start_y]
  let mut cursor_y = start_y
  let mut first_baseline : Double? = None
  let mut content_w = 0.0
  let mut content_h = 0.0

  for i = 0; i < in_flow.length(); i = i + 1 {
    let item = in_flow[i]
    if i > 0 {
      cursor_y = cursor_y + row_gap
    }
    let child_y = cursor_y + item.mt
    let free_x = container_inner_w - item.width - item.ml - item.mr
    let child_x = if item.ml_auto && item.mr_auto {
      start_x + item.ml + non_negative(free_x) * 0.5
    } else if item.ml_auto {
      start_x + item.ml + non_negative(free_x)
    } else {
      start_x + item.ml
    }

    if perform_layout {
      ctx.set_child_position(item.id, @geom.Point::new(child_x, child_y))
    }

    if first_baseline is None {
      match item.first_baseline {
        Some(bl) => first_baseline = Some(child_y + bl)
        None => ()
      }
    }

    if perform_layout {
      let eff_w = child_overflow_extent(
        item.width,
        item.content_size.width(),
        item.style.overflow().x,
        item.is_text_leaf,
        item.brd.left(),
        item.pad.left(),
        item.pad.right(),
      )
      let eff_h = child_overflow_extent(
        item.height,
        item.content_size.height(),
        item.style.overflow().y,
        item.is_text_leaf,
        item.brd.top(),
        item.pad.top(),
        item.pad.bottom(),
      )
      let right_edge = non_negative(
        child_x - brd.left() + eff_w + max_double(0.0, item.mr) + pad.right(),
      )
      let bottom_edge = non_negative(
        child_y - brd.top() + eff_h + max_double(0.0, item.mb) + pad.bottom(),
      )
      content_w = max_double(content_w, right_edge)
      content_h = max_double(content_h, bottom_edge)
    }

    cursor_y = child_y + item.height + item.mb
    static_y_checkpoints.push(cursor_y)
  }

  let natural_inner_h = non_negative(cursor_y - start_y)
  let container_inner_h = match node_inner_h {
    Some(ih) => ih
    None => non_negative(clamp_opt(natural_inner_h, min_inner_h, max_inner_h))
  }

  let outer_w = match node_outer_w {
    Some(w) => w
    None => container_inner_w + h_inset
  }
  let outer_h = match node_outer_h {
    Some(h) => h
    None => container_inner_h + v_inset
  }

  // Step 4: Out-of-flow Position::Absolute children relative to padding box.
  if perform_layout && !abs_children.is_empty() {
    let (cw, ch) = layout_block_absolute_children(
      ctx, abs_children, static_y_checkpoints, brd, pad, outer_w, outer_h, content_w,
      content_h,
    )
    content_w = cw
    content_h = ch
  }

  @tree.LayoutOutput::new(
    size=@geom.Size::new(outer_w, outer_h),
    content_size=@geom.Size::new(content_w, content_h),
    first_baseline~,
  )
}
