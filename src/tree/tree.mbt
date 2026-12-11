///|
/// Arena-backed acyclic layout tree integrated with `@delta` reactive bindings,
/// `OwnerScope` lifecycle management, and `ShapedTextId` retirement tracking.
pub struct LayoutTree {
  priv rt : @delta.Runtime
  priv allocator : @geom.NodeIdAllocator
  priv slots : Array[NodeSlot]
  priv mut active_style_bindings : Int32
  priv mut active_text_bindings : Int32
  priv mut active_children_bindings : Int32
  priv pending_retired_shaped : Array[@geom.ShapedTextId]
  priv pending_retired_shaped_set : Map[@geom.ShapedTextId, Unit]
  priv nodes_with_pending_measure_drain : Array[@geom.LayoutNodeId]
  priv dirty_roots : Array[@geom.LayoutNodeId]
  priv detached_committed : Array[@geom.LayoutNodeId]
  priv pending_removes : Array[@geom.LayoutPatch]
  priv mut last_root_id : @geom.LayoutNodeId?
  priv mut last_root_input : LayoutInput?
  priv mut last_scale_factor : Double?
  priv mut frame_seq : Int32
}

///|
/// Creates an empty `LayoutTree` bound to the given `@delta.Runtime`.
pub fn LayoutTree::new(rt : @delta.Runtime) -> LayoutTree {
  {
    rt,
    allocator: @geom.NodeIdAllocator::new(),
    slots: [],
    active_style_bindings: 0,
    active_text_bindings: 0,
    active_children_bindings: 0,
    pending_retired_shaped: [],
    pending_retired_shaped_set: Map([]),
    nodes_with_pending_measure_drain: [],
    dirty_roots: [],
    detached_committed: [],
    pending_removes: [],
    last_root_id: None,
    last_root_input: None,
    last_scale_factor: None,
    frame_seq: 0,
  }
}

///|
/// Returns the `@delta.Runtime` associated with this `LayoutTree`.
pub fn LayoutTree::runtime(self : LayoutTree) -> @delta.Runtime {
  self.rt
}

///|
fn LayoutTree::allocate_slot(
  self : LayoutTree,
  style : @style.BoxStyle,
  user_tag : UInt64,
) -> @geom.LayoutNodeId {
  let id = self.allocator.allocate()
  let idx = id.index()
  if idx == self.slots.length() {
    self.slots.push(NodeSlot::new_live(id, style, user_tag))
  } else {
    self.slots[idx].reinit_live(id, style, user_tag)
  }
  id
}

///|
/// Creates a new layout node in the Arena.
///
/// Ownership rules:
/// - When `owner` is explicitly provided, validates that `owner` is alive and
///   not currently disposing (`with_scope(owner, () => current_scope())` is
///   `Some(_)`). If invalid, safely returns `LayoutNodeId::invalid()` with zero
///   slot allocation and zero cleanup registration.
/// - When `owner` is omitted, attaches automatic cleanup to `rt.current_scope()`
///   if an active owner scope exists; otherwise creates a standalone node that
///   must be removed manually via `remove_node`.
pub fn LayoutTree::create_node(
  self : LayoutTree,
  style~ : @style.BoxStyle = @style.BoxStyle::default(),
  user_tag~ : UInt64 = 0UL,
  owner? : @delta.OwnerScope,
) -> @geom.LayoutNodeId {
  match owner {
    Some(scope) => {
      if !scope.is_alive() {
        return @geom.LayoutNodeId::invalid()
      }
      let active = self.rt.with_scope(scope, fn() { self.rt.current_scope() })
      if active is None {
        return @geom.LayoutNodeId::invalid()
      }
      let id = self.allocate_slot(style, user_tag)
      scope.on_cleanup(fn() { ignore(self.remove_node(id)) })
      id
    }
    None => {
      let id = self.allocate_slot(style, user_tag)
      if self.rt.current_scope() is Some(_) {
        self.rt.on_cleanup(fn() { ignore(self.remove_node(id)) })
      }
      id
    }
  }
}

///|
/// Convenience constructor that creates a node and initializes its text
/// content and `TextStyle`. Returns `LayoutNodeId::invalid()` if `owner` is
/// disposed or currently disposing.
pub fn LayoutTree::create_text_node(
  self : LayoutTree,
  text : String,
  text_style~ : @text.TextStyle = @text.TextStyle::default(),
  style~ : @style.BoxStyle = @style.BoxStyle::default(),
  user_tag~ : UInt64 = 0UL,
  owner? : @delta.OwnerScope,
) -> @geom.LayoutNodeId {
  let id = self.create_node(style~, user_tag~, owner?)
  if id.is_valid() {
    let slot = self.slots[id.index()]
    slot.text = Some(text)
    slot.text_style = Some(text_style)
  }
  id
}

///|
/// Returns `true` iff `id` currently refers to a live node in this tree.
pub fn LayoutTree::is_alive(self : LayoutTree, id : @geom.LayoutNodeId) -> Bool {
  self.allocator.is_alive(id)
}

///|
/// Returns the number of currently live nodes in this tree.
pub fn LayoutTree::node_count(self : LayoutTree) -> Int32 {
  self.allocator.live_count()
}

///|
fn LayoutTree::push_retired_shaped_id(
  self : LayoutTree,
  shaped_id : @geom.ShapedTextId,
) -> Unit {
  if shaped_id.is_none() {
    return
  }
  if !self.pending_retired_shaped_set.contains(shaped_id) {
    self.pending_retired_shaped_set.set(shaped_id, ())
    self.pending_retired_shaped.push(shaped_id)
  }
}

///|
fn LayoutTree::drain_measure_cache_into_pending(
  self : LayoutTree,
  cache : @text.MeasureCache,
) -> Unit {
  if cache.pending_retirement_count() == 0 {
    return
  }
  let buf : Array[@geom.ShapedTextId] = []
  cache.drain_retired_into(buf)
  for shaped_id in buf {
    self.push_retired_shaped_id(shaped_id)
  }
}

///|
fn LayoutTree::record_pending_measure_drain_idx(
  self : LayoutTree,
  idx : Int32,
) -> Unit {
  let slot = self.slots[idx]
  if !slot.in_pending_measure_drain {
    slot.in_pending_measure_drain = true
    self.nodes_with_pending_measure_drain.push(slot.id)
  }
}

///|
fn LayoutTree::flush_pending_measure_drains(self : LayoutTree) -> Unit {
  if self.nodes_with_pending_measure_drain.is_empty() {
    return
  }
  let buf : Array[@geom.ShapedTextId] = []
  for node_id in self.nodes_with_pending_measure_drain {
    if self.is_alive(node_id) {
      let slot = self.slots[node_id.index()]
      slot.in_pending_measure_drain = false
      if slot.measure_cache is Some(cache) {
        buf.clear()
        cache.drain_retired_into(buf)
        for shaped_id in buf {
          self.push_retired_shaped_id(shaped_id)
        }
      }
    }
  }
  self.nodes_with_pending_measure_drain.clear()
}

///|
fn LayoutTree::mark_descendant_dirty_idx(
  self : LayoutTree,
  start_idx : Int32,
) -> Unit {
  self.propagate_dirty_up_idx(start_idx)
}

///|
fn LayoutTree::mark_style_dirty_idx(self : LayoutTree, idx : Int32) -> Unit {
  let slot = self.slots[idx]
  slot.style_dirty = true
  slot.self_dirty = true
  slot.dirty_propagated_epoch = -1
  slot.layout_cache.clear()
  if slot.parent != NO_NODE {
    self.propagate_dirty_up_idx(slot.parent)
  } else {
    self.enqueue_dirty_root_idx(idx)
  }
}

///|
fn LayoutTree::mark_text_dirty_idx(self : LayoutTree, idx : Int32) -> Unit {
  let slot = self.slots[idx]
  slot.self_dirty = true
  slot.layout_cache.clear()
  if self.is_relayout_boundary_idx(idx) && !slot.style_dirty {
    self.enqueue_dirty_root_idx(idx)
  } else if slot.parent != NO_NODE {
    self.propagate_dirty_up_idx(slot.parent)
  } else {
    self.enqueue_dirty_root_idx(idx)
  }
}

///|
/// Iteratively removes `id` and its entire subtree from the Arena, detaching
/// from its parent, idempotently releasing all reactive bindings, clearing
/// text measurement caches into the retired `ShapedTextId` queue, and freeing
/// generational handles.
///
/// Safe no-op returning `false` for invalid or already-removed handles.
pub fn LayoutTree::remove_node(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let root_idx = id.index()
  let old_parent = self.detach_from_parent_idx(root_idx)
  if old_parent != NO_NODE {
    self.mark_descendant_dirty_idx(old_parent)
  }
  let stack : Array[Int32] = [root_idx]
  let effects_to_dispose : Array[@delta.EffectHandle] = []
  let subs_to_dispose : Array[@delta.PatchSubscription] = []
  while stack.pop() is Some(idx) {
    let slot = self.slots[idx]
    if !slot.alive {
      continue
    }
    let mut child = slot.first_child
    while child != NO_NODE {
      let next_child = self.slots[child].next_sibling
      stack.push(child)
      child = next_child
    }
    if slot.style_binding is Some(handle) {
      slot.style_binding = None
      self.active_style_bindings = self.active_style_bindings - 1
      effects_to_dispose.push(handle)
    }
    if slot.text_binding is Some(handle) {
      slot.text_binding = None
      self.active_text_bindings = self.active_text_bindings - 1
      effects_to_dispose.push(handle)
    }
    if slot.children_binding is Some(sub) {
      slot.children_binding = None
      self.active_children_bindings = self.active_children_bindings - 1
      subs_to_dispose.push(sub)
    }
    if slot.measure_cache is Some(cache) {
      cache.clear_all()
      self.drain_measure_cache_into_pending(cache)
      slot.measure_cache = None
    }
    if slot.has_committed_frame {
      self.pending_removes.push(
        @geom.LayoutPatch::Remove(
          node_id=slot.id,
          user_tag=slot.committed_user_tag,
        ),
      )
    }
    let node_id = slot.id
    slot.reset_dead()
    ignore(self.allocator.free(node_id))
  }
  for handle in effects_to_dispose {
    handle.dispose()
  }
  for sub in subs_to_dispose {
    sub.dispose()
  }
  true
}

///|
/// Returns the caller-defined `user_tag` of `id`, or `None` if `id` is not live.
pub fn LayoutTree::user_tag(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> UInt64? {
  if !self.is_alive(id) {
    return None
  }
  Some(self.slots[id.index()].user_tag)
}

///|
/// Updates the `user_tag` of `id`. Returns `false` if `id` is not live.
pub fn LayoutTree::set_user_tag(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  user_tag : UInt64,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  self.slots[id.index()].user_tag = user_tag
  true
}

///|
/// Returns the current `BoxStyle` of `id`, or `None` if `id` is not live.
pub fn LayoutTree::style(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @style.BoxStyle? {
  if !self.is_alive(id) {
    return None
  }
  Some(self.slots[id.index()].style)
}

///|
/// Sets the `BoxStyle` of `id`. Short-circuits without marking dirty when the
/// new style equals the current style. Returns `false` if `id` is not live.
pub fn LayoutTree::set_style(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  style : @style.BoxStyle,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let idx = id.index()
  let slot = self.slots[idx]
  if slot.style == style {
    return true
  }
  slot.style = style
  self.mark_style_dirty_idx(idx)
  true
}

///|
/// Returns the text content of `id`, or `None` if `id` is not live or has no
/// text attached.
pub fn LayoutTree::text(self : LayoutTree, id : @geom.LayoutNodeId) -> String? {
  if !self.is_alive(id) {
    return None
  }
  self.slots[id.index()].text
}

///|
/// Returns the `TextStyle` of `id`, or `None` if `id` is not live or has no
/// text attached.
pub fn LayoutTree::text_style(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @text.TextStyle? {
  if !self.is_alive(id) {
    return None
  }
  self.slots[id.index()].text_style
}

///|
/// Returns `true` iff `id` is live and currently carries text content.
pub fn LayoutTree::is_text_node(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  self.slots[id.index()].text is Some(_)
}

///|
/// Sets the text content and `TextStyle` of `id`. Short-circuits without
/// marking dirty or invalidating `MeasureCache` when both values are equal to
/// the current values. Returns `false` if `id` is not live.
pub fn LayoutTree::set_text(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  text : String,
  text_style~ : @text.TextStyle = @text.TextStyle::default(),
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let idx = id.index()
  let slot = self.slots[idx]
  match (slot.text, slot.text_style) {
    (Some(cur_text), Some(cur_style)) =>
      if cur_text == text && cur_style == text_style {
        return true
      }
    _ => ()
  }
  slot.text = Some(text)
  slot.text_style = Some(text_style)
  if slot.measure_cache is Some(cache) {
    cache.invalidate()
    if cache.pending_retirement_count() > 0 {
      self.record_pending_measure_drain_idx(idx)
    }
  }
  self.mark_text_dirty_idx(idx)
  true
}

///|
/// Clears text content and `TextStyle` from `id`, invalidating cached probe
/// measurements while preserving any adopted `ShapedTextId` until the next
/// layout commit or node removal. Returns `false` if `id` is not live.
pub fn LayoutTree::clear_text(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let idx = id.index()
  let slot = self.slots[idx]
  if slot.text is None && slot.text_style is None {
    return true
  }
  slot.text = None
  slot.text_style = None
  if slot.measure_cache is Some(cache) {
    cache.invalidate()
    if cache.pending_retirement_count() > 0 {
      self.record_pending_measure_drain_idx(idx)
    }
  }
  self.mark_text_dirty_idx(idx)
  true
}

///|
/// Returns `true` iff `id` is live and currently marked dirty (either itself
/// or via a dirty descendant).
pub fn LayoutTree::is_dirty(self : LayoutTree, id : @geom.LayoutNodeId) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let slot = self.slots[id.index()]
  slot.style_dirty || slot.self_dirty || slot.has_dirty_descendant
}

///|
/// Returns the last committed `LayoutFrame` for `id`, or `None` if `id` is not
/// live or has not been committed in a visible layout tree.
pub fn LayoutTree::committed_frame(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutFrame? {
  if !self.is_alive(id) {
    return None
  }
  self.slots[id.index()].committed_frame
}

///|
/// Returns `true` iff `id` is live and currently qualifies as a
/// `RelayoutBoundary` (committed frame + valid cached layout input/origin +
/// `BoxStyle::is_relayout_boundary_candidate_in_parent`).
pub fn LayoutTree::is_relayout_boundary(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  self.is_relayout_boundary_idx(id.index())
}

///|
/// Drains and returns all retired `ShapedTextId` handles accumulated from
/// invalidated text caches and removed nodes (deduplicated).
pub fn LayoutTree::drain_retired_shaped_texts(
  self : LayoutTree,
) -> Array[@geom.ShapedTextId] {
  self.flush_pending_measure_drains()
  if self.pending_retired_shaped.is_empty() {
    return []
  }
  let out = self.pending_retired_shaped.copy()
  self.pending_retired_shaped.clear()
  self.pending_retired_shaped_set.clear()
  out
}

///|
/// Drains all retired `ShapedTextId` handles and invokes `measurer.release(id)`
/// once for each, returning the count of released handles.
pub fn LayoutTree::release_retired_shaped_texts(
  self : LayoutTree,
  measurer : &@text.TextMeasurer,
) -> Int32 {
  let retired = self.drain_retired_shaped_texts()
  for shaped_id in retired {
    measurer.release(shaped_id)
  }
  retired.length()
}

///|
/// Captures a real-time diagnostic snapshot of retained resources in this tree.
pub fn LayoutTree::diagnostics(self : LayoutTree) -> RetainedDiagnostics {
  let mut cached_measure_entries : Int32 = 0
  let mut active_shaped_texts : Int32 = self.pending_retired_shaped.length()
  for slot in self.slots {
    if slot.alive {
      if slot.measure_cache is Some(cache) {
        cached_measure_entries = cached_measure_entries +
          cache.cached_entry_count()
        active_shaped_texts = active_shaped_texts +
          cache.live_shaped_count() +
          cache.pending_retirement_count()
      }
    }
  }
  {
    active_nodes: self.allocator.live_count(),
    active_style_bindings: self.active_style_bindings,
    active_text_bindings: self.active_text_bindings,
    active_children_bindings: self.active_children_bindings,
    cached_measure_entries,
    active_shaped_texts,
  }
}
