///|
test "wb: LayoutCache 9-slot LRU eviction, final_entry sharing, and isolation between ComputeSize and PerformLayout" {
  let cache = LayoutCache::new()
  assert_true(cache.is_empty())

  // Store 10 distinct ComputeSize entries -> slot 0 (w=10) gets evicted, slots 1..9 remain
  for i = 0; i < 10; i = i + 1 {
    let w = (10 + i * 10).to_double()
    let inp = LayoutInput::new(
      run_mode=ComputeSize,
      available_width=@style.AvailableSpace::definite(w),
    )
    let out = LayoutOutput::from_size(@geom.Size::new(w, 20.0))
    cache.store(inp, out)
  }
  assert_eq(cache.measure_entries.length(), 9)

  // w=10 was evicted
  let probe_10 = LayoutInput::new(
    run_mode=ComputeSize,
    available_width=@style.AvailableSpace::definite(10.0),
  )
  assert_eq(cache.get(probe_10), None)

  // Access w=20 (oldest remaining) to promote it to MRU, then insert w=200 -> w=30 evicted, w=20 retained!
  let probe_20 = LayoutInput::new(
    run_mode=ComputeSize,
    available_width=@style.AvailableSpace::definite(20.0),
  )
  assert_eq(
    cache.get(probe_20),
    Some(LayoutOutput::from_size(@geom.Size::new(20.0, 20.0))),
  )
  cache.store(
    LayoutInput::new(
      run_mode=ComputeSize,
      available_width=@style.AvailableSpace::definite(200.0),
    ),
    LayoutOutput::from_size(@geom.Size::new(200.0, 20.0)),
  )
  assert_eq(
    cache.get(probe_20),
    Some(LayoutOutput::from_size(@geom.Size::new(20.0, 20.0))),
  )
  assert_eq(
    cache.get(
      LayoutInput::new(
        run_mode=ComputeSize,
        available_width=@style.AvailableSpace::definite(30.0),
      ),
    ),
    None,
  )

  // PerformLayout MUST NOT hit a ComputeSize slot
  let final_20 = probe_20.with_run_mode(PerformLayout)
  assert_eq(cache.get(final_20), None)

  // Storing PerformLayout populates final_entry; BOTH PerformLayout and ComputeSize hit it
  let final_out = LayoutOutput::from_size(@geom.Size::new(20.0, 44.0))
  cache.store(final_20, final_out)
  assert_eq(cache.get(final_20), Some(final_out))
  assert_eq(cache.get(probe_20), Some(final_out))

  cache.clear()
  assert_true(cache.is_empty())
  assert_eq(cache.get(final_20), None)
  assert_eq(cache.get(probe_20), None)
}

///|
priv struct WbSimpleSolver {
  mut calls : Int32
  skip_child_in_frame_1 : Bool
  mut frame : Int32
}

///|
impl ChildSolver for WbSimpleSolver with fn compute_container(
  self,
  ctx,
  node_id,
  input,
) {
  self.calls = self.calls + 1
  let mut y = 0.0
  let mut max_w = 0.0
  // Deliberately attempt set_child_position & set_node_edges even in ComputeSize
  // to verify N-01 guard protects committed state!
  if input.run_mode() == ComputeSize {
    ctx.set_node_edges(
      node_id,
      padding=@geom.Edges::uniform(999.0),
      border=@geom.Edges::uniform(999.0),
    )
  }
  ctx.for_each_child(node_id, fn(cid) {
    if self.skip_child_in_frame_1 && self.frame == 1 && ctx.child_count(cid) > 0 {
      return
    }
    let cs = ctx.style(cid).unwrap_or(@style.BoxStyle::default())
    if cs.display() == @style.Display::None {
      return
    }
    let child_in = LayoutInput::new(
      run_mode=input.run_mode(),
      sizing_mode=InherentSize,
      available_width=input.available_width(),
      available_height=input.available_height(),
    )
    let out = ctx.compute_child(cid, child_in)
    if input.run_mode() == PerformLayout {
      ctx.set_child_position(cid, @geom.Point::new(0.0, y))
    } else {
      ctx.set_child_position(cid, @geom.Point::new(777.0, 777.0))
    }
    if out.size().width() > max_w {
      max_w = out.size().width()
    }
    y = y + out.size().height()
  })
  let style = ctx.style(node_id).unwrap_or(@style.BoxStyle::default())
  let w = match style.width() {
    @style.Dimension::Px(px) => px
    _ => max_w
  }
  let h = match style.height() {
    @style.Dimension::Px(px) => px
    _ => y
  }
  LayoutOutput::from_size(@geom.Size::new(w, h))
}

///|
test "wb: N-01 ComputeSize non-pollution, N-03 detached_committed ABA safety, and N-04 boundary promotion cache clear" {
  let rt = @delta.Runtime::new()
  let tree = LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver : WbSimpleSolver = {
    calls: 0,
    skip_child_in_frame_1: false,
    frame: 1,
  }

  let root = tree.create_node(user_tag=1UL)
  let mid = tree.create_node(user_tag=2UL)
  let bound = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(120.0), @style.Dimension::px(40.0))
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden)),
    user_tag=3UL,
  )
  let leaf = tree.create_text_node("wb-leaf", user_tag=4UL)
  let victim = tree.create_text_node("victim", user_tag=5UL)
  assert_true(tree.append_child(root, mid))
  assert_true(tree.append_child(mid, bound))
  assert_true(tree.append_child(bound, leaf))
  assert_true(tree.append_child(root, victim))

  let aw = @style.AvailableSpace::definite(400.0)
  let ah = @style.AvailableSpace::max_content()
  ignore(tree.compute_incremental(root, aw, ah, solver, vm))

  // N-01: Invoke ComputeSize probe directly via LayoutContext on committed node;
  // verify raw_x/raw_y/raw_padding/raw_border/last_layout_input stay intact!
  let saved_input = tree.slots[bound.index()].last_layout_input
  let saved_pad = tree.slots[bound.index()].raw_padding
  let saved_x = tree.slots[leaf.index()].raw_x
  let probe_ctx = LayoutContext::new(tree, solver, vm)
  let probe_in = LayoutInput::new(
    run_mode=ComputeSize,
    available_width=@style.AvailableSpace::definite(200.0),
    available_height=ah,
  )
  ignore(probe_ctx.compute_child(bound, probe_in))
  assert_eq(tree.slots[bound.index()].last_layout_input, saved_input)
  assert_eq(tree.slots[bound.index()].raw_padding, saved_pad)
  assert_eq(tree.slots[leaf.index()].raw_x, saved_x)

  // N-04: Enqueue `bound` via leaf mutation, then simulate `bound` losing boundary
  // eligibility (without mutating `mid`'s style) -> compute_incremental MUST promote
  // upward to `root`, clearing `mid.layout_cache` along the promotion path!
  assert_true(tree.set_text(leaf, "wb-leaf-2"))
  assert_eq(tree.dirty_roots, [bound])
  // Mutate slot style directly (simulating eligibility loss after enqueue) while mid still has cached final_entry
  assert_false(tree.slots[mid.index()].layout_cache.is_empty())
  tree.slots[bound.index()].style = @style.BoxStyle::default()
  let r_prom = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_true(r_prom.stats.visited_nodes >= 3)
  assert_eq(tree.dirty_roots.length(), 0)
  assert_eq(tree.slots[bound.index()].in_dirty_roots, false)

  // N-03: Detach committed `victim` (gen=1), remove it, allocate `fresh` (same slot index, gen=2),
  // attach `fresh` under `root` -> compute_incremental MUST NOT falsely hide `fresh`!
  let victim_slot_idx = victim.index()
  assert_true(tree.remove_child(root, victim))
  assert_true(tree.detached_committed.contains(victim))
  assert_true(tree.remove_node(victim))
  let fresh = tree.create_text_node("fresh-gen2", user_tag=55UL)
  assert_eq(fresh.index(), victim_slot_idx)
  assert_not_eq(fresh.generation(), victim.generation())
  assert_true(tree.append_child(root, fresh))
  let r_aba = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_eq(r_aba.stats.emitted_removes, 1)
  assert_true(tree.committed_frame(fresh) is Some(_))
  assert_eq(tree.detached_committed.length(), 0)

  assert_true(tree.remove_node(root))
  ignore(tree.release_retired_shaped_texts(vm))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "wb: dirty_propagated_epoch re-propagates across frames even if a custom solver skipped a subtree" {
  let rt = @delta.Runtime::new()
  let tree = LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver : WbSimpleSolver = {
    calls: 0,
    skip_child_in_frame_1: true,
    frame: 1,
  }

  let root = tree.create_node()
  let skipped_mid = tree.create_node()
  let deep_leaf = tree.create_text_node("deep-1")
  assert_true(tree.append_child(root, skipped_mid))
  assert_true(tree.append_child(skipped_mid, deep_leaf))

  let aw = @style.AvailableSpace::definite(300.0)
  let ah = @style.AvailableSpace::max_content()
  // Frame 1: solver skips `skipped_mid`, leaving `skipped_mid.has_dirty_descendant == true`
  // while `root` becomes clean.
  ignore(tree.compute_incremental(root, aw, ah, solver, vm))
  assert_true(tree.slots[skipped_mid.index()].has_dirty_descendant)
  assert_false(tree.slots[root.index()].has_dirty_descendant)

  // Frame 2: solver stops skipping; mutate `deep_leaf`. Epoch check MUST re-propagate
  // through `skipped_mid` all the way to `root`!
  solver.frame = 2
  assert_true(tree.set_text(deep_leaf, "deep-2"))
  assert_true(tree.slots[root.index()].has_dirty_descendant)
  assert_true(tree.slots[root.index()].in_dirty_roots)

  let r2 = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_true(r2.stats.visited_nodes >= 3)
  assert_true(tree.committed_frame(deep_leaf) is Some(_))

  assert_true(tree.remove_node(root))
  ignore(tree.release_retired_shaped_texts(vm))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "wb: tag edits coalesce per generation and skip layout subtrees even on a container" {
  let rt = @delta.Runtime::new()
  let tree = LayoutTree::new(rt)
  let m = @text.VirtualTextMeasurer::new(strict_abort=true)
  let solver : WbSimpleSolver = {
    calls: 0,
    skip_child_in_frame_1: false,
    frame: 1,
  }
  let root = tree.create_node()
  let mid = tree.create_node()
  let leaf = tree.create_text_node("one")
  assert_true(tree.append_child(root, mid))
  assert_true(tree.append_child(mid, leaf))
  let space = @style.AvailableSpace::definite(300.0)
  let run = fn() { tree.compute_incremental(root, space, space, solver, m) }
  ignore(run())
  let previous = tree.frame_seq
  for i = 1; i <= 10000; i = i + 1 {
    assert_true(tree.set_user_tag(mid, i.to_uint64()))
  }
  assert_eq(tree.pending_tags.keys().to_array(), [mid])
  assert_true(tree.set_user_tag(mid, 0UL))
  assert_true(tree.pending_tags.is_empty())
  assert_true(tree.set_user_tag(mid, 100UL))
  assert_true(tree.set_user_tag(root, 101UL))
  let result = run()
  assert_eq(result.stats.emitted_upserts, 2)
  assert_eq(result.stats.visited_nodes, 0)
  assert_eq(result.stats.text_measure_calls, 0)
  assert_true(tree.pending_tags.is_empty())
  for id in [root, mid, leaf] {
    assert_eq(tree.slots[id.index()].last_committed_frame, previous)
  }
  assert_true(tree.set_user_tag(leaf, 102UL))
  assert_true(tree.remove_node(root))
  assert_true(tree.pending_tags.is_empty())
  ignore(run())
  m.assert_clean()
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}
