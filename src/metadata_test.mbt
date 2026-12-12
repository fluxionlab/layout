///|
test "tag-only wire commit reuses the aligned frame, coalesces writes and advances the removal tag" {
  let rt = @delta.Runtime::new()
  let e = @layout.LayoutEngine::new(rt)
  let m = @layout.VirtualTextMeasurer::new(strict_abort=true)
  let root = e.create_node(style=@layout.flex_column())
  let mid = e.create_node()
  let leaf = e.create_text_node("same", user_tag=11UL)
  assert_true(e.append_child(root, mid))
  assert_true(e.append_child(mid, leaf))
  let w = @layout.AvailableSpace::definite(320.0)
  let h = @layout.AvailableSpace::definite(500.0)
  let run = fn() { e.compute_wire(root, w, h, m, scale_factor=1.25) }
  let (first, _) = run()
  assert_true(first.patches.any(p => p.user_tag() == 11UL && p.is_upsert()))
  let frame = e.committed_frame(leaf).unwrap()
  let measured = m.measure_calls()
  for tag in [12UL, 22UL, 22UL] {
    assert_true(e.set_user_tag(leaf, tag))
  }
  assert_false(e.is_dirty(leaf))
  let (next, bytes) = run()
  assert_eq(next.patches, [
    @layout.LayoutPatch::Upsert(node_id=leaf, user_tag=22UL, frame~),
  ])
  assert_eq(@layout.decode_patches(bytes), next.patches)
  assert_eq(next.stats.visited_nodes, 0)
  assert_eq(next.stats.layout_cache_hits, 0)
  assert_eq(next.stats.text_measure_calls, 0)
  assert_eq(next.stats.emitted_upserts, 1)
  assert_eq(e.committed_frame(leaf), Some(frame))
  let (idle, _) = run()
  assert_eq(idle.stats, @layout.SolverStats::zero())
  for tag in [22UL, 33UL, 22UL] {
    assert_true(e.set_user_tag(leaf, tag))
  }
  let (restored, _) = run()
  assert_eq(restored.stats, @layout.SolverStats::zero())
  assert_eq(m.measure_calls(), measured)
  assert_true(e.remove_node(leaf))
  let (gone, removed_bytes) = run()
  assert_eq(gone.patches.filter(p => p.is_remove()), [
    @layout.LayoutPatch::Remove(node_id=leaf, user_tag=22UL),
  ])
  assert_eq(@layout.decode_patches(removed_bytes), gone.patches)
  assert_true(e.remove_node(root))
  m.assert_clean()
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "tag changes follow visibility, reparenting and generation through normal layout commits" {
  let rt = @delta.Runtime::new()
  let e = @layout.LayoutEngine::new(rt)
  let m = @layout.VirtualTextMeasurer::new(strict_abort=true)
  let root = e.create_node(style=@layout.flex_column())
  let a = e.create_node()
  let b = e.create_node()
  let leaf = e.create_text_node("a", user_tag=10UL)
  assert_true(e.set_children(root, [b, a]))
  assert_true(e.append_child(a, leaf))
  let run = fn() { e.compute(root, 320.0, 500.0, m) }
  let changes = fn() { run().patches.filter(p => p.node_id() == leaf) }
  let upsert = fn(tag) {
    @layout.LayoutPatch::Upsert(
      node_id=leaf,
      user_tag=tag,
      frame=e.committed_frame(leaf).unwrap(),
    )
  }
  ignore(run())
  assert_true(e.set_user_tag(leaf, 11UL))
  assert_true(
    e.set_style(a, @layout.flex_row().with_display(@layout.Display::None)),
  )
  assert_eq(changes(), [
    @layout.LayoutPatch::Remove(node_id=leaf, user_tag=10UL),
  ])
  assert_true(e.set_user_tag(leaf, 12UL))
  assert_eq(run().stats, @layout.SolverStats::zero())
  assert_true(e.set_style(a, @layout.flex_row()))
  assert_eq(changes(), [upsert(12UL)])

  assert_true(e.set_user_tag(leaf, 13UL))
  assert_true(e.remove_child(a, leaf))
  assert_eq(changes(), [
    @layout.LayoutPatch::Remove(node_id=leaf, user_tag=12UL),
  ])
  assert_true(e.set_user_tag(leaf, 14UL))
  assert_eq(changes(), [])
  assert_true(e.append_child(a, leaf))
  assert_eq(changes(), [upsert(14UL)])
  assert_true(e.set_user_tag(leaf, 15UL))
  assert_true(e.append_child(b, leaf))
  assert_eq(changes(), [upsert(15UL)])
  assert_true(e.set_user_tag(leaf, 16UL))
  assert_true(e.set_text(leaf, "new"))
  assert_eq(changes(), [upsert(16UL)])

  // A clean intermediate may prune the leaf during an unrelated layout update.
  assert_true(e.set_user_tag(leaf, 17UL))
  assert_true(
    e.set_style(a, @layout.block_style().with_height(@layout.px(8.0))),
  )
  assert_eq(changes(), [upsert(17UL)])
  assert_true(e.set_user_tag(leaf, 18UL))
  assert_true(e.remove_node(leaf))
  let replacement = e.create_text_node("new", user_tag=99UL)
  assert_eq(replacement.index(), leaf.index())
  assert_true(replacement != leaf)
  assert_false(e.set_user_tag(leaf, 19UL))
  assert_true(e.append_child(b, replacement))
  let mixed = run()
  assert_eq(
    mixed.patches[0],
    @layout.LayoutPatch::Remove(node_id=leaf, user_tag=17UL),
  )
  assert_eq(
    mixed.patches.filter(p => p.node_id().index() == leaf.index()).length(),
    2,
  )
  assert_true(
    mixed.patches.any(p => {
      p.node_id() == replacement && p.user_tag() == 99UL && p.is_upsert()
    }),
  )
  assert_eq(run().stats, @layout.SolverStats::zero())
  assert_true(e.remove_node(root))
  ignore(e.release_retired_shaped_texts(m))
  m.assert_clean()
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "a tagged descendant chosen as root survives its ancestor's same-frame detach" {
  let rt = @delta.Runtime::new()
  let e = @layout.LayoutEngine::new(rt)
  let m = @layout.VirtualTextMeasurer::new(strict_abort=true)
  let root = e.create_node()
  let mid = e.create_node()
  let leaf = e.create_text_node("x", user_tag=11UL)
  assert_true(e.append_child(root, mid))
  assert_true(e.append_child(mid, leaf))
  ignore(e.compute(root, 320.0, 500.0, m))
  assert_true(e.set_user_tag(leaf, 22UL))
  assert_true(e.remove_child(root, mid))
  let next = e.compute(leaf, 320.0, 500.0, m)
  assert_eq(next.patches.filter(p => p.node_id() == leaf), [
    @layout.LayoutPatch::Upsert(
      node_id=leaf,
      user_tag=22UL,
      frame=e.committed_frame(leaf).unwrap(),
    ),
  ])
  assert_eq(e.compute(leaf, 320.0, 500.0, m).stats, @layout.SolverStats::zero())
  assert_true(e.remove_node(mid))
  assert_true(e.remove_node(root))
  ignore(e.release_retired_shaped_texts(m))
  m.assert_clean()
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
}
