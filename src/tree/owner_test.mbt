///|
test "10k early removals leave an explicit or ambient long-lived owner empty before disposal" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let parent = rt.create_scope()
  let baseline = rt.diagnostics().active_scopes
  assert_true(rt.is_scope_empty(parent.id()))
  parent.with_scope(() => {
    for i = 0; i < 10000; i = i + 1 {
      let id = if i % 2 == 0 {
        tree.create_node(owner=parent)
      } else {
        tree.create_text_node("ambient")
      }
      assert_true(tree.remove_node(id))
    }
  })
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.is_scope_empty(parent.id()))
  assert_eq(rt.diagnostics().active_scopes, baseline)
  parent.dispose()
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "paused owners still clean nodes before parent callbacks, without_owner creates standalone nodes" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let parent = rt.create_scope()
  let (a, b, detached) = parent.with_scope(() => {
    rt.pause_collect_child()
    let a = tree.create_node()
    let b = tree.create_text_node("paused", owner=parent)
    let detached = rt.without_owner(() => tree.create_node())
    rt.resume_collect_child()
    (a, b, detached)
  })
  assert_eq(rt.diagnostics().active_scopes, 3)
  let saw_cleanup = Ref(false)
  parent.on_cleanup(() => {
    saw_cleanup.val = !tree.is_alive(a) && !tree.is_alive(b)
  })
  parent.dispose()
  assert_true(saw_cleanup.val)
  assert_true(tree.remove_node(detached))
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "subtree handles expire before effect cleanup can reenter and reuse a slot" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let old = rt.create_scope()
  let next = rt.create_scope()
  let root = tree.create_node(owner=old)
  let child = old.with_scope(() => tree.create_node())
  assert_true(tree.append_child(root, child))
  let replacement = Ref(@geom.LayoutNodeId::invalid())
  let all_dead = Ref(false)
  assert_true(
    tree.bind_style(root, () => {
      rt.on_cleanup(() => {
        all_dead.val = !tree.is_alive(root) &&
          !tree.is_alive(child) &&
          !tree.remove_node(root)
        replacement.val = tree.create_node(owner=next)
      })
      @style.BoxStyle::default()
    }),
  )
  assert_true(tree.remove_node(root))
  assert_true(all_dead.val)
  assert_true(rt.is_scope_empty(old.id()))
  assert_eq(replacement.val.index(), child.index())
  assert_true(replacement.val != child)
  old.dispose()
  assert_true(tree.is_alive(replacement.val))
  next.dispose()
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "disposing siblings reject explicit registration and absent ambient owners stay standalone" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let parent = rt.create_scope()
  let owner = parent.with_scope(() => rt.create_scope())
  let later = parent.with_scope(() => rt.create_scope())
  let rejected = Ref(false)
  let detached = Ref(@geom.LayoutNodeId::invalid())
  later.on_cleanup(() => {
    rejected.val = owner.is_alive() &&
      !tree.create_text_node("stale", owner~).is_valid()
    detached.val = owner.with_scope(() => tree.create_node())
  })
  parent.dispose()
  assert_true(rejected.val)
  assert_eq(tree.node_count(), 1)
  assert_true(tree.remove_node(detached.val))
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "foreign and recycled explicit owners never allocate or fall back to the ambient owner" {
  let rt = @delta.Runtime::new()
  let foreign_rt = @delta.Runtime::new()
  let foreign = foreign_rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let stale = rt.create_scope()
  stale.dispose()
  let current = rt.create_scope()
  let baseline = rt.diagnostics()
  assert_eq(stale.id().index(), current.id().index())
  assert_eq(foreign.id().index(), current.id().index())
  current.with_scope(() => {
    assert_false(tree.create_node(owner=stale).is_valid())
    assert_false(tree.create_text_node("foreign", owner=foreign).is_valid())
  })
  assert_eq(rt.diagnostics(), baseline)
  assert_true(
    rt.is_scope_empty(current.id()) && foreign_rt.is_scope_empty(foreign.id()),
  )
  current.dispose()
  foreign.dispose()
  assert_true(foreign_rt.diagnostics().is_clean())
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "nested style cleanup keeps its replacement binding and rejects the outer effect" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let owner = rt.create_scope()
  let id = tree.create_node(owner~)
  let width = owner.with_scope(() => @delta.atom(rt, 10.0))
  let accepted = tree.bind_style(id, () => {
    ignore(
      tree.bind_style(id, () => {
        rt.on_cleanup(() => {
          ignore(
            tree.bind_style(id, () => {
              @style.BoxStyle::default().with_width(
                @style.Dimension::px(width.get()),
              )
            }),
          )
        })
        @style.BoxStyle::default()
      }),
    )
    @style.BoxStyle::default()
  })
  let before = tree.diagnostics().active_style_bindings
  width.set(20.0)
  assert_eq(tree.style(id).unwrap().width(), @style.Dimension::px(20.0))
  owner.dispose()
  assert_eq(
    (
      before,
      tree.diagnostics().active_style_bindings,
      rt.diagnostics().active_effects,
    ),
    (1, 0, 0),
  )
  assert_false(accepted)
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "nested text cleanup keeps its replacement binding and rejects the outer effect" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let owner = rt.create_scope()
  let id = tree.create_text_node("x", owner~)
  let label = owner.with_scope(() => @delta.atom(rt, "replacement"))
  let style = @text.TextStyle::default()
  let accepted = tree.bind_text(id, () => {
    ignore(
      tree.bind_text(id, () => {
        rt.on_cleanup(() => {
          ignore(tree.bind_text(id, () => (label.get(), style)))
        })
        ("inner", style)
      }),
    )
    ("outer", style)
  })
  let before = tree.diagnostics().active_text_bindings
  label.set("latest")
  assert_eq(tree.text(id), Some("latest"))
  assert_true(tree.remove_node(id))
  assert_eq(
    (
      before,
      tree.diagnostics().active_text_bindings,
      rt.diagnostics().active_effects,
    ),
    (1, 0, 0),
  )
  assert_false(accepted)
  owner.dispose()
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}
