///|
/// Per-frame execution counters produced by `LayoutTree::compute_incremental`.
#derive(Eq, Debug)
pub struct SolverStats {
  visited_nodes : Int32
  layout_cache_hits : Int32
  text_measure_calls : Int32
  emitted_removes : Int32
  emitted_upserts : Int32
}

///|
/// Creates a zeroed `SolverStats`.
pub fn SolverStats::zero() -> SolverStats {
  {
    visited_nodes: 0,
    layout_cache_hits: 0,
    text_measure_calls: 0,
    emitted_removes: 0,
    emitted_upserts: 0,
  }
}

///|
/// Output of `LayoutTree::compute_incremental`: ordered `LayoutPatch` stream
/// (strictly all `Remove` patches before all `Upsert` patches) paired with
/// per-frame `SolverStats`.
#derive(Eq, Debug)
pub struct ComputeResult {
  patches : Array[@geom.LayoutPatch]
  stats : SolverStats
}

///|
/// Open recursive dispatch trait implemented by container layout solvers
/// (e.g., Flexbox, CSS Grid, or test stubs) without creating circular package
/// dependencies on `src/tree/`.
///
/// Centralized responsibilities handled automatically by `LayoutTree` before
/// and after `compute_container`:
/// - `Display::None` zero-size short-circuit and hidden subtree cleanup
/// - Per-node multi-slot `LayoutCache` hits
/// - Leaf text measurement via `@text.MeasureCache` and `ShapedTextId` adoption
/// - Releasing stale `ShapedTextId` when a former text leaf becomes a container
///   or has its text cleared
pub(open) trait ChildSolver {
  fn compute_container(Self, LayoutContext, @geom.LayoutNodeId, LayoutInput) -> LayoutOutput
}

///|
/// Stack-scoped solver context passed into `ChildSolver::compute_container`
/// during a single `LayoutTree::compute_incremental` execution.
///
/// Never stored inside `LayoutTree` or `NodeSlot`, preserving zero Perceus
/// reference cycles.
pub struct LayoutContext {
  priv tree : LayoutTree
  priv solver : &ChildSolver
  priv measurer : &@text.TextMeasurer
  priv mut current_run_mode : RunMode
  priv mut visited_nodes : Int32
  priv mut layout_cache_hits : Int32
  priv mut text_measure_calls : Int32
}

///|
fn LayoutContext::new(
  tree : LayoutTree,
  solver : &ChildSolver,
  measurer : &@text.TextMeasurer,
) -> LayoutContext {
  {
    tree,
    solver,
    measurer,
    current_run_mode: PerformLayout,
    visited_nodes: 0,
    layout_cache_hits: 0,
    text_measure_calls: 0,
  }
}

///|
pub fn LayoutContext::style(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> @style.BoxStyle? {
  self.tree.style(id)
}

///|
pub fn LayoutContext::child_count(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> Int32 {
  self.tree.child_count(id)
}

///|
pub fn LayoutContext::first_child(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.first_child(id)
}

///|
pub fn LayoutContext::last_child(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.last_child(id)
}

///|
pub fn LayoutContext::prev_sibling(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.prev_sibling(id)
}

///|
pub fn LayoutContext::next_sibling(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.next_sibling(id)
}

///|
pub fn LayoutContext::child_at(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
  index : Int32,
) -> @geom.LayoutNodeId? {
  self.tree.child_at(id, index)
}

///|
pub fn LayoutContext::children(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> Array[@geom.LayoutNodeId] {
  self.tree.children(id)
}

///|
pub fn LayoutContext::for_each_child(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
  f : (@geom.LayoutNodeId) -> Unit,
) -> Unit {
  self.tree.for_each_child(id, f)
}

///|
pub fn LayoutContext::is_text_node(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.is_text_node(id)
}

///|
pub fn LayoutContext::text(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> String? {
  self.tree.text(id)
}

///|
pub fn LayoutContext::text_style(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
) -> @text.TextStyle? {
  self.tree.text_style(id)
}

///|
fn LayoutContext::measure_text_idx(
  self : LayoutContext,
  idx : Int32,
  text : String,
  text_style : @text.TextStyle,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
) -> (@text.MeasureCache, @text.TextMeasureResult) {
  let slot = self.tree.slots[idx]
  let cache = match slot.measure_cache {
    Some(c) => c
    None => {
      let c = @text.MeasureCache::new()
      slot.measure_cache = Some(c)
      c
    }
  }
  let prev_misses = cache.cache_misses()
  let result = cache.measure(
    self.measurer,
    text,
    text_style,
    available_width,
    available_height,
  )
  let delta_misses = cache.cache_misses() - prev_misses
  if delta_misses > 0 {
    self.text_measure_calls = self.text_measure_calls + delta_misses
  }
  if cache.pending_retirement_count() > 0 {
    self.tree.record_pending_measure_drain_idx(idx)
  }
  (cache, result)
}

///|
/// Measures text attached to `id` through its per-node `@text.MeasureCache`
/// without adopting the returned `ShapedTextId`. Returns `None` if `id` is not
/// live or carries no text.
pub fn LayoutContext::measure_text(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
) -> @text.TextMeasureResult? {
  if !self.tree.is_alive(id) {
    return None
  }
  let idx = id.index()
  let slot = self.tree.slots[idx]
  match (slot.text, slot.text_style) {
    (Some(text), Some(text_style)) => {
      let (_, res) = self.measure_text_idx(
        idx, text, text_style, available_width, available_height,
      )
      Some(res)
    }
    _ => None
  }
}

///|
/// Records `id`'s unrounded parent-relative origin during `PerformLayout`.
/// Safely ignored during `ComputeSize` probes (protecting committed state) or
/// for non-live handles.
pub fn LayoutContext::set_child_position(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
  origin : @geom.Point,
) -> Unit {
  if self.current_run_mode != PerformLayout || !self.tree.is_alive(id) {
    return
  }
  let slot = self.tree.slots[id.index()]
  let nx = origin.x()
  let ny = origin.y()
  if slot.raw_x != nx || slot.raw_y != ny {
    slot.raw_x = nx
    slot.raw_y = ny
    slot.pos_dirty_frame = self.tree.frame_seq
  }
}

///|
/// Records resolved logical `padding` and `border` edges on `id` during
/// `PerformLayout`. Safely ignored during `ComputeSize` probes or for non-live
/// handles.
pub fn LayoutContext::set_node_edges(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
  padding~ : @geom.Edges,
  border~ : @geom.Edges,
) -> Unit {
  if self.current_run_mode != PerformLayout || !self.tree.is_alive(id) {
    return
  }
  let slot = self.tree.slots[id.index()]
  slot.raw_padding = padding
  slot.raw_border = border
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
        @style.BoxSizing::BorderBox =>
          Some(if clamped > inset { clamped } else { inset })
      }
    }
    None => None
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
fn inner_available_space(
  known_outer : Double?,
  max_outer : Double?,
  avail : @style.AvailableSpace,
  inset : Double,
) -> @style.AvailableSpace {
  match known_outer {
    Some(kw) => {
      let inner = kw - inset
      @style.AvailableSpace::definite(if inner > 0.0 { inner } else { 0.0 })
    }
    None =>
      match avail {
        @style.AvailableSpace::MinContent =>
          @style.AvailableSpace::min_content()
        @style.AvailableSpace::MaxContent =>
          match max_outer {
            Some(mw) => {
              let inner = mw - inset
              @style.AvailableSpace::definite(
                if inner > 0.0 {
                  inner
                } else {
                  0.0
                },
              )
            }
            None => @style.AvailableSpace::max_content()
          }
        @style.AvailableSpace::Definite(aw) => {
          let capped = match max_outer {
            Some(mw) => if mw < aw { mw } else { aw }
            None => aw
          }
          let inner = capped - inset
          @style.AvailableSpace::definite(if inner > 0.0 { inner } else { 0.0 })
        }
      }
  }
}

///|
fn LayoutContext::compute_text_leaf_idx(
  self : LayoutContext,
  idx : Int32,
  text : String,
  text_style : @text.TextStyle,
  input : LayoutInput,
) -> LayoutOutput {
  let slot = self.tree.slots[idx]
  let style = slot.style
  let pct_base_w = input.parent_width().unwrap_or(0.0)
  let pad = resolve_lp_edges(style.padding(), pct_base_w)
  let brd = resolve_lp_edges(style.border(), pct_base_w)
  let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
  let v_inset = pad.vertical_sum() + brd.vertical_sum()
  let box_sizing = style.box_sizing()

  let min_w : Double? = if input.sizing_mode() == InherentSize {
    resolve_dim_border_box(
      style.min_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let max_w : Double? = if input.sizing_mode() == InherentSize {
    resolve_dim_border_box(
      style.max_width(),
      input.parent_width(),
      h_inset,
      box_sizing,
    )
  } else {
    None
  }
  let min_h : Double? = if input.sizing_mode() == InherentSize {
    resolve_dim_border_box(
      style.min_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }
  let max_h : Double? = if input.sizing_mode() == InherentSize {
    resolve_dim_border_box(
      style.max_height(),
      input.parent_height(),
      v_inset,
      box_sizing,
    )
  } else {
    None
  }

  let known_w : Double? = match input.known_width() {
    Some(kw) => Some(kw)
    None =>
      if input.sizing_mode() == InherentSize {
        match
          resolve_dim_border_box(
            style.width(),
            input.parent_width(),
            h_inset,
            box_sizing,
          ) {
          Some(sw) => Some(clamp_min_max(sw, min_w, max_w))
          None => None
        }
      } else {
        None
      }
  }
  let known_h : Double? = match input.known_height() {
    Some(kh) => Some(kh)
    None =>
      if input.sizing_mode() == InherentSize {
        match
          resolve_dim_border_box(
            style.height(),
            input.parent_height(),
            v_inset,
            box_sizing,
          ) {
          Some(sh) => Some(clamp_min_max(sh, min_h, max_h))
          None => None
        }
      } else {
        None
      }
  }

  let inner_avail_w = inner_available_space(
    known_w,
    max_w,
    input.available_width(),
    h_inset,
  )
  let inner_avail_h = inner_available_space(
    known_h,
    max_h,
    input.available_height(),
    v_inset,
  )

  let (cache, m) = self.measure_text_idx(
    idx, text, text_style, inner_avail_w, inner_avail_h,
  )
  let text_size = m.size()
  let natural_w = text_size.width() + h_inset
  let natural_h = text_size.height() + v_inset
  let outer_w = match known_w {
    Some(w) => w
    None => {
      let c = clamp_min_max(natural_w, min_w, max_w)
      if c > h_inset {
        c
      } else {
        h_inset
      }
    }
  }
  let outer_h = match known_h {
    Some(h) => h
    None => {
      let c = clamp_min_max(natural_h, min_h, max_h)
      if c > v_inset {
        c
      } else {
        v_inset
      }
    }
  }
  let size = @geom.Size::new(outer_w, outer_h)
  let baseline = Some(brd.top() + pad.top() + m.first_baseline())

  if input.run_mode() == PerformLayout {
    let shaped_id = m.shaped_text_id()
    cache.adopt(shaped_id)
    if cache.pending_retirement_count() > 0 {
      self.tree.record_pending_measure_drain_idx(idx)
    }
    slot.raw_width = size.width()
    slot.raw_height = size.height()
    slot.raw_content_size = text_size
    slot.raw_padding = pad
    slot.raw_border = brd
    slot.raw_first_baseline = baseline
    slot.raw_shaped_text_id = shaped_id
  }

  LayoutOutput::new(size~, content_size=text_size, first_baseline=baseline)
}

///|
fn LayoutContext::compute_node_idx(
  self : LayoutContext,
  idx : Int32,
  input : LayoutInput,
) -> LayoutOutput {
  let slot = self.tree.slots[idx]
  if !slot.alive {
    return LayoutOutput::zero()
  }
  // 1. Centralized Display::None short-circuit & hidden subtree cleanup
  if slot.style.display() == @style.Display::None {
    if input.run_mode() == PerformLayout {
      self.tree.hide_subtree_idx(idx)
    }
    return LayoutOutput::zero()
  }
  // 2. Per-node multi-slot LayoutCache lookup
  let is_clean = !slot.style_dirty &&
    !slot.self_dirty &&
    !slot.has_dirty_descendant
  match input.run_mode() {
    PerformLayout =>
      if is_clean {
        if slot.layout_cache.get(input) is Some(cached) {
          self.layout_cache_hits = self.layout_cache_hits + 1
          return cached
        }
      }
    ComputeSize =>
      if slot.layout_cache.get(input) is Some(cached) {
        self.layout_cache_hits = self.layout_cache_hits + 1
        return cached
      }
  }

  // 3. Cache miss -> solve node
  self.visited_nodes = self.visited_nodes + 1
  let prev_run_mode = self.current_run_mode
  self.current_run_mode = input.run_mode()

  let out = match (slot.child_count == 0, slot.text, slot.text_style) {
    (true, Some(text), Some(text_style)) =>
      self.compute_text_leaf_idx(idx, text, text_style, input)
    _ => {
      if input.run_mode() == PerformLayout {
        // Release any stale adopted/cached ShapedTextId when a former text leaf
        // has been converted into a container or had its text cleared (B-03(2)).
        if slot.measure_cache is Some(cache) {
          cache.clear_all()
          self.tree.drain_measure_cache_into_pending(cache)
          slot.measure_cache = None
        }
        slot.raw_shaped_text_id = @geom.ShapedTextId::none()
        let pct_base_w = input.parent_width().unwrap_or(0.0)
        slot.raw_padding = resolve_lp_edges(slot.style.padding(), pct_base_w)
        slot.raw_border = resolve_lp_edges(slot.style.border(), pct_base_w)
      }
      let container_out = self.solver.compute_container(self, slot.id, input)
      if input.run_mode() == PerformLayout {
        slot.raw_width = container_out.size().width()
        slot.raw_height = container_out.size().height()
        slot.raw_content_size = container_out.content_size()
        slot.raw_first_baseline = container_out.first_baseline()
        // Post-scan direct children so Display::None children skipped by the
        // container solver still release committed frames, LayoutCache, and
        // ShapedTextId (D-05, B-02).
        let mut child = slot.first_child
        while child != NO_NODE {
          let c_slot = self.tree.slots[child]
          if c_slot.alive &&
            c_slot.style.display() == @style.Display::None &&
            (
              c_slot.has_committed_frame ||
              c_slot.style_dirty ||
              c_slot.self_dirty ||
              c_slot.has_dirty_descendant
            ) {
            self.tree.hide_subtree_idx(child)
          }
          child = c_slot.next_sibling
        }
      }
      container_out
    }
  }

  self.current_run_mode = prev_run_mode

  // 4. Populate LayoutCache and finalize PerformLayout state
  slot.layout_cache.store(input, out)
  if input.run_mode() == PerformLayout {
    slot.style_dirty = false
    slot.self_dirty = false
    slot.has_dirty_descendant = false
    slot.dirty_propagated_epoch = -1
    slot.last_layout_input = Some(input)
    slot.last_solved_frame = self.tree.frame_seq
  }
  out
}

///|
/// Recursively computes layout for child `id` under `input`, automatically
/// applying `Display::None` short-circuiting, `LayoutCache` reuse, leaf text
/// measurement/adoption, and open `ChildSolver` dispatch.
pub fn LayoutContext::compute_child(
  self : LayoutContext,
  id : @geom.LayoutNodeId,
  input : LayoutInput,
) -> LayoutOutput {
  if !self.tree.is_alive(id) {
    return LayoutOutput::zero()
  }
  self.compute_node_idx(id.index(), input)
}
