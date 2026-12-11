///|
test "ambient scope auto-cleanup, Computed style binding, early remove, and ShapedTextId retirement" {
  let rt = @delta.Runtime::new()
  let tree = @layout.new_tree(rt)
  let measurer = @layout.MonospaceTestMeasurer::new(
    glyph_width=8.0,
    line_height=20.0,
  )
  measurer.set_text_length(42, 10)
  let solver = @layout.UnifiedSolver::new()
  let scope = rt.create_scope()
  let mut ambient_node = @layout.LayoutNodeId::invalid()
  let mut early_removed_node = @layout.LayoutNodeId::invalid()
  let tag_64 = (7UL << 32) | 101UL
  scope.with_scope(() => {
    let active = @delta.atom(rt, false)
    let derived_style = @delta.computed(rt, () => {
      let base = @layout.BoxStyle::default()
      if active.get() {
        { ..base, width: Px(240.0), }
      } else {
        { ..base, width: Px(120.0), }
      }
    })
    // Omitting `scope~` must auto-attach to `rt.current_scope()`!
    ambient_node = tree.create_node(user_tag=tag_64, text_id=Some(42))
    assert_eq(tree.user_tag(ambient_node), Some(tag_64))
    let roundtrip = @layout.LayoutNodeId::from_u64(ambient_node.to_u64())
    assert_eq(roundtrip, ambient_node)

    // Bind a `@delta.Computed` getter (breaking the Atom-only wall) + re-bind idempotently
    tree.bind_style(ambient_node, () => derived_style.get())
    tree.bind_style(ambient_node, () => derived_style.get())
    assert_eq(tree.diagnostics().active_bindings, 1)
    active.set(true)
    assert_eq(tree.style(ambient_node).unwrap().width, Px(240.0))

    let solved = solver.solve_node(
      tree,
      ambient_node,
      @layout.LayoutInput::new(Definite(50.0), MaxContent),
      measurer,
    )
    assert_eq(solved.rect.width, 48.0)
    assert_eq(solved.rect.height, 40.0)
    assert_eq(solved.shaped_text.raw, 42)
    tree.commit_node_frame(ambient_node, solved)

    // Create and imperatively remove a second node BEFORE `scope.dispose()`
    early_removed_node = tree.create_node(user_tag=999UL)
    tree.bind_style(early_removed_node, () => derived_style.get())
    assert_eq(tree.diagnostics().active_bindings, 2)
    tree.remove_node(early_removed_node)
    assert_false(tree.is_alive(early_removed_node))
    assert_eq(tree.diagnostics().active_bindings, 1)
  })
  scope.dispose()

  // Dead scope allocation must safely reject without leaking
  let rejected = tree.create_node(scope~)
  assert_false(rejected.is_valid())

  let removes : Array[@layout.LayoutPatch] = []
  tree.drain_pending_removes(removes)
  assert_eq(removes.length(), 1)
  assert_eq(removes[0], Remove(node=ambient_node, user_tag=tag_64))

  let wire_hdr = @layout.WireFrameHeader::for_patches(removes)
  assert_eq(wire_hdr.byte_length % 8, 0)

  tree.flush_retired_texts(measurer)
  assert_eq(measurer.released_handles().length(), 1)
  assert_eq(measurer.released_handles()[0].raw, 42)
  assert_false(tree.is_alive(ambient_node))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "cumulative absolute-edge pixel snapping avoids adjacent 1px overflow" {
  let parent_unrounded = @layout.Point::new(0.0, 0.0)
  let parent_snapped = @layout.Point::new(0.0, 0.0)
  // Two 50.5px children inside a 101px container at 1.0x scale:
  // independent width rounding would yield 51 + 51 = 102px overflow;
  // cumulative edge snapping yields 51 + 50 = 101px exact fit!
  let left = @layout.snap_rect_edges(
    parent_unrounded,
    parent_snapped,
    @layout.Rect::new(0.0, 0.0, 50.5, 20.0),
    1.0,
  )
  let right = @layout.snap_rect_edges(
    parent_unrounded,
    parent_snapped,
    @layout.Rect::new(50.5, 0.0, 50.5, 20.0),
    1.0,
  )
  assert_eq(left.x, 0.0)
  assert_eq(left.width + right.width, 101.0)
  assert_eq(left.x + left.width, right.x)
}
