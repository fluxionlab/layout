///|
/// Returns `true` if attaching `child_idx` under `parent_idx` would form a
/// cycle (including self-parenting `parent_idx == child_idx` or making an
/// ancestor of `parent_idx` a child of `parent_idx`).
fn LayoutTree::would_create_cycle_idx(
  self : LayoutTree,
  parent_idx : Int32,
  child_idx : Int32,
) -> Bool {
  let mut cur = parent_idx
  while cur != NO_NODE {
    if cur == child_idx {
      return true
    }
    cur = self.slots[cur].parent
  }
  false
}

///|
/// Locates the `index`-th child slot index of `parent_idx`, walking from the
/// nearer end of the intrusive doubly-linked list. Returns `NO_NODE` if out of
/// bounds.
fn LayoutTree::node_at_idx(
  self : LayoutTree,
  parent_idx : Int32,
  index : Int32,
) -> Int32 {
  let count = self.slots[parent_idx].child_count
  if index < 0 || index >= count {
    return NO_NODE
  }
  if index <= count / 2 {
    let mut cur = self.slots[parent_idx].first_child
    for _i = 0; _i < index; _i = _i + 1 {
      cur = self.slots[cur].next_sibling
    }
    cur
  } else {
    let mut cur = self.slots[parent_idx].last_child
    for _i = count - 1; _i > index; _i = _i - 1 {
      cur = self.slots[cur].prev_sibling
    }
    cur
  }
}

///|
/// Unlinks `child_idx` from its current parent in O(1), returning the former
/// parent slot index (or `NO_NODE` if `child_idx` had no parent).
fn LayoutTree::detach_from_parent_idx(
  self : LayoutTree,
  child_idx : Int32,
) -> Int32 {
  let slot = self.slots[child_idx]
  let parent_idx = slot.parent
  if parent_idx == NO_NODE {
    return NO_NODE
  }
  let prev = slot.prev_sibling
  let next = slot.next_sibling
  if prev != NO_NODE {
    self.slots[prev].next_sibling = next
  } else {
    self.slots[parent_idx].first_child = next
  }
  if next != NO_NODE {
    self.slots[next].prev_sibling = prev
  } else {
    self.slots[parent_idx].last_child = prev
  }
  slot.parent = NO_NODE
  slot.prev_sibling = NO_NODE
  slot.next_sibling = NO_NODE
  slot.dirty_propagated_epoch = -1
  self.slots[parent_idx].child_count = self.slots[parent_idx].child_count - 1
  self.slots[parent_idx].children_synced = false
  self.record_detached_committed_idx(child_idx)
  parent_idx
}

///|
/// Links detached `child_idx` into `parent_idx` immediately before `ref_idx`
/// (or at the tail when `ref_idx == NO_NODE`) in O(1).
fn LayoutTree::link_before_idx(
  self : LayoutTree,
  parent_idx : Int32,
  child_idx : Int32,
  ref_idx : Int32,
) -> Unit {
  let child = self.slots[child_idx]
  let parent = self.slots[parent_idx]
  child.parent = parent_idx
  if ref_idx == NO_NODE {
    let tail = parent.last_child
    child.prev_sibling = tail
    child.next_sibling = NO_NODE
    if tail != NO_NODE {
      self.slots[tail].next_sibling = child_idx
    } else {
      parent.first_child = child_idx
    }
    parent.last_child = child_idx
  } else {
    let prev = self.slots[ref_idx].prev_sibling
    child.prev_sibling = prev
    child.next_sibling = ref_idx
    self.slots[ref_idx].prev_sibling = child_idx
    if prev != NO_NODE {
      self.slots[prev].next_sibling = child_idx
    } else {
      parent.first_child = child_idx
    }
  }
  parent.child_count = parent.child_count + 1
  parent.children_synced = false
  self.record_detached_committed_idx(child_idx)
}

///|
/// Replaces `old_idx` (a direct child of `parent_idx`) in place with detached
/// `new_idx` in O(1), detaching `old_idx` without removing it from the Arena.
fn LayoutTree::replace_in_place_idx(
  self : LayoutTree,
  parent_idx : Int32,
  old_idx : Int32,
  new_idx : Int32,
) -> Unit {
  let old_slot = self.slots[old_idx]
  let new_slot = self.slots[new_idx]
  let prev = old_slot.prev_sibling
  let next = old_slot.next_sibling
  new_slot.parent = parent_idx
  new_slot.prev_sibling = prev
  new_slot.next_sibling = next
  if prev != NO_NODE {
    self.slots[prev].next_sibling = new_idx
  } else {
    self.slots[parent_idx].first_child = new_idx
  }
  if next != NO_NODE {
    self.slots[next].prev_sibling = new_idx
  } else {
    self.slots[parent_idx].last_child = new_idx
  }
  old_slot.parent = NO_NODE
  old_slot.prev_sibling = NO_NODE
  old_slot.next_sibling = NO_NODE
  self.slots[parent_idx].children_synced = false
  self.record_detached_committed_idx(old_idx)
  self.record_detached_committed_idx(new_idx)
}

///|
/// Appends `child_id` as the last child of `parent_id`.
///
/// Reparents `child_id` if it already belongs to another parent (or moves it
/// to the end if already a child of `parent_id`). Safely rejects invalid/stale
/// handles and any operation that would introduce a cycle.
pub fn LayoutTree::append_child(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  child_id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(parent_id) || !self.is_alive(child_id) {
    return false
  }
  let p_idx = parent_id.index()
  let c_idx = child_id.index()
  if self.would_create_cycle_idx(p_idx, c_idx) {
    return false
  }
  if self.slots[c_idx].parent == p_idx && self.slots[p_idx].last_child == c_idx {
    return true
  }
  let old_parent = self.detach_from_parent_idx(c_idx)
  self.link_before_idx(p_idx, c_idx, NO_NODE)
  if old_parent != NO_NODE && old_parent != p_idx {
    self.mark_descendant_dirty_idx(old_parent)
  }
  if old_parent != p_idx {
    self.mark_style_dirty_idx(c_idx)
  } else {
    self.mark_descendant_dirty_idx(p_idx)
  }
  true
}

///|
/// Inserts `child_id` at position `index` among `parent_id`'s children.
///
/// Valid `index` range is `0 <= index <= child_count(parent_id)`. If
/// `child_id` is already a child of `parent_id`, detaches it first and places
/// it at `min(index, new_child_count)`. Rejects invalid/stale handles,
/// out-of-range indices, and cycle-creating attachments.
pub fn LayoutTree::insert_child_at(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  index : Int32,
  child_id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(parent_id) || !self.is_alive(child_id) {
    return false
  }
  let p_idx = parent_id.index()
  let c_idx = child_id.index()
  let cur_count = self.slots[p_idx].child_count
  if index < 0 || index > cur_count {
    return false
  }
  if self.would_create_cycle_idx(p_idx, c_idx) {
    return false
  }
  let same_parent = self.slots[c_idx].parent == p_idx
  if same_parent {
    let target_idx = if index > cur_count - 1 { cur_count - 1 } else { index }
    if self.node_at_idx(p_idx, target_idx) == c_idx {
      return true
    }
    ignore(self.detach_from_parent_idx(c_idx))
    let ref_idx = if target_idx >= self.slots[p_idx].child_count {
      NO_NODE
    } else {
      self.node_at_idx(p_idx, target_idx)
    }
    self.link_before_idx(p_idx, c_idx, ref_idx)
    self.mark_descendant_dirty_idx(p_idx)
    return true
  }
  let old_parent = self.detach_from_parent_idx(c_idx)
  let ref_idx = if index == self.slots[p_idx].child_count {
    NO_NODE
  } else {
    self.node_at_idx(p_idx, index)
  }
  self.link_before_idx(p_idx, c_idx, ref_idx)
  if old_parent != NO_NODE {
    self.mark_descendant_dirty_idx(old_parent)
  }
  self.mark_style_dirty_idx(c_idx)
  true
}

///|
/// Detaches `child_id` from `parent_id` without removing `child_id` from the
/// Arena. Returns `false` if either handle is not live or `child_id` is not a
/// direct child of `parent_id`.
pub fn LayoutTree::remove_child(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  child_id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(parent_id) || !self.is_alive(child_id) {
    return false
  }
  let p_idx = parent_id.index()
  let c_idx = child_id.index()
  if self.slots[c_idx].parent != p_idx {
    return false
  }
  ignore(self.detach_from_parent_idx(c_idx))
  self.mark_descendant_dirty_idx(p_idx)
  true
}

///|
/// Replaces direct child `old_child_id` of `parent_id` in place with
/// `new_child_id`, detaching `old_child_id` without destroying it.
/// Safely rejects invalid/stale handles, non-children, and cycles.
pub fn LayoutTree::replace_child(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  old_child_id : @geom.LayoutNodeId,
  new_child_id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(parent_id) ||
    !self.is_alive(old_child_id) ||
    !self.is_alive(new_child_id) {
    return false
  }
  let p_idx = parent_id.index()
  let old_idx = old_child_id.index()
  let new_idx = new_child_id.index()
  if self.slots[old_idx].parent != p_idx {
    return false
  }
  if old_idx == new_idx {
    return true
  }
  if self.would_create_cycle_idx(p_idx, new_idx) {
    return false
  }
  let prev_parent = self.detach_from_parent_idx(new_idx)
  self.replace_in_place_idx(p_idx, old_idx, new_idx)
  if prev_parent != NO_NODE && prev_parent != p_idx {
    self.mark_descendant_dirty_idx(prev_parent)
  }
  if prev_parent != p_idx {
    self.mark_style_dirty_idx(new_idx)
  } else {
    self.mark_descendant_dirty_idx(p_idx)
  }
  true
}

///|
fn LayoutTree::children_equal_raw(
  self : LayoutTree,
  parent_idx : Int32,
  desired : Array[@geom.LayoutNodeId],
) -> Bool {
  if self.slots[parent_idx].child_count != desired.length() {
    return false
  }
  let mut cur = self.slots[parent_idx].first_child
  for expected in desired {
    if cur == NO_NODE || self.slots[cur].id != expected {
      return false
    }
    cur = self.slots[cur].next_sibling
  }
  cur == NO_NODE
}

///|
fn LayoutTree::apply_validated_children_idx(
  self : LayoutTree,
  p_idx : Int32,
  validated : Array[@geom.LayoutNodeId],
) -> Unit {
  if self.children_equal_raw(p_idx, validated) {
    return
  }
  // Track which incoming nodes were already children of `p_idx` so we only
  // mark newly reparented nodes self-dirty.
  let was_in_parent : Array[Bool] = Array(capacity=validated.length())
  for child_id in validated {
    was_in_parent.push(self.slots[child_id.index()].parent == p_idx)
  }
  // Detach all current children of `p_idx` without destroying them.
  let mut cur = self.slots[p_idx].first_child
  while cur != NO_NODE {
    let next = self.slots[cur].next_sibling
    let c_slot = self.slots[cur]
    c_slot.parent = NO_NODE
    c_slot.prev_sibling = NO_NODE
    c_slot.next_sibling = NO_NODE
    self.record_detached_committed_idx(cur)
    cur = next
  }
  self.slots[p_idx].first_child = NO_NODE
  self.slots[p_idx].last_child = NO_NODE
  self.slots[p_idx].child_count = 0
  self.slots[p_idx].children_synced = false
  // Link the validated sequence in order, detaching from any foreign parent.
  for i = 0; i < validated.length(); i = i + 1 {
    let c_idx = validated[i].index()
    let old_parent = self.detach_from_parent_idx(c_idx)
    if old_parent != NO_NODE && old_parent != p_idx {
      self.mark_descendant_dirty_idx(old_parent)
    }
    self.link_before_idx(p_idx, c_idx, NO_NODE)
    if !was_in_parent[i] {
      self.slots[c_idx].style_dirty = true
      self.slots[c_idx].self_dirty = true
      self.slots[c_idx].layout_cache.clear()
    }
  }
  self.mark_descendant_dirty_idx(p_idx)
}

///|
/// Atomically replaces `parent_id`'s entire child list with `new_children`.
///
/// Validates every handle before mutating: if any handle is invalid/stale,
/// duplicated, or would create a cycle, returns `false` and leaves the existing
/// topology untouched. Detached former children remain alive in the Arena.
pub fn LayoutTree::set_children(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  new_children : Array[@geom.LayoutNodeId],
) -> Bool {
  if !self.is_alive(parent_id) {
    return false
  }
  let p_idx = parent_id.index()
  let seen : Map[Int32, Unit] = Map([])
  for child_id in new_children {
    if !self.is_alive(child_id) {
      return false
    }
    let c_idx = child_id.index()
    if seen.contains(c_idx) {
      return false
    }
    if self.would_create_cycle_idx(p_idx, c_idx) {
      return false
    }
    seen.set(c_idx, ())
  }
  self.apply_validated_children_idx(p_idx, new_children)
  true
}

///|
/// Validates and applies `ReplaceAll` inside `bind_children`. Returns `true`
/// iff every item in `new_items` is live, distinct, and acyclic (leaving the
/// parent 1:1 synchronized with `new_items`).
fn LayoutTree::apply_replace_all_patch(
  self : LayoutTree,
  p_idx : Int32,
  new_items : Array[@geom.LayoutNodeId],
) -> Bool {
  let seen : Map[Int32, Unit] = Map([])
  for child_id in new_items {
    if !self.is_alive(child_id) {
      return false
    }
    let c_idx = child_id.index()
    if seen.contains(c_idx) {
      return false
    }
    if self.would_create_cycle_idx(p_idx, c_idx) {
      return false
    }
    seen.set(c_idx, ())
  }
  self.apply_validated_children_idx(p_idx, new_items)
  true
}

///|
/// Defensive fallback used by `bind_children` when an `RxList` contains
/// invalid, stale, cyclic, or duplicate handles (or when the bound parent's
/// child list was externally desynchronized): filters to the first valid,
/// acyclic occurrence of each live node and synchronizes `parent_id`'s children
/// without corrupting topology.
///
/// Returns `true` iff every element in `items` was retained without filtering
/// (i.e., `parent_id`'s children are now in exact 1:1 sync with `items`).
fn LayoutTree::sync_children_sanitized(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  items : Array[@geom.LayoutNodeId],
) -> Bool {
  if !self.is_alive(parent_id) {
    return false
  }
  let p_idx = parent_id.index()
  let filtered : Array[@geom.LayoutNodeId] = Array(capacity=items.length())
  let seen : Map[Int32, Unit] = Map([])
  for child_id in items {
    if !self.is_alive(child_id) {
      continue
    }
    let c_idx = child_id.index()
    if seen.contains(c_idx) {
      continue
    }
    if self.would_create_cycle_idx(p_idx, c_idx) {
      continue
    }
    seen.set(c_idx, ())
    filtered.push(child_id)
  }
  let exact_sync = filtered.length() == items.length()
  self.apply_validated_children_idx(p_idx, filtered)
  exact_sync
}

///|
/// Returns the parent of `id`, or `None` if `id` is not live or has no parent.
pub fn LayoutTree::parent(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  if !self.is_alive(id) {
    return None
  }
  let p_idx = self.slots[id.index()].parent
  if p_idx == NO_NODE {
    None
  } else {
    Some(self.slots[p_idx].id)
  }
}

///|
/// Returns the direct child count of `id` (or `0` if `id` is not live).
pub fn LayoutTree::child_count(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Int32 {
  if !self.is_alive(id) {
    return 0
  }
  self.slots[id.index()].child_count
}

///|
/// Returns the first child of `id`, or `None` if `id` is not live or empty.
pub fn LayoutTree::first_child(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  if !self.is_alive(id) {
    return None
  }
  let c_idx = self.slots[id.index()].first_child
  if c_idx == NO_NODE {
    None
  } else {
    Some(self.slots[c_idx].id)
  }
}

///|
/// Returns the last child of `id`, or `None` if `id` is not live or empty.
pub fn LayoutTree::last_child(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  if !self.is_alive(id) {
    return None
  }
  let c_idx = self.slots[id.index()].last_child
  if c_idx == NO_NODE {
    None
  } else {
    Some(self.slots[c_idx].id)
  }
}

///|
/// Returns the previous sibling of `id`, or `None` if `id` is not live or is
/// the first child / unparented.
pub fn LayoutTree::prev_sibling(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  if !self.is_alive(id) {
    return None
  }
  let prev = self.slots[id.index()].prev_sibling
  if prev == NO_NODE {
    None
  } else {
    Some(self.slots[prev].id)
  }
}

///|
/// Returns the next sibling of `id`, or `None` if `id` is not live or is the
/// last child / unparented.
pub fn LayoutTree::next_sibling(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  if !self.is_alive(id) {
    return None
  }
  let next = self.slots[id.index()].next_sibling
  if next == NO_NODE {
    None
  } else {
    Some(self.slots[next].id)
  }
}

///|
/// Returns the `index`-th direct child of `id`, or `None` if `id` is not live
/// or `index` is out of bounds.
pub fn LayoutTree::child_at(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  index : Int32,
) -> @geom.LayoutNodeId? {
  if !self.is_alive(id) {
    return None
  }
  let c_idx = self.node_at_idx(id.index(), index)
  if c_idx == NO_NODE {
    None
  } else {
    Some(self.slots[c_idx].id)
  }
}

///|
/// Returns a fresh `Array` of `id`'s direct children in sibling order.
/// Returns an empty array if `id` is not live.
pub fn LayoutTree::children(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Array[@geom.LayoutNodeId] {
  if !self.is_alive(id) {
    return []
  }
  let p_idx = id.index()
  let out : Array[@geom.LayoutNodeId] = Array(
    capacity=self.slots[p_idx].child_count,
  )
  let mut cur = self.slots[p_idx].first_child
  while cur != NO_NODE {
    out.push(self.slots[cur].id)
    cur = self.slots[cur].next_sibling
  }
  out
}

///|
/// Invokes `f` on each direct child of `id` in sibling order without allocating
/// an intermediate array.
pub fn LayoutTree::for_each_child(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  f : (@geom.LayoutNodeId) -> Unit,
) -> Unit {
  if !self.is_alive(id) {
    return
  }
  let mut cur = self.slots[id.index()].first_child
  while cur != NO_NODE {
    let next = self.slots[cur].next_sibling
    f(self.slots[cur].id)
    cur = next
  }
}

///|
/// Incrementally applies `ListPatch::Splice` to `parent_id`'s intrusive child
/// list in `O(|delete_count| + |inserted|)`. Returns `false` if preconditions
/// do not hold (desync, invalid/stale/cyclic/duplicate handle), signaling the
/// caller to perform a safe sanitized fallback.
fn LayoutTree::apply_splice_patch(
  self : LayoutTree,
  p_idx : Int32,
  start : Int32,
  delete_count : Int32,
  deleted : Array[@geom.LayoutNodeId],
  inserted : Array[@geom.LayoutNodeId],
) -> Bool {
  let count = self.slots[p_idx].child_count
  if start < 0 ||
    delete_count < 0 ||
    start + delete_count > count ||
    deleted.length() != delete_count {
    return false
  }
  if delete_count == 0 && inserted.is_empty() {
    return true
  }
  let start_node = if start == count {
    NO_NODE
  } else {
    self.node_at_idx(p_idx, start)
  }
  // Verify the deleted range matches `deleted` 1:1.
  let deleted_set : Map[Int32, Unit] = Map([])
  let mut cur = start_node
  for i = 0; i < delete_count; i = i + 1 {
    if cur == NO_NODE || self.slots[cur].id != deleted[i] {
      return false
    }
    deleted_set.set(cur, ())
    cur = self.slots[cur].next_sibling
  }
  let after_deleted = cur
  // Pre-validate all inserted nodes before mutating links.
  let seen_inserted : Map[Int32, Unit] = Map([])
  for ins_id in inserted {
    if !self.is_alive(ins_id) {
      return false
    }
    let c_idx = ins_id.index()
    if seen_inserted.contains(c_idx) {
      return false
    }
    if self.would_create_cycle_idx(p_idx, c_idx) {
      return false
    }
    // If already a remaining child of `p_idx` outside the deleted slice,
    // inserting it again would duplicate a child in the linked list -> fallback.
    if self.slots[c_idx].parent == p_idx && !deleted_set.contains(c_idx) {
      return false
    }
    seen_inserted.set(c_idx, ())
  }
  // Detach deleted range in O(delete_count) without destroying nodes.
  cur = start_node
  for _i = 0; _i < delete_count; _i = _i + 1 {
    let next = self.slots[cur].next_sibling
    ignore(self.detach_from_parent_idx(cur))
    cur = next
  }
  // Insert new nodes right before `after_deleted` in O(|inserted|).
  for ins_id in inserted {
    let c_idx = ins_id.index()
    let old_parent = self.detach_from_parent_idx(c_idx)
    self.link_before_idx(p_idx, c_idx, after_deleted)
    if old_parent != NO_NODE && old_parent != p_idx {
      self.mark_descendant_dirty_idx(old_parent)
    }
    if !deleted_set.contains(c_idx) {
      self.slots[c_idx].style_dirty = true
      self.slots[c_idx].self_dirty = true
      self.slots[c_idx].layout_cache.clear()
    }
  }
  self.mark_descendant_dirty_idx(p_idx)
  true
}

///|
/// Incrementally applies `ListPatch::SetAt` in O(1) link writes.
fn LayoutTree::apply_set_at_patch(
  self : LayoutTree,
  p_idx : Int32,
  index : Int32,
  old_value : @geom.LayoutNodeId,
  new_value : @geom.LayoutNodeId,
) -> Bool {
  let count = self.slots[p_idx].child_count
  if index < 0 || index >= count {
    return false
  }
  let target_idx = self.node_at_idx(p_idx, index)
  if target_idx == NO_NODE || self.slots[target_idx].id != old_value {
    return false
  }
  if old_value == new_value {
    return true
  }
  if !self.is_alive(new_value) {
    return false
  }
  let new_idx = new_value.index()
  if self.would_create_cycle_idx(p_idx, new_idx) {
    return false
  }
  // Reject duplicate sibling in incremental path -> fallback.
  if self.slots[new_idx].parent == p_idx {
    return false
  }
  let old_parent = self.detach_from_parent_idx(new_idx)
  self.replace_in_place_idx(p_idx, target_idx, new_idx)
  if old_parent != NO_NODE && old_parent != p_idx {
    self.mark_descendant_dirty_idx(old_parent)
  }
  self.mark_style_dirty_idx(new_idx)
  true
}

///|
/// O(1) boundary pointer splice for canonical `Reposition`: moves the
/// contiguous block `[start, start + limit)` so it lands at
/// `[new_start, new_start + limit)`.
fn LayoutTree::apply_reposition_idx(
  self : LayoutTree,
  p_idx : Int32,
  start : Int32,
  new_start : Int32,
  limit : Int32,
) -> Bool {
  let n = self.slots[p_idx].child_count
  if limit <= 0 || start == new_start {
    return true
  }
  if start < 0 || new_start < 0 || start + limit > n || new_start + limit > n {
    return false
  }
  let head = self.node_at_idx(p_idx, start)
  let mut tail = head
  for _i = 1; _i < limit; _i = _i + 1 {
    tail = self.slots[tail].next_sibling
  }
  // Unlink sub-chain [head..tail] in O(1).
  let before = self.slots[head].prev_sibling
  let after = self.slots[tail].next_sibling
  if before != NO_NODE {
    self.slots[before].next_sibling = after
  } else {
    self.slots[p_idx].first_child = after
  }
  if after != NO_NODE {
    self.slots[after].prev_sibling = before
  } else {
    self.slots[p_idx].last_child = before
  }
  self.slots[p_idx].child_count = n - limit
  // Splice [head..tail] at index `new_start` of the shortened list.
  let target_ref = if new_start >= self.slots[p_idx].child_count {
    NO_NODE
  } else {
    self.node_at_idx(p_idx, new_start)
  }
  if target_ref == NO_NODE {
    let t = self.slots[p_idx].last_child
    self.slots[head].prev_sibling = t
    self.slots[tail].next_sibling = NO_NODE
    if t != NO_NODE {
      self.slots[t].next_sibling = head
    } else {
      self.slots[p_idx].first_child = head
    }
    self.slots[p_idx].last_child = tail
  } else {
    let pr = self.slots[target_ref].prev_sibling
    self.slots[head].prev_sibling = pr
    self.slots[tail].next_sibling = target_ref
    self.slots[target_ref].prev_sibling = tail
    if pr != NO_NODE {
      self.slots[pr].next_sibling = head
    } else {
      self.slots[p_idx].first_child = head
    }
  }
  self.slots[p_idx].child_count = n
  self.mark_descendant_dirty_idx(p_idx)
  true
}

///|
/// O(1) boundary pointer swap for canonical non-overlapping block `Swap`.
fn LayoutTree::apply_swap_idx(
  self : LayoutTree,
  p_idx : Int32,
  start : Int32,
  new_start : Int32,
  limit : Int32,
) -> Bool {
  let n = self.slots[p_idx].child_count
  if limit <= 0 || start == new_start {
    return true
  }
  let a_start = if start < new_start { start } else { new_start }
  let b_start = if start > new_start { start } else { new_start }
  if a_start < 0 || b_start + limit > n || a_start + limit > b_start {
    return false
  }
  let a_head = self.node_at_idx(p_idx, a_start)
  let mut a_tail = a_head
  for _i = 1; _i < limit; _i = _i + 1 {
    a_tail = self.slots[a_tail].next_sibling
  }
  let b_head = self.node_at_idx(p_idx, b_start)
  let mut b_tail = b_head
  for _i = 1; _i < limit; _i = _i + 1 {
    b_tail = self.slots[b_tail].next_sibling
  }
  let a_prev = self.slots[a_head].prev_sibling
  let a_next = self.slots[a_tail].next_sibling
  let b_prev = self.slots[b_head].prev_sibling
  let b_next = self.slots[b_tail].next_sibling
  if a_next == b_head {
    // Adjacent blocks: [a_prev] <-> [b_head..b_tail] <-> [a_head..a_tail] <-> [b_next]
    if a_prev != NO_NODE {
      self.slots[a_prev].next_sibling = b_head
    } else {
      self.slots[p_idx].first_child = b_head
    }
    self.slots[b_head].prev_sibling = a_prev
    self.slots[b_tail].next_sibling = a_head
    self.slots[a_head].prev_sibling = b_tail
    self.slots[a_tail].next_sibling = b_next
    if b_next != NO_NODE {
      self.slots[b_next].prev_sibling = a_tail
    } else {
      self.slots[p_idx].last_child = a_tail
    }
  } else {
    // Non-adjacent blocks
    if a_prev != NO_NODE {
      self.slots[a_prev].next_sibling = b_head
    } else {
      self.slots[p_idx].first_child = b_head
    }
    self.slots[b_head].prev_sibling = a_prev
    self.slots[b_tail].next_sibling = a_next
    self.slots[a_next].prev_sibling = b_tail
    self.slots[b_prev].next_sibling = a_head
    self.slots[a_head].prev_sibling = b_prev
    self.slots[a_tail].next_sibling = b_next
    if b_next != NO_NODE {
      self.slots[b_next].prev_sibling = a_tail
    } else {
      self.slots[p_idx].last_child = a_tail
    }
  }
  self.mark_descendant_dirty_idx(p_idx)
  true
}

///|
/// Incrementally applies `ListPatch::Reorder` to `parent_id`'s child list:
/// - Canonical `Reposition` -> O(1) boundary pointer splice
/// - Canonical `Swap` -> O(1) boundary pointer swap
/// - `Sort` permutation / explicit moves -> relinks only `affected_range`
fn LayoutTree::apply_reorder_patch(
  self : LayoutTree,
  p_idx : Int32,
  info : @delta.ReorderInfo,
) -> Bool {
  if info.moved_count == 0 {
    return true
  }
  let n = self.slots[p_idx].child_count
  if info.is_permutation() && info.permutation_length() != n {
    return false
  }
  if info.is_canonical_reposition() {
    match (info.start, info.new_start, info.limit) {
      (Some(start), Some(new_start), Some(limit)) =>
        return self.apply_reposition_idx(p_idx, start, new_start, limit)
      _ => return false
    }
  }
  if info.is_canonical_swap() {
    match (info.start, info.new_start, info.limit) {
      (Some(start), Some(new_start), Some(limit)) =>
        return self.apply_swap_idx(p_idx, start, new_start, limit)
      _ => return false
    }
  }
  match info.affected_range {
    None => true
    Some((lo, hi)) => {
      if lo < 0 || hi >= n || lo > hi {
        return false
      }
      let range_len = hi - lo + 1
      let old_slice : Array[Int32] = Array(capacity=range_len)
      let mut cur = self.node_at_idx(p_idx, lo)
      for _i = 0; _i < range_len; _i = _i + 1 {
        if cur == NO_NODE {
          return false
        }
        old_slice.push(cur)
        cur = self.slots[cur].next_sibling
      }
      let before = self.slots[old_slice[0]].prev_sibling
      let after = self.slots[old_slice[range_len - 1]].next_sibling
      let new_slice = old_slice.copy()
      let src_used = FixedArray::make(range_len, false)
      let dest_used = FixedArray::make(range_len, false)
      let valid = Ref(true)
      info.for_each_move(fn(old_idx, new_idx) {
        if !valid.val || old_idx == new_idx {
          return
        }
        if old_idx < lo || old_idx > hi || new_idx < lo || new_idx > hi {
          valid.val = false
          return
        }
        let s = old_idx - lo
        let d = new_idx - lo
        if src_used[s] || dest_used[d] {
          valid.val = false
          return
        }
        src_used[s] = true
        dest_used[d] = true
        new_slice[d] = old_slice[s]
      })
      if !valid.val {
        return false
      }
      for k = 0; k < range_len; k = k + 1 {
        if src_used[k] != dest_used[k] {
          return false
        }
      }
      // Relink only [lo..=hi] between `before` and `after`.
      for i = 0; i < range_len; i = i + 1 {
        let node = new_slice[i]
        self.slots[node].prev_sibling = if i == 0 {
          before
        } else {
          new_slice[i - 1]
        }
        self.slots[node].next_sibling = if i == range_len - 1 {
          after
        } else {
          new_slice[i + 1]
        }
      }
      if before != NO_NODE {
        self.slots[before].next_sibling = new_slice[0]
      } else {
        self.slots[p_idx].first_child = new_slice[0]
      }
      if after != NO_NODE {
        self.slots[after].prev_sibling = new_slice[range_len - 1]
      } else {
        self.slots[p_idx].last_child = new_slice[range_len - 1]
      }
      self.mark_descendant_dirty_idx(p_idx)
      true
    }
  }
}

///|
/// Incrementally applies `ListPatch::Clear`: detaches all children of `p_idx`
/// without destroying any node in the Arena.
fn LayoutTree::apply_clear_patch(self : LayoutTree, p_idx : Int32) -> Bool {
  if self.slots[p_idx].child_count == 0 {
    return true
  }
  let mut cur = self.slots[p_idx].first_child
  while cur != NO_NODE {
    let next = self.slots[cur].next_sibling
    let c_slot = self.slots[cur]
    c_slot.parent = NO_NODE
    c_slot.prev_sibling = NO_NODE
    c_slot.next_sibling = NO_NODE
    self.record_detached_committed_idx(cur)
    cur = next
  }
  self.slots[p_idx].first_child = NO_NODE
  self.slots[p_idx].last_child = NO_NODE
  self.slots[p_idx].child_count = 0
  self.slots[p_idx].children_synced = false
  self.mark_descendant_dirty_idx(p_idx)
  true
}
