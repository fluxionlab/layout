///|
/// Unbinds any reactive `BoxStyle` binding on `id`, idempotently disposing the
/// underlying `@delta.EffectHandle`. Returns `true` if a binding was removed.
pub fn LayoutTree::unbind_style(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let slot = self.slots[id.index()]
  match slot.style_binding {
    Some(handle) => {
      slot.style_binding = None
      self.active_style_bindings = self.active_style_bindings - 1
      handle.dispose()
      true
    }
    None => false
  }
}

///|
/// Returns `true` iff `id` is live and currently has a reactive style binding.
pub fn LayoutTree::has_style_binding(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  self.slots[id.index()].style_binding is Some(_)
}

///|
/// Binds `id`'s `BoxStyle` to a trackable reader closure (supporting `Atom`,
/// `Computed`, and arbitrary inline reactive expressions) with an optional
/// `@delta.Scheduler`.
///
/// The effect is created under `rt.without_owner` so the node slot acts as its
/// sole lifecycle owner; re-binding, manual `remove_node`, and outer
/// `OwnerScope::dispose()` all release it idempotently. Equal values
/// short-circuit without marking the node dirty. If cleanup installs a new
/// binding, it wins and this call returns false.
pub fn LayoutTree::bind_style(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  scheduler? : &@delta.Scheduler,
  reader : () -> @style.BoxStyle,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  ignore(self.unbind_style(id))
  if !self.is_alive(id) || self.slots[id.index()].style_binding is Some(_) {
    return false
  }
  let effect = self.rt.without_owner(fn() {
    @delta.autorun_with_options(self.rt, scheduler?, fn(_ctx) {
      let next_style = reader()
      if !self.is_alive(id) {
        return
      }
      ignore(self.set_style(id, next_style))
    })
  })
  if !self.is_alive(id) {
    effect.dispose()
    return false
  }
  let slot = self.slots[id.index()]
  if slot.style_binding is Some(prev) {
    slot.style_binding = None
    self.active_style_bindings = self.active_style_bindings - 1
    prev.dispose()
    // Cleanup may have removed this generation or installed a later binding.
    // Keep the replacement and discard our unregistered effect without retry.
    if !self.is_alive(id) || slot.style_binding is Some(_) {
      effect.dispose()
      return false
    }
  }
  self.slots[id.index()].style_binding = Some(effect)
  self.active_style_bindings = self.active_style_bindings + 1
  true
}

///|
/// Unbinds any reactive text binding on `id`, idempotently disposing the
/// underlying `@delta.EffectHandle`. Returns `true` if a binding was removed.
pub fn LayoutTree::unbind_text(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let slot = self.slots[id.index()]
  match slot.text_binding {
    Some(handle) => {
      slot.text_binding = None
      self.active_text_bindings = self.active_text_bindings - 1
      handle.dispose()
      true
    }
    None => false
  }
}

///|
/// Returns `true` iff `id` is live and currently has a reactive text binding.
pub fn LayoutTree::has_text_binding(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  self.slots[id.index()].text_binding is Some(_)
}

///|
/// Binds `id`'s text content and `TextStyle` to a trackable reader closure
/// with an optional `@delta.Scheduler`.
///
/// The effect is owned exclusively by the node slot via `rt.without_owner`.
/// Equal `(String, TextStyle)` values short-circuit without marking dirty or
/// invalidating `MeasureCache`. A replacement installed during cleanup wins
/// and this call returns false.
pub fn LayoutTree::bind_text(
  self : LayoutTree,
  id : @geom.LayoutNodeId,
  scheduler? : &@delta.Scheduler,
  reader : () -> (String, @text.TextStyle),
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  ignore(self.unbind_text(id))
  if !self.is_alive(id) || self.slots[id.index()].text_binding is Some(_) {
    return false
  }
  let effect = self.rt.without_owner(fn() {
    @delta.autorun_with_options(self.rt, scheduler?, fn(_ctx) {
      let (next_text, next_text_style) = reader()
      if !self.is_alive(id) {
        return
      }
      ignore(self.set_text(id, next_text, text_style=next_text_style))
    })
  })
  if !self.is_alive(id) {
    effect.dispose()
    return false
  }
  let slot = self.slots[id.index()]
  if slot.text_binding is Some(prev) {
    slot.text_binding = None
    self.active_text_bindings = self.active_text_bindings - 1
    prev.dispose()
    // Cleanup may have removed this generation or installed a later binding.
    // Keep the replacement and discard our unregistered effect without retry.
    if !self.is_alive(id) || slot.text_binding is Some(_) {
      effect.dispose()
      return false
    }
  }
  self.slots[id.index()].text_binding = Some(effect)
  self.active_text_bindings = self.active_text_bindings + 1
  true
}

///|
/// Unbinds any reactive `RxList` children binding on `parent_id`, idempotently
/// disposing the underlying `@delta.PatchSubscription`. Returns `true` if a
/// binding was removed.
pub fn LayoutTree::unbind_children(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(parent_id) {
    return false
  }
  let slot = self.slots[parent_id.index()]
  match slot.children_binding {
    Some(sub) => {
      slot.children_binding = None
      slot.children_synced = false
      self.active_children_bindings = self.active_children_bindings - 1
      sub.dispose()
      true
    }
    None => false
  }
}

///|
/// Returns `true` iff `parent_id` is live and currently has a reactive
/// `RxList` children binding.
pub fn LayoutTree::has_children_binding(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(parent_id) {
    return false
  }
  self.slots[parent_id.index()].children_binding is Some(_)
}

///|
/// Applies a batch of `@delta.ListPatch` deltas to `parent_id` incrementally.
/// If any patch cannot be applied cleanly (due to invalid/stale/cyclic/duplicate
/// handles or external concurrent mutation), falls back to synchronizing from
/// `rx_list.peek_array()` and immediately breaks out of the batch loop because
/// `peek_array()` already reflects the post-batch state.
fn LayoutTree::apply_children_patches(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  rx_list : @delta.RxList[@geom.LayoutNodeId],
  patches : Array[@delta.ListPatch[@geom.LayoutNodeId]],
) -> Unit {
  if !self.is_alive(parent_id) {
    return
  }
  let p_idx = parent_id.index()
  if !self.slots[p_idx].children_synced {
    self.slots[p_idx].children_synced = self.sync_children_sanitized(
      parent_id,
      rx_list.peek_array(),
    )
    return
  }
  for patch in patches {
    let applied = match patch {
      @delta.ListPatch::Splice(start~, delete_count~, deleted~, inserted~) =>
        self.apply_splice_patch(p_idx, start, delete_count, deleted, inserted)
      @delta.ListPatch::SetAt(index~, old_value~, new_value~) =>
        self.apply_set_at_patch(p_idx, index, old_value, new_value)
      @delta.ListPatch::Reorder(info) => self.apply_reorder_patch(p_idx, info)
      @delta.ListPatch::Clear(deleted=_) => self.apply_clear_patch(p_idx)
      @delta.ListPatch::ReplaceAll(old_items=_, new_items~) =>
        self.apply_replace_all_patch(p_idx, new_items)
    }
    if !applied {
      self.slots[p_idx].children_synced = self.sync_children_sanitized(
        parent_id,
        rx_list.peek_array(),
      )
      return
    }
  }
  self.slots[p_idx].children_synced = true
}

///|
/// Binds `parent_id`'s direct children to `rx_list`, synchronizing initial
/// children via `rx_list.peek_array()` and applying subsequent `ListPatch`
/// updates (`Splice`, `SetAt`, `Reorder`, `Clear`, `ReplaceAll`) incrementally
/// without rebuilding unaffected siblings. Locating indices walks sibling
/// links. Cycle checks walk parent links. Desynchronization requires a snapshot.
///
/// Safely returns `false` with zero subscription when `parent_id` is not live
/// or `rx_list` has been disposed.
pub fn LayoutTree::bind_children(
  self : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  rx_list : @delta.RxList[@geom.LayoutNodeId],
  scheduler? : &@delta.Scheduler,
) -> Bool {
  if !self.is_alive(parent_id) || !rx_list.is_alive() {
    return false
  }
  ignore(self.unbind_children(parent_id))
  if !self.is_alive(parent_id) || !rx_list.is_alive() {
    return false
  }
  let synced = self.sync_children_sanitized(parent_id, rx_list.peek_array())
  let sub = self.rt.without_owner(fn() {
    rx_list.on_change(scheduler?, fn(patches) {
      if !self.is_alive(parent_id) {
        return
      }
      self.apply_children_patches(parent_id, rx_list, patches)
    })
  })
  if !self.is_alive(parent_id) {
    sub.dispose()
    return false
  }
  let p_slot = self.slots[parent_id.index()]
  p_slot.children_binding = Some(sub)
  p_slot.children_synced = synced
  self.active_children_bindings = self.active_children_bindings + 1
  true
}
