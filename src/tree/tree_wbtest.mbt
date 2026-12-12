///|
/// White-box verification of intrusive doubly-linked list invariants on `parent`.
fn assert_links_consistent(
  tree : LayoutTree,
  parent_id : @geom.LayoutNodeId,
  expected : Array[@geom.LayoutNodeId],
) -> Unit raise {
  assert_true(tree.is_alive(parent_id))
  let p_idx = parent_id.index()
  let p_slot = tree.slots[p_idx]
  assert_eq(p_slot.child_count, expected.length())
  if expected.is_empty() {
    assert_eq(p_slot.first_child, NO_NODE)
    assert_eq(p_slot.last_child, NO_NODE)
    return
  }
  // Forward walk
  let forward : Array[@geom.LayoutNodeId] = []
  let mut cur = p_slot.first_child
  let mut prev = NO_NODE
  while cur != NO_NODE {
    let slot = tree.slots[cur]
    assert_true(slot.alive)
    assert_eq(slot.parent, p_idx)
    assert_eq(slot.prev_sibling, prev)
    forward.push(slot.id)
    prev = cur
    cur = slot.next_sibling
  }
  assert_eq(prev, p_slot.last_child)
  assert_eq(forward, expected)
  // Backward walk
  let backward : Array[@geom.LayoutNodeId] = []
  let mut rcur = p_slot.last_child
  let mut next = NO_NODE
  while rcur != NO_NODE {
    let slot = tree.slots[rcur]
    assert_true(slot.alive)
    assert_eq(slot.parent, p_idx)
    assert_eq(slot.next_sibling, next)
    backward.push(slot.id)
    next = rcur
    rcur = slot.prev_sibling
  }
  assert_eq(next, p_slot.first_child)
  backward.rev_in_place()
  assert_eq(backward, expected)
}

///|
fn clear_all_dirty_flags(tree : LayoutTree) -> Unit {
  for slot in tree.slots {
    slot.style_dirty = false
    slot.self_dirty = false
    slot.has_dirty_descendant = false
  }
}

///|
test "wb: intrusive doubly-linked list invariants across all 5 ListPatch kinds" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = LayoutTree::new(rt)
  rt.with_scope(scope, () => {
    let parent = tree.create_node()
    let nodes : Array[@geom.LayoutNodeId] = []
    for i = 0; i < 12; i = i + 1 {
      nodes.push(tree.create_node(user_tag=i.to_uint64()))
    }
    let initial = [
      nodes[0],
      nodes[1],
      nodes[2],
      nodes[3],
      nodes[4],
      nodes[5],
      nodes[6],
      nodes[7],
    ]
    let list = @delta.rx_list(rt, initial)
    assert_true(tree.bind_children(parent, list))
    assert_links_consistent(tree, parent, list.peek_array())

    // 1. Splice: push, pop, unshift, shift, mid replace
    list.push(nodes[8])
    assert_links_consistent(tree, parent, list.peek_array())
    ignore(list.pop())
    assert_links_consistent(tree, parent, list.peek_array())
    list.unshift(nodes[9])
    assert_links_consistent(tree, parent, list.peek_array())
    ignore(list.shift())
    assert_links_consistent(tree, parent, list.peek_array())
    ignore(list.splice(2, 2, inserted=[nodes[8], nodes[9], nodes[10]]))
    assert_links_consistent(tree, parent, list.peek_array())

    // 2. SetAt (distinct & equal)
    list.set(1, nodes[11])
    assert_links_consistent(tree, parent, list.peek_array())
    list.set(1, nodes[11])
    assert_links_consistent(tree, parent, list.peek_array())

    // 3. Reorder: Reposition (forward, backward, to head, to tail, block)
    list.reposition(1, 5, limit=2)
    assert_links_consistent(tree, parent, list.peek_array())
    list.reposition(6, 0, limit=3)
    assert_links_consistent(tree, parent, list.peek_array())
    list.reposition(0, 7, limit=2)
    assert_links_consistent(tree, parent, list.peek_array())
    list.reposition(4, 3, limit=1)
    assert_links_consistent(tree, parent, list.peek_array())

    // 4. Reorder: Swap (adjacent & non-adjacent, single & block)
    list.swap(0, 2, limit=2)
    assert_links_consistent(tree, parent, list.peek_array())
    list.swap(1, 6, limit=2)
    assert_links_consistent(tree, parent, list.peek_array())
    list.swap(0, 8, limit=1)
    assert_links_consistent(tree, parent, list.peek_array())

    // 5. Reorder: Sort permutation (full & partial range)
    list.sort_self(fn(a, b) {
      let ta = tree.user_tag(a).unwrap_or(0UL)
      let tb = tree.user_tag(b).unwrap_or(0UL)
      if ta < tb {
        -1
      } else if ta > tb {
        1
      } else {
        0
      }
    })
    assert_links_consistent(tree, parent, list.peek_array())

    // 6. Reorder: Explicit moves (3-cycle inside middle leaving ends untouched)
    list.reorder([(2, 4), (4, 6), (6, 2)])
    assert_links_consistent(tree, parent, list.peek_array())

    // 7. ReplaceAll
    list.replace_data([nodes[5], nodes[2], nodes[9], nodes[0]])
    assert_links_consistent(tree, parent, list.peek_array())

    // 8. Clear (must detach without destroying children)
    list.clear()
    assert_links_consistent(tree, parent, [])
    for n in nodes {
      assert_true(tree.is_alive(n))
      assert_eq(tree.parent(n), None)
    }
  })
  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "wb: bind_style and bind_text equality short-circuit avoids dirtying clean nodes" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = LayoutTree::new(rt)
  rt.with_scope(scope, () => {
    let parent = tree.create_node()
    let child = tree.create_node()
    assert_true(tree.append_child(parent, child))

    let trigger = @delta.atom(rt, 0)
    let style_comp = @delta.computed(rt, fn() {
      let v = trigger.get()
      // Values 0 and 1 both map to width 100.0; value 2 maps to 200.0
      let w = if v < 2 { 100.0 } else { 200.0 }
      @style.BoxStyle::default().with_width(@style.Dimension::px(w))
    })
    let text_trigger = @delta.atom(rt, 0)
    let text_comp = @delta.computed(rt, fn() {
      let v = text_trigger.get()
      let label = if v < 2 { "same" } else { "changed" }
      (label, @text.TextStyle::default())
    })

    assert_true(tree.bind_style(child, fn() { style_comp.get() }))
    assert_true(tree.bind_text(child, fn() { text_comp.get() }))

    // Simulate post-layout clean state
    clear_all_dirty_flags(tree)
    assert_false(tree.is_dirty(child))
    assert_false(tree.is_dirty(parent))

    // Equal style re-evaluation via inline reader must short-circuit
    trigger.set(1)
    assert_false(tree.slots[child.index()].style_dirty)
    assert_false(tree.slots[child.index()].self_dirty)
    assert_false(tree.slots[parent.index()].has_dirty_descendant)

    // Equal text re-evaluation must also short-circuit
    text_trigger.set(1)
    assert_false(tree.slots[child.index()].self_dirty)
    assert_false(tree.slots[parent.index()].has_dirty_descendant)

    // Genuine style change marks child style_dirty/self_dirty & parent has_dirty_descendant
    trigger.set(2)
    assert_true(tree.slots[child.index()].style_dirty)
    assert_true(tree.slots[child.index()].self_dirty)
    assert_true(tree.slots[parent.index()].has_dirty_descendant)

    clear_all_dirty_flags(tree)

    // Genuine text change marks child self_dirty (not style_dirty) & parent has_dirty_descendant
    text_trigger.set(2)
    assert_false(tree.slots[child.index()].style_dirty)
    assert_true(tree.slots[child.index()].self_dirty)
    assert_true(tree.slots[parent.index()].has_dirty_descendant)
  })
  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "wb: MeasureCache diagnostics and independent ShapedTextId retirement achieve triple-zero" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  rt.with_scope(scope, () => {
    let n1 = tree.create_text_node("Hello world")
    let cache = tree.shaped_texts.new_cache()
    let max_c = @style.AvailableSpace::max_content()
    let r1 = cache.measure(
      vm,
      "Hello world",
      @text.TextStyle::default(),
      max_c,
      max_c,
    )
    let r2 = cache.measure(
      vm,
      "Hello world",
      @text.TextStyle::default(),
      @style.AvailableSpace::definite(40.0),
      max_c,
    )
    cache.adopt(r1.shaped_text_id())
    tree.slots[n1.index()].measure_cache = Some(cache)

    let d1 = tree.diagnostics()
    assert_eq(d1.active_nodes, 1)
    assert_eq(d1.cached_measure_entries, 2)
    assert_eq(d1.active_shaped_texts, 2)
    assert_eq(vm.active_shaped_count(), 2)
    assert_false(d1.is_clean())

    // Equal set_text must short-circuit and preserve MeasureCache entries
    assert_true(tree.set_text(n1, "Hello world"))
    assert_eq(tree.diagnostics().cached_measure_entries, 2)
    assert_eq(cache.pending_retirement_count(), 0)

    // Changing text invalidates probe cache entries while keeping adopted handle alive
    assert_true(tree.set_text(n1, "Updated text"))
    assert_eq(tree.diagnostics().cached_measure_entries, 0)
    // r2 retired to pending, r1 still adopted -> total still 2 until drained
    assert_eq(tree.diagnostics().active_shaped_texts, 2)
    assert_eq(tree.release_retired_shaped_texts(vm), 1)
    assert_false(vm.is_active(r2.shaped_text_id()))
    assert_true(vm.is_active(r1.shaped_text_id()))
    assert_eq(tree.diagnostics().active_shaped_texts, 1)

    // clear_text must not prematurely release adopted r1
    assert_true(tree.clear_text(n1))
    assert_true(vm.is_active(r1.shaped_text_id()))
    assert_eq(tree.diagnostics().active_shaped_texts, 1)
  })
  // Disposing scope removes n1 -> clears MeasureCache and queues r1 into tree pending ledger
  scope.dispose()
  let d_before_release = tree.diagnostics()
  assert_eq(d_before_release.active_nodes, 0)
  assert_eq(d_before_release.cached_measure_entries, 0)
  assert_eq(d_before_release.active_shaped_texts, 1)
  assert_false(d_before_release.is_clean())

  // Independent release drains r1 and yields strict triple-zero cleanliness
  assert_eq(tree.release_retired_shaped_texts(vm), 1)
  assert_eq(tree.release_retired_shaped_texts(vm), 0)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "wb: cross-parent stealing via ListPatch, sibling replace_child, and set_children keep both parents' links consistent" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = LayoutTree::new(rt)
  rt.with_scope(scope, () => {
    let p1 = tree.create_node()
    let p2 = tree.create_node()
    let c0 = tree.create_node()
    let c1 = tree.create_node()
    let c2 = tree.create_node()
    let c3 = tree.create_node()
    assert_true(tree.set_children(p1, [c0, c1, c2]))
    assert_links_consistent(tree, p1, [c0, c1, c2])

    // replace_child with an existing sibling of p1
    assert_true(tree.replace_child(p1, c0, c2))
    assert_links_consistent(tree, p1, [c2, c1])
    assert_eq(tree.parent(c0), None)
    assert_true(tree.replace_child(p1, c2, c1))
    assert_links_consistent(tree, p1, [c1])
    assert_eq(tree.parent(c2), None)

    // Restore p1 = [c0, c1, c2], bind p2 to RxList and steal children via Splice & SetAt
    assert_true(tree.set_children(p1, [c0, c1, c2]))
    let list2 = @delta.rx_list(rt, [c3])
    assert_true(tree.bind_children(p2, list2))
    assert_links_consistent(tree, p1, [c0, c1, c2])
    assert_links_consistent(tree, p2, [c3])

    // Steal c1 via Splice
    list2.push(c1)
    assert_links_consistent(tree, p1, [c0, c2])
    assert_links_consistent(tree, p2, [c3, c1])

    // Steal c0 via SetAt
    list2.set(0, c0)
    assert_links_consistent(tree, p1, [c2])
    assert_links_consistent(tree, p2, [c0, c1])
    assert_eq(tree.parent(c3), None)

    // Steal child of a sibling via set_children: p1 -> [c2], c2 -> [c3], then set_children(p1, [c3, c2])
    assert_true(tree.append_child(c2, c3))
    assert_links_consistent(tree, c2, [c3])
    assert_true(tree.set_children(p1, [c3, c2]))
    assert_links_consistent(tree, p1, [c3, c2])
    assert_links_consistent(tree, c2, [])
  })
  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "wb: children_synced tracks all 4 desync sources, restores 1:1 fast path on clean recovery, and keeps links consistent" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = LayoutTree::new(rt)
  rt.with_scope(scope, () => {
    let p1 = tree.create_node()
    let p2 = tree.create_node()
    let a = tree.create_node()
    let b = tree.create_node()
    let c = tree.create_node()
    let d = tree.create_node()
    let e = tree.create_node()

    // 1. Clean 1:1 path keeps children_synced == true across all 5 ListPatch kinds
    let l1 = @delta.rx_list(rt, [a, b, c])
    assert_true(tree.bind_children(p1, l1))
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [a, b, c])

    l1.push(d)
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [a, b, c, d])

    l1.reposition(0, 2, limit=2)
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [c, d, a, b])

    l1.swap(0, 3, limit=1)
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [b, d, a, c])

    l1.set(1, e)
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [b, e, a, c])

    // 2. Desync Source 1 (filter) sets children_synced = false, clean removal restores true
    ignore(l1.splice(1, 0, inserted=[@geom.LayoutNodeId::invalid()]))
    assert_false(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [b, e, a, c])
    // Remove invalid at index 1 -> restores exact 1:1 sync!
    ignore(l1.splice(1, 1))
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [b, e, a, c])

    // 3. Desync Source 2 (remove_node) immediately flips children_synced = false
    assert_true(tree.remove_node(e))
    assert_false(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [b, a, c])
    l1.reposition(0, 2, limit=1)
    assert_false(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [a, b, c])
    // Replace dead handle -> restores exact 1:1 sync!
    l1.set(0, d)
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [d, a, b, c])

    // 4. Desync Source 3 (same-length external replace_child / set_children) flips children_synced = false
    let f = tree.create_node()
    assert_true(tree.replace_child(p1, a, f))
    assert_false(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [d, f, b, c])
    l1.swap(0, 1, limit=1)
    assert_true(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [a, d, b, c])

    // 5. Desync Source 4 (cross-parent steal) flips victim children_synced = false
    let l2 = @delta.rx_list(rt, [f])
    assert_true(tree.bind_children(p2, l2))
    assert_true(tree.slots[p2.index()].children_synced)
    l2.push(d)
    assert_true(tree.slots[p2.index()].children_synced)
    assert_false(tree.slots[p1.index()].children_synced)
    assert_links_consistent(tree, p1, [a, b, c])
    assert_links_consistent(tree, p2, [f, d])
    l1.reposition(1, 3, limit=1)
    assert_true(tree.slots[p1.index()].children_synced)
    assert_false(tree.slots[p2.index()].children_synced)
    assert_links_consistent(tree, p1, [a, b, c, d])
    assert_links_consistent(tree, p2, [f])
  })
  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
