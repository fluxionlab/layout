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
  priv shaped_texts : @text.ShapedTextLedger
  priv mut pending_tags : Map[@geom.LayoutNodeId, Unit]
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
    shaped_texts: @text.ShapedTextLedger::new(),
    pending_tags: {},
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
/// A managed node owns a cleanup registration in a dedicated child scope.
/// Manual removal detaches it immediately. During owner disposal, the child
/// runs before the parent's own cleanup callbacks, even if collection was paused.
/// Early removal can reorder siblings via delta's swap removal.
/// A missing ambient owner gives a standalone node. An explicit foreign, stale
/// or disposing owner returns an invalid handle without allocating a slot.
pub fn LayoutTree::create_node(
  self : LayoutTree,
  style~ : @style.BoxStyle = @style.BoxStyle::default(),
  user_tag~ : UInt64 = 0UL,
  owner? : @delta.OwnerScope,
) -> @geom.LayoutNodeId {
  let cleanup = self.rt.try_create_child_scope(owner?)
  if cleanup is None && owner is Some(_) {
    return @geom.LayoutNodeId::invalid()
  }
  let id = self.allocate_slot(style, user_tag)
  if cleanup is Some(scope) {
    self.slots[id.index()].cleanup_scope = Some(scope.id())
    scope.on_cleanup(fn() { ignore(self.remove_node(id)) })
  }
  id
}

///|
/// Convenience constructor that creates a node and initializes its text
/// content and `TextStyle`. Returns `LayoutNodeId::invalid()` if `owner` is
/// foreign, disposed or currently disposing.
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
/// Detaches `id` and iteratively invalidates the subtree before disposing
/// node scopes and reactive bindings. Drops all probe and adopted references
/// in the shared ledger, queuing only IDs that lose their last reference.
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
  let scopes_to_dispose : Array[@delta.ScopeId] = []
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
    if slot.cleanup_scope is Some(scope_id) {
      scopes_to_dispose.push(scope_id)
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
    self.pending_tags.remove(node_id)
    slot.reset_dead()
    ignore(self.allocator.free(node_id))
  }
  // All generations in the subtree are now invalid. Child callbacks can
  // reenter remove_node, and effect cleanups may even reuse the freed slots.
  for scope_id in scopes_to_dispose {
    self.rt.dispose_scope(scope_id)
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
/// Updates metadata without dirtying geometry. Coalesces to the final tag per
/// generation. Until the next visible commit, Remove uses the previous tag.
/// Returns `false` if `id` is not live.
pub fn LayoutTree::set_user_tag(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  user_tag : UInt64,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let slot = self.slots[id.index()]
  if slot.user_tag == user_tag {
    return true
  }
  slot.user_tag = user_tag
  if slot.has_committed_frame {
    if user_tag == slot.committed_user_tag {
      self.pending_tags.remove(id)
    } else {
      self.pending_tags.set(id, ())
    }
  }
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
  self.invalidate_text_idx(idx)
  true
}

///|
fn LayoutTree::invalidate_text_idx(self : LayoutTree, idx : Int32) -> Unit {
  if self.slots[idx].measure_cache is Some(cache) {
    cache.invalidate()
  }
  self.mark_text_dirty_idx(idx)
}

///|
/// Invalidates cached probes and layout for a live node carrying text, keeping
/// its adopted ID until the next layout or removal. Returns false for stale
/// handles or nodes without text. For global font changes, invalidate each
/// affected text node before computing with the same host resource pool.
pub fn LayoutTree::invalidate_text_measurement(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_text_node(id) {
    return false
  }
  self.invalidate_text_idx(id.index())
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
  self.invalidate_text_idx(idx)
  true
}

///|
/// Returns `true` iff `id` is live and marked dirty for layout (either itself
/// or via a dirty descendant). Tag-only changes do not mark layout dirty.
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
/// Takes this tree's pending last-reference notices in final retirement order.
/// An ID reacquired by any cache before draining has no pending notice.
pub fn LayoutTree::drain_retired_shaped_texts(
  self : LayoutTree,
) -> Array[@geom.ShapedTextId] {
  self.shaped_texts.drain_retired()
}

///|
/// Sends one `measurer.release(id)` per pending ID to the same resource pool
/// used for measurement. Call after teardown if no further compute will run.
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
/// Counts cached entries by scanning arena slots on explicit request.
/// Shaped ID counts come directly from the tree's shared ledger.
pub fn LayoutTree::diagnostics(self : LayoutTree) -> RetainedDiagnostics {
  let mut cached_measure_entries : Int32 = 0
  for slot in self.slots {
    if slot.alive {
      if slot.measure_cache is Some(cache) {
        cached_measure_entries = cached_measure_entries +
          cache.cached_entry_count()
      }
    }
  }
  {
    active_nodes: self.allocator.live_count(),
    active_style_bindings: self.active_style_bindings,
    active_text_bindings: self.active_text_bindings,
    active_children_bindings: self.active_children_bindings,
    cached_measure_entries,
    active_shaped_texts: self.shaped_texts.retained_count(),
  }
}
