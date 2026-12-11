///|
test "REQ-01: Arena generational lifecycle, slot reuse, and stale-handle rejection" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  assert_true(tree.diagnostics().is_clean())

  let a = tree.create_node(user_tag=42UL)
  let b = tree.create_text_node("hello", user_tag=99UL)
  assert_true(a.is_valid())
  assert_true(b.is_valid())
  assert_true(tree.is_alive(a))
  assert_eq(tree.node_count(), 2)
  assert_eq(tree.user_tag(a), Some(42UL))
  assert_eq(tree.text(b), Some("hello"))
  assert_true(tree.is_text_node(b))
  assert_false(tree.is_text_node(a))

  assert_true(tree.set_user_tag(a, 100UL))
  assert_eq(tree.user_tag(a), Some(100UL))

  // Remove `a`, reuse its slot for `a2`, and verify stale `a` is safely rejected everywhere
  assert_true(tree.remove_node(a))
  assert_false(tree.is_alive(a))
  assert_false(tree.remove_node(a))

  let a2 = tree.create_node(user_tag=200UL)
  assert_eq(a2.index(), a.index())
  assert_not_eq(a2.generation(), a.generation())
  assert_true(tree.is_alive(a2))
  assert_false(tree.is_alive(a))

  // Exhaustive stale/invalid handle rejection checks
  let bad_handles = [a, @geom.LayoutNodeId::invalid()]
  for bad in bad_handles {
    assert_false(tree.is_alive(bad))
    assert_false(tree.remove_node(bad))
    assert_eq(tree.user_tag(bad), None)
    assert_false(tree.set_user_tag(bad, 1UL))
    assert_eq(tree.style(bad), None)
    assert_false(tree.set_style(bad, @style.BoxStyle::default()))
    assert_eq(tree.text(bad), None)
    assert_eq(tree.text_style(bad), None)
    assert_false(tree.is_text_node(bad))
    assert_false(tree.set_text(bad, "x"))
    assert_false(tree.clear_text(bad))
    assert_false(tree.is_dirty(bad))
    assert_eq(tree.parent(bad), None)
    assert_eq(tree.child_count(bad), 0)
    assert_eq(tree.first_child(bad), None)
    assert_eq(tree.last_child(bad), None)
    assert_eq(tree.prev_sibling(bad), None)
    assert_eq(tree.next_sibling(bad), None)
    assert_eq(tree.child_at(bad, 0), None)
    assert_eq(tree.children(bad), [])
    assert_false(tree.append_child(bad, a2))
    assert_false(tree.append_child(a2, bad))
    assert_false(tree.insert_child_at(bad, 0, a2))
    assert_false(tree.insert_child_at(a2, 0, bad))
    assert_false(tree.remove_child(bad, a2))
    assert_false(tree.remove_child(a2, bad))
    assert_false(tree.replace_child(bad, a2, b))
    assert_false(tree.replace_child(a2, bad, b))
    assert_false(tree.replace_child(a2, b, bad))
    assert_false(tree.set_children(bad, [a2]))
    assert_false(tree.set_children(a2, [bad]))
    assert_false(tree.bind_style(bad, fn() { @style.BoxStyle::default() }))
    assert_false(tree.unbind_style(bad))
    assert_false(tree.has_style_binding(bad))
    assert_false(
      tree.bind_text(bad, fn() { ("x", @text.TextStyle::default()) }),
    )
    assert_false(tree.unbind_text(bad))
    assert_false(tree.has_text_binding(bad))
    assert_false(tree.unbind_children(bad))
    assert_false(tree.has_children_binding(bad))
  }

  assert_true(tree.remove_node(a2))
  assert_true(tree.remove_node(b))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-01: topology mutations, reparenting, cycle rejection, and deep iterative remove" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let p1 = tree.create_node()
  let p2 = tree.create_node()
  let c0 = tree.create_node()
  let c1 = tree.create_node()
  let c2 = tree.create_node()
  let c3 = tree.create_node()

  assert_true(tree.append_child(p1, c0))
  assert_true(tree.append_child(p1, c2))
  assert_true(tree.insert_child_at(p1, 1, c1))
  assert_eq(tree.children(p1), [c0, c1, c2])
  assert_eq(tree.first_child(p1), Some(c0))
  assert_eq(tree.last_child(p1), Some(c2))
  assert_eq(tree.prev_sibling(c1), Some(c0))
  assert_eq(tree.next_sibling(c1), Some(c2))
  assert_eq(tree.child_at(p1, 0), Some(c0))
  assert_eq(tree.child_at(p1, 1), Some(c1))
  assert_eq(tree.child_at(p1, 2), Some(c2))
  assert_eq(tree.child_at(p1, 3), None)
  assert_eq(tree.child_at(p1, -1), None)

  // for_each_child matches children()
  let visited : Array[@geom.LayoutNodeId] = []
  tree.for_each_child(p1, fn(cid) { visited.push(cid) })
  assert_eq(visited, [c0, c1, c2])

  // Out-of-bounds insert rejected
  assert_false(tree.insert_child_at(p1, -1, c3))
  assert_false(tree.insert_child_at(p1, 4, c3))

  // Same-parent move via insert_child_at & append_child
  assert_true(tree.insert_child_at(p1, 0, c2))
  assert_eq(tree.children(p1), [c2, c0, c1])
  assert_true(tree.append_child(p1, c2))
  assert_eq(tree.children(p1), [c0, c1, c2])

  // replace_child (detaches old child without destroying it)
  assert_true(tree.replace_child(p1, c1, c3))
  assert_eq(tree.children(p1), [c0, c3, c2])
  assert_true(tree.is_alive(c1))
  assert_eq(tree.parent(c1), None)
  assert_false(tree.replace_child(p1, c1, c0))

  // remove_child (detaches without destroying)
  assert_true(tree.remove_child(p1, c3))
  assert_eq(tree.children(p1), [c0, c2])
  assert_true(tree.is_alive(c3))
  assert_eq(tree.parent(c3), None)
  assert_false(tree.remove_child(p1, c3))

  // Reparenting across parents
  assert_true(tree.append_child(p2, c0))
  assert_eq(tree.children(p1), [c2])
  assert_eq(tree.children(p2), [c0])
  assert_eq(tree.parent(c0), Some(p2))

  // Self-cycle and deep ancestor-cycle rejection across all attachment APIs
  assert_false(tree.append_child(p1, p1))
  assert_false(tree.insert_child_at(p1, 0, p1))
  assert_false(tree.replace_child(p1, c2, p1))
  assert_false(tree.set_children(p1, [p1]))

  // Build chain p1 -> c2 -> c1 -> c3 -> p2 -> c0
  assert_true(tree.append_child(c2, c1))
  assert_true(tree.append_child(c1, c3))
  assert_true(tree.append_child(c3, p2))
  assert_false(tree.append_child(c0, p1))
  assert_false(tree.append_child(c0, c2))
  assert_false(tree.insert_child_at(c0, 0, c1))
  assert_false(tree.replace_child(p2, c0, p1))
  assert_false(tree.set_children(c0, [c3]))
  // Atomic set_children rejection on duplicate leaves existing children intact
  assert_false(tree.set_children(p2, [c0, c0]))
  assert_eq(tree.children(p2), [c0])

  // Single remove_node(p1) iteratively removes the whole 6-node subtree
  assert_true(tree.remove_node(p1))
  assert_eq(tree.node_count(), 0)
  assert_true(tree.diagnostics().is_clean())

  // Deep 1,200-node linear chain iterative remove_node (zero stack overflow)
  let chain_root = tree.create_node()
  let mut cur = chain_root
  for _i = 0; _i < 1199; _i = _i + 1 {
    let next = tree.create_node()
    assert_true(tree.append_child(cur, next))
    cur = next
  }
  assert_eq(tree.node_count(), 1200)
  assert_true(tree.remove_node(chain_root))
  assert_eq(tree.node_count(), 0)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-02: OwnerScope auto-attachment, explicit owner, and disposed/disposing rejection" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)

  // 1. Auto-attachment to nested current_scope & standalone without_owner
  let outer = rt.create_scope()
  let outer_node = Ref(@geom.LayoutNodeId::invalid())
  let inner_node = Ref(@geom.LayoutNodeId::invalid())
  let standalone = Ref(@geom.LayoutNodeId::invalid())
  let explicit_owner_scope = rt.create_detached_scope()
  let explicit_node = Ref(@geom.LayoutNodeId::invalid())

  rt.with_scope(outer, () => {
    outer_node.val = tree.create_node()
    let inner = rt.create_scope()
    rt.with_scope(inner, () => {
      inner_node.val = tree.create_node()
      // Explicit owner overrides ambient current_scope
      explicit_node.val = tree.create_node(owner=explicit_owner_scope)
      standalone.val = rt.without_owner(fn() { tree.create_node() })
    })
    assert_eq(tree.node_count(), 4)
    inner.dispose()
    assert_false(tree.is_alive(inner_node.val))
    assert_true(tree.is_alive(outer_node.val))
    assert_true(tree.is_alive(explicit_node.val))
    assert_true(tree.is_alive(standalone.val))
  })

  // 2. Disposing-in-progress OwnerScope must reject create_node / create_text_node with zero allocation
  let disposing_probe = rt.create_detached_scope()
  let during_dispose_id = Ref(@geom.LayoutNodeId::invalid())
  let during_dispose_text_id = Ref(@geom.LayoutNodeId::invalid())
  let count_before_during = Ref(0)
  let count_after_during = Ref(0)
  disposing_probe.on_cleanup(fn() {
    count_before_during.val = tree.node_count()
    during_dispose_id.val = tree.create_node(owner=disposing_probe)
    during_dispose_text_id.val = tree.create_text_node(
      "nope",
      owner=disposing_probe,
    )
    count_after_during.val = tree.node_count()
  })
  disposing_probe.dispose()
  assert_false(during_dispose_id.val.is_valid())
  assert_false(during_dispose_text_id.val.is_valid())
  assert_eq(count_before_during.val, count_after_during.val)

  // 3. Already-disposed OwnerScope must also reject with zero allocation
  let count_before_disposed = tree.node_count()
  let rejected = tree.create_node(owner=disposing_probe)
  let rejected_text = tree.create_text_node("dead", owner=disposing_probe)
  assert_false(rejected.is_valid())
  assert_false(rejected_text.is_valid())
  assert_eq(tree.node_count(), count_before_disposed)

  // Cleanup remaining scopes and standalone node
  outer.dispose()
  assert_false(tree.is_alive(outer_node.val))
  assert_true(tree.is_alive(explicit_node.val))
  explicit_owner_scope.dispose()
  assert_false(tree.is_alive(explicit_node.val))
  assert_true(tree.is_alive(standalone.val))
  assert_true(tree.remove_node(standalone.val))

  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-03: bind_style and bind_text support Atom, Computed, inline closures, QueueScheduler, rebinding, and re-entrancy" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)

  rt.with_scope(scope, () => {
    let w_atom = @delta.atom(rt, 80.0)
    let h_atom = @delta.atom(rt, 40.0)
    let style_comp = @delta.computed(rt, fn() {
      @style.BoxStyle::default()
      .with_width(@style.Dimension::px(w_atom.get()))
      .with_height(@style.Dimension::px(h_atom.get()))
    })
    let text_atom = @delta.atom(rt, "Hello")
    let size_atom = @delta.atom(rt, 14.0)

    let n1 = tree.create_node()
    let n2 = tree.create_node()
    let q = @delta.QueueScheduler::new()

    // Computed + inline derived expression
    assert_true(tree.bind_style(n1, fn() { style_comp.get() }))
    assert_true(
      tree.bind_text(n1, fn() {
        (
          text_atom.get() + "!",
          @text.TextStyle::default().with_font_size(size_atom.get()),
        )
      }),
    )
    assert_eq(
      tree.style(n1),
      Some(
        @style.BoxStyle::default()
        .with_width(@style.Dimension::px(80.0))
        .with_height(@style.Dimension::px(40.0)),
      ),
    )
    assert_eq(tree.text(n1), Some("Hello!"))
    assert_eq(
      tree.text_style(n1),
      Some(@text.TextStyle::default().with_font_size(14.0)),
    )

    // QueueScheduler deferred updates
    assert_true(
      tree.bind_style(n2, scheduler=q, fn() {
        @style.BoxStyle::default().with_width(@style.Dimension::px(w_atom.get()))
      }),
    )
    assert_true(
      tree.bind_text(n2, scheduler=q, fn() {
        (text_atom.get(), @text.TextStyle::default())
      }),
    )
    w_atom.set(160.0)
    text_atom.set("World")
    // n1 updated immediately, n2 deferred until flush()
    assert_eq(
      tree.style(n1).unwrap().width(),
      @style.Dimension::px(160.0),
    )
    assert_eq(tree.text(n1), Some("World!"))
    assert_eq(tree.style(n2).unwrap().width(), @style.Dimension::px(80.0))
    assert_eq(tree.text(n2), Some("Hello"))
    q.flush()
    assert_eq(tree.style(n2).unwrap().width(), @style.Dimension::px(160.0))
    assert_eq(tree.text(n2), Some("World"))

    // Rebinding idempotently disposes previous handle (count stays 2 -> 2)
    let alt_w = @delta.atom(rt, 300.0)
    let alt_text = @delta.atom(rt, "Alt")
    assert_eq(tree.diagnostics().active_style_bindings, 2)
    assert_eq(tree.diagnostics().active_text_bindings, 2)
    assert_true(
      tree.bind_style(n1, fn() {
        @style.BoxStyle::default().with_width(@style.Dimension::px(alt_w.get()))
      }),
    )
    assert_true(
      tree.bind_text(n1, fn() { (alt_text.get(), @text.TextStyle::default()) }),
    )
    assert_eq(tree.diagnostics().active_style_bindings, 2)
    assert_eq(tree.diagnostics().active_text_bindings, 2)
    // Old atom changes no longer affect n1
    w_atom.set(999.0)
    assert_eq(tree.style(n1).unwrap().width(), @style.Dimension::px(300.0))

    // Explicit unbind + idempotent second unbind
    assert_true(tree.unbind_style(n1))
    assert_false(tree.unbind_style(n1))
    assert_true(tree.unbind_text(n1))
    assert_false(tree.unbind_text(n1))
    assert_eq(tree.diagnostics().active_style_bindings, 1)
    assert_eq(tree.diagnostics().active_text_bindings, 1)

    // Re-entrant self-removal during initial synchronous reader evaluation
    let doomed1 = tree.create_node()
    assert_false(
      tree.bind_style(doomed1, fn() {
        ignore(tree.remove_node(doomed1))
        @style.BoxStyle::default()
      }),
    )
    let doomed2 = tree.create_node()
    assert_false(
      tree.bind_text(doomed2, fn() {
        ignore(tree.remove_node(doomed2))
        ("gone", @text.TextStyle::default())
      }),
    )
    assert_eq(tree.diagnostics().active_style_bindings, 1)
    assert_eq(tree.diagnostics().active_text_bindings, 1)

    // Manual remove_node releases n2 bindings cleanly before scope dispose
    assert_true(tree.remove_node(n2))
    assert_eq(tree.diagnostics().active_style_bindings, 0)
    assert_eq(tree.diagnostics().active_text_bindings, 0)
  })
  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-04: bind_children preserves unaffected siblings, supports QueueScheduler, batch fallback, and adversarial inputs" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)

  // Reject disposed RxList with zero subscription
  let dead_list : @delta.RxList[@geom.LayoutNodeId] = @delta.rx_list_empty(rt)
  dead_list.dispose()

  rt.with_scope(scope, () => {
    let parent = tree.create_node()
    assert_false(tree.bind_children(parent, dead_list))
    assert_eq(tree.diagnostics().active_children_bindings, 0)

    let a = tree.create_node(user_tag=1UL)
    let b = tree.create_node(user_tag=2UL)
    let c = tree.create_node(user_tag=3UL)
    let d = tree.create_node(user_tag=4UL)
    let e = tree.create_node(user_tag=5UL)

    // Attach reactive style to sibling `b` to prove it is never destroyed/rebuilt during list patches
    let b_width = @delta.atom(rt, 50.0)
    assert_true(
      tree.bind_style(b, fn() {
        @style.BoxStyle::default().with_width(@style.Dimension::px(b_width.get()))
      }),
    )

    let list1 = @delta.rx_list(rt, [a, b, c])
    assert_true(tree.bind_children(parent, list1))
    assert_eq(tree.children(parent), [a, b, c])

    // Splice & Reorder & ReplaceAll must keep `b` alive with active style binding
    list1.push(d)
    list1.reposition(0, 3, limit=1)
    list1.swap(0, 2, limit=1)
    assert_eq(tree.children(parent), [d, c, b, a])
    assert_true(tree.is_alive(b))
    assert_true(tree.has_style_binding(b))
    b_width.set(75.0)
    assert_eq(tree.style(b).unwrap().width(), @style.Dimension::px(75.0))

    // Rebinding to a second RxList with QueueScheduler disposes old subscription
    let q = @delta.QueueScheduler::new()
    let list2 = @delta.rx_list(rt, [c, b])
    assert_true(tree.bind_children(parent, list2, scheduler=q))
    assert_eq(tree.diagnostics().active_children_bindings, 1)
    assert_eq(tree.children(parent), [c, b])
    // Old list1 mutations no longer affect parent
    list1.clear()
    assert_eq(tree.children(parent), [c, b])
    // New list2 mutations defer until q.flush()
    list2.push(e)
    assert_eq(tree.children(parent), [c, b])
    q.flush()
    assert_eq(tree.children(parent), [c, b, e])

    // Adversarial multi-patch batch: patch 1 injects invalid + cyclic + duplicate handles,
    // patch 2 appends valid `d` -> fallback must sync sanitized final state and break (N-02)
    let list3 = @delta.rx_list(rt, [a, b])
    assert_true(tree.bind_children(parent, list3))
    @delta.batch(rt, fn() {
      ignore(
        list3.splice(1, 0, inserted=[
          @geom.LayoutNodeId::invalid(),
          parent,
          a,
          c,
        ]),
      )
      list3.push(d)
    })
    // list3 raw = [a, invalid, parent(cycle), a(dup), c, b, d] -> sanitized = [a, c, b, d]
    assert_eq(tree.children(parent), [a, c, b, d])

    // External manual desync followed by RxList mutation recovers safely
    assert_true(tree.remove_child(parent, c))
    assert_eq(tree.children(parent), [a, b, d])
    list3.replace_data([d, e, b])
    assert_eq(tree.children(parent), [d, e, b])

    // Delete+reinsert same node in a single Splice
    ignore(list3.splice(1, 1, inserted=[e, a]))
    assert_eq(tree.children(parent), [d, e, a, b])
  })

  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "R-03 & REQ-08: high-density nested OwnerScope, early manual remove, rebinding, and 5-patch interleaved stress achieves dual-zero" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let root_scope = rt.create_scope()

  let panel_scopes : Array[@delta.OwnerScope] = []
  let all_lists : Array[@delta.RxList[@geom.LayoutNodeId]] = []
  let style_atoms : Array[@delta.Atom[Double]] = []
  let text_atoms : Array[@delta.Atom[String]] = []
  let manual_remove_targets : Array[@geom.LayoutNodeId] = []

  rt.with_scope(root_scope, () => {
    let root = tree.create_node(user_tag=9999UL)
    let root_list : @delta.RxList[@geom.LayoutNodeId] = @delta.rx_list_empty(rt)
    assert_true(tree.bind_children(root, root_list))

    for p = 0; p < 4; p = p + 1 {
      let p_scope = rt.create_scope()
      panel_scopes.push(p_scope)
      rt.with_scope(p_scope, () => {
        let panel = tree.create_node(user_tag=(100 + p).to_uint64())
        let pw = @delta.atom(rt, (100 + p * 10).to_double())
        style_atoms.push(pw)
        assert_true(
          tree.bind_style(panel, fn() {
            @style.BoxStyle::default().with_width(@style.Dimension::px(pw.get()))
          }),
        )
        let child_list : @delta.RxList[@geom.LayoutNodeId] = @delta.rx_list_empty(
          rt,
        )
        all_lists.push(child_list)
        assert_true(tree.bind_children(panel, child_list))

        for k = 0; k < 20; k = k + 1 {
          let leaf_scope = rt.create_scope()
          rt.with_scope(leaf_scope, () => {
            let leaf = tree.create_node(
              user_tag=(1000 + p * 100 + k).to_uint64(),
            )
            let t_atom = @delta.atom(rt, "p\{p}-k\{k}")
            text_atoms.push(t_atom)
            let comp_style = @delta.computed(rt, fn() {
              @style.BoxStyle::default().with_height(
                @style.Dimension::px(pw.get() + k.to_double()),
              )
            })
            assert_true(tree.bind_style(leaf, fn() { comp_style.get() }))
            assert_true(
              tree.bind_text(leaf, fn() {
                (t_atom.get(), @text.TextStyle::default())
              }),
            )
            child_list.push(leaf)
            if k % 3 == 0 {
              manual_remove_targets.push(leaf)
            }
          })
        }

        // Exercise all 5 ListPatch kinds on each panel's RxList
        child_list.reposition(2, 10, limit=3)
        child_list.swap(0, 15, limit=2)
        child_list.sort_self(fn(x, y) {
          let tx = tree.user_tag(x).unwrap_or(0UL)
          let ty = tree.user_tag(y).unwrap_or(0UL)
          if tx < ty {
            -1
          } else if tx > ty {
            1
          } else {
            0
          }
        })
        let first = child_list.peek_at(0).unwrap()
        let last = child_list.peek_at(19).unwrap()
        child_list.set(0, first)
        ignore(child_list.splice(18, 1, inserted=[last]))
        root_list.push(panel)
      })
    }

    // Rebind styles & update atoms across panels
    for i = 0; i < style_atoms.length(); i = i + 1 {
      style_atoms[i].set(250.0 + i.to_double())
    }
    for i = 0; i < text_atoms.length(); i = i + 5 {
      text_atoms[i].set("mutated-\{i}")
    }

    // Early manual removal of ~1/3 of leaves while scopes & RxLists are still live
    for target in manual_remove_targets {
      assert_true(tree.remove_node(target))
    }

    // Mutate RxLists even after some contained handles have been manually removed
    all_lists[0].reposition(0, 5, limit=2)
    all_lists[1].replace_data(all_lists[1].peek_array())
    all_lists[2].clear()
    // Dispose two panel scopes out-of-order before root_scope
    panel_scopes[1].dispose()
    panel_scopes[3].dispose()

    // Mutate remaining panels after sibling scopes disposed
    style_atoms[0].set(400.0)
    assert_true(tree.diagnostics().active_nodes > 0)
  })

  // Dispose root_scope -> every remaining node, binding, atom, computed, RxList, and scope must vanish
  root_scope.dispose()
  let d = tree.diagnostics()
  assert_eq(d.active_nodes, 0)
  assert_eq(d.active_style_bindings, 0)
  assert_eq(d.active_text_bindings, 0)
  assert_eq(d.active_children_bindings, 0)
  assert_eq(d.cached_measure_entries, 0)
  assert_eq(d.active_shaped_texts, 0)
  assert_true(d.is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-03 & REQ-04: disposed bindings stop executing, derived RxList works, and remove_node cleanup re-entrancy is safe" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)

  let style_runs = Ref(0)
  let text_runs = Ref(0)
  let reentrant_runs = Ref(0)

  rt.with_scope(scope, () => {
    let w = @delta.atom(rt, 10.0)
    let label = @delta.atom(rt, "init")
    let parent = tree.create_node()
    let child = tree.create_node()
    assert_true(tree.append_child(parent, child))

    assert_true(
      tree.bind_style(child, fn() {
        style_runs.val = style_runs.val + 1
        // Register an effect cleanup that re-entrantly tries to remove parent & unbind child
        rt.on_cleanup(fn() {
          reentrant_runs.val = reentrant_runs.val + 1
          ignore(tree.remove_node(parent))
          ignore(tree.unbind_style(child))
        })
        @style.BoxStyle::default().with_width(@style.Dimension::px(w.get()))
      }),
    )
    assert_true(
      tree.bind_text(child, fn() {
        text_runs.val = text_runs.val + 1
        (label.get(), @text.TextStyle::default())
      }),
    )
    assert_eq(style_runs.val, 1)
    assert_eq(text_runs.val, 1)

    // Remove subtree -> triggers re-entrant cleanup safely without double-decrement
    assert_true(tree.remove_node(parent))
    assert_eq(reentrant_runs.val, 1)
    assert_eq(tree.diagnostics().active_nodes, 0)
    assert_eq(tree.diagnostics().active_style_bindings, 0)
    assert_eq(tree.diagnostics().active_text_bindings, 0)

    // Subsequent atom updates must NOT invoke disposed reader closures
    w.set(20.0)
    label.set("after-remove")
    assert_eq(style_runs.val, 1)
    assert_eq(text_runs.val, 1)

    // bind_children with derived @delta.filter RxList
    let container = tree.create_node()
    let items : Array[@geom.LayoutNodeId] = []
    for i = 0; i < 6; i = i + 1 {
      items.push(tree.create_node(user_tag=i.to_uint64()))
    }
    let src = @delta.rx_list(rt, items)
    let even_only = @delta.filter(src, fn(id) {
      tree.user_tag(id).unwrap_or(1UL) % 2UL == 0UL
    })
    assert_true(tree.bind_children(container, even_only))
    assert_eq(tree.children(container), [items[0], items[2], items[4]])
    let n6 = tree.create_node(user_tag=6UL)
    let n7 = tree.create_node(user_tag=7UL)
    src.push(n6)
    src.push(n7)
    assert_eq(tree.children(container), [items[0], items[2], items[4], n6])
    ignore(src.shift())
    assert_eq(tree.children(container), [items[2], items[4], n6])
  })

  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
