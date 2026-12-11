///|
/// Lightweight stack container solver (`Row` / `Column`) used exclusively in
/// `src/tree` tests to exercise `ChildSolver` open dispatch, two-pass
/// `ComputeSize`/`PerformLayout` `LayoutCache`, `Display::None` skipping,
/// `RelayoutBoundary`, and high-DPI pixel alignment without depending on
/// `src/flex` or `src/grid`.
priv struct MockStackSolver {
  two_pass : Bool
  container_calls : Ref[Int32]
  per_node_calls : Map[@geom.LayoutNodeId, Int32]
}

///|
fn MockStackSolver::new(two_pass~ : Bool = false) -> MockStackSolver {
  { two_pass, container_calls: Ref(0), per_node_calls: Map([]), }
}

///|
fn MockStackSolver::reset_counts(self : MockStackSolver) -> Unit {
  self.container_calls.val = 0
  self.per_node_calls.clear()
}

///|
fn MockStackSolver::node_calls(
  self : MockStackSolver,
  id : @geom.LayoutNodeId,
) -> Int32 {
  self.per_node_calls.get(id).unwrap_or(0)
}

///|
fn resolve_mock_dim(dim : @style.Dimension, parent_dim : Double?) -> Double? {
  match parent_dim {
    Some(p) => dim.resolve(p)
    None =>
      match dim {
        @style.Dimension::Px(v) => Some(if v < 0.0 { 0.0 } else { v })
        @style.Dimension::Auto | @style.Dimension::Percent(_) => None
      }
  }
}

///|
fn resolve_mock_edges(
  edges : @style.LengthPercentageEdges,
  pct_base : Double,
) -> @geom.Edges {
  @geom.Edges::non_negative(
    edges.top.resolve(pct_base),
    edges.right.resolve(pct_base),
    edges.bottom.resolve(pct_base),
    edges.left.resolve(pct_base),
  )
}

///|
impl @tree.ChildSolver for MockStackSolver with fn compute_container(
  self,
  ctx,
  node_id,
  input,
) {
  self.container_calls.val = self.container_calls.val + 1
  let prev_n = self.per_node_calls.get(node_id).unwrap_or(0)
  self.per_node_calls.set(node_id, prev_n + 1)

  let style = ctx.style(node_id).unwrap_or(@style.BoxStyle::default())
  let pct_w = input.parent_width().unwrap_or(0.0)
  let pad = resolve_mock_edges(style.padding(), pct_w)
  let brd = resolve_mock_edges(style.border(), pct_w)
  if input.run_mode() == @tree.RunMode::PerformLayout {
    ctx.set_node_edges(node_id, padding=pad, border=brd)
  }
  let h_inset = pad.horizontal_sum() + brd.horizontal_sum()
  let v_inset = pad.vertical_sum() + brd.vertical_sum()

  let known_w : Double? = match input.known_width() {
    Some(w) => Some(w)
    None =>
      if input.sizing_mode() == @tree.SizingMode::InherentSize {
        resolve_mock_dim(style.width(), input.parent_width())
      } else {
        None
      }
  }
  let known_h : Double? = match input.known_height() {
    Some(h) => Some(h)
    None =>
      if input.sizing_mode() == @tree.SizingMode::InherentSize {
        resolve_mock_dim(style.height(), input.parent_height())
      } else {
        None
      }
  }

  let inner_w : Double? = match known_w {
    Some(w) => Some(if w > h_inset { w - h_inset } else { 0.0 })
    None =>
      match input.available_width().into_option() {
        Some(aw) => Some(if aw > h_inset { aw - h_inset } else { 0.0 })
        None => None
      }
  }
  let inner_h : Double? = match known_h {
    Some(h) => Some(if h > v_inset { h - v_inset } else { 0.0 })
    None =>
      match input.available_height().into_option() {
        Some(ah) => Some(if ah > v_inset { ah - v_inset } else { 0.0 })
        None => None
      }
  }
  let child_avail_w = match inner_w {
    Some(w) => @style.AvailableSpace::definite(w)
    None => input.available_width()
  }
  let child_avail_h = match inner_h {
    Some(h) => @style.AvailableSpace::definite(h)
    None => input.available_height()
  }

  let is_row = style.flex_direction().is_row()
  let gap = if is_row {
    style.column_gap().resolve(inner_w.unwrap_or(0.0))
  } else {
    style.row_gap().resolve(inner_h.unwrap_or(0.0))
  }

  // Collect visible direct children (intentionally skipping Display::None to
  // verify centralized post-scan cleanup in `src/tree`).
  let visible : Array[@geom.LayoutNodeId] = []
  ctx.for_each_child(node_id, fn(cid) {
    let cs = ctx.style(cid).unwrap_or(@style.BoxStyle::default())
    if cs.display() != @style.Display::None {
      visible.push(cid)
    }
  })

  // Optional probe pass (ComputeSize) when `two_pass` is enabled
  if self.two_pass && input.run_mode() == @tree.RunMode::PerformLayout {
    for cid in visible {
      let probe_in = @tree.LayoutInput::new(
        run_mode=@tree.RunMode::ComputeSize,
        sizing_mode=@tree.SizingMode::InherentSize,
        parent_width=inner_w,
        parent_height=inner_h,
        available_width=child_avail_w,
        available_height=child_avail_h,
      )
      ignore(ctx.compute_child(cid, probe_in))
    }
  }

  let start_x = brd.left() + pad.left()
  let start_y = brd.top() + pad.top()
  let mut cursor_x = start_x
  let mut cursor_y = start_y
  let mut content_w = 0.0
  let mut content_h = 0.0
  let mut first_baseline : Double? = None

  for i = 0; i < visible.length(); i = i + 1 {
    let cid = visible[i]
    if i > 0 {
      if is_row {
        cursor_x = cursor_x + gap
      } else {
        cursor_y = cursor_y + gap
      }
    }
    let child_in = @tree.LayoutInput::new(
      run_mode=input.run_mode(),
      sizing_mode=@tree.SizingMode::InherentSize,
      parent_width=inner_w,
      parent_height=inner_h,
      available_width=child_avail_w,
      available_height=child_avail_h,
    )
    let child_out = ctx.compute_child(cid, child_in)
    if input.run_mode() == @tree.RunMode::PerformLayout {
      ctx.set_child_position(cid, @geom.Point::new(cursor_x, cursor_y))
    }
    if first_baseline is None {
      if child_out.first_baseline() is Some(cb) {
        first_baseline = Some(cursor_y + cb)
      }
    }
    let cw = child_out.size().width()
    let ch = child_out.size().height()
    if is_row {
      let right_extent = cursor_x - start_x + cw
      if right_extent > content_w {
        content_w = right_extent
      }
      if ch > content_h {
        content_h = ch
      }
      cursor_x = cursor_x + cw
    } else {
      let bottom_extent = cursor_y - start_y + ch
      if bottom_extent > content_h {
        content_h = bottom_extent
      }
      if cw > content_w {
        content_w = cw
      }
      cursor_y = cursor_y + ch
    }
  }

  let outer_w = match known_w {
    Some(w) => w
    None => content_w + h_inset
  }
  let outer_h = match known_h {
    Some(h) => h
    None => content_h + v_inset
  }
  @tree.LayoutOutput::new(
    size=@geom.Size::new(outer_w, outer_h),
    content_size=@geom.Size::new(content_w, content_h),
    first_baseline~,
  )
}

///|
fn assert_remove_before_upsert(
  patches : Array[@geom.LayoutPatch],
) -> Unit raise {
  let mut seen_upsert = false
  for p in patches {
    if p.is_upsert() {
      seen_upsert = true
    } else {
      assert_false(seen_upsert)
    }
  }
}

///|
fn boundary_style(w : Double, h : Double) -> @style.BoxStyle {
  @style.BoxStyle::default()
  .with_width(@style.Dimension::px(w))
  .with_height(@style.Dimension::px(h))
  .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden))
}

///|
test "REQ-05: 1,100+ node tree RelayoutBoundary single Atom edit (< 20 visited) and static rerun (0)" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut root = @geom.LayoutNodeId::invalid()
  let text_atoms : Array[@delta.Atom[String]] = []
  let style_atoms : Array[@delta.Atom[@style.BoxStyle]] = []
  let cards : Array[@geom.LayoutNodeId] = []
  let text_leaves : Array[@geom.LayoutNodeId] = []
  let styled_leaves : Array[@geom.LayoutNodeId] = []

  rt.with_scope(scope, () => {
    root = tree.create_node(
      style=@style.BoxStyle::default()
        .with_flex_direction(@style.FlexDirection::Column)
        .with_width(@style.Dimension::px(800.0)),
      user_tag=1UL,
    )
    // 100 RelayoutBoundary cards x 11 nodes each (card + 10 children) + root = 1,101 nodes
    for c = 0; c < 100; c = c + 1 {
      let card = tree.create_node(
        style=boundary_style(200.0, 80.0).with_flex_direction(
          @style.FlexDirection::Column,
        ),
        user_tag=(1000 + c).to_uint64(),
      )
      assert_true(tree.append_child(root, card))
      cards.push(card)

      let t_atom = @delta.atom(rt, "Card \{c} label")
      text_atoms.push(t_atom)
      let t_leaf = tree.create_node(user_tag=(2000 + c).to_uint64())
      assert_true(
        tree.bind_text(t_leaf, fn() {
          (t_atom.get(), @text.TextStyle::default())
        }),
      )
      assert_true(tree.append_child(card, t_leaf))
      text_leaves.push(t_leaf)

      let s_atom = @delta.atom(
        rt,
        @style.BoxStyle::default().with_size(
          @style.Dimension::px(40.0),
          @style.Dimension::px(12.0),
        ),
      )
      style_atoms.push(s_atom)
      let s_leaf = tree.create_node(user_tag=(3000 + c).to_uint64())
      assert_true(tree.bind_style(s_leaf, fn() { s_atom.get() }))
      assert_true(tree.append_child(card, s_leaf))
      styled_leaves.push(s_leaf)

      for k = 0; k < 8; k = k + 1 {
        let filler = tree.create_node(
          style=@style.BoxStyle::default().with_size(
            @style.Dimension::px(20.0),
            @style.Dimension::px(5.0),
          ),
          user_tag=(10000 + c * 10 + k).to_uint64(),
        )
        assert_true(tree.append_child(card, filler))
      }
    }
  })

  assert_eq(tree.node_count(), 1101)
  let aw = @style.AvailableSpace::definite(800.0)
  let ah = @style.AvailableSpace::max_content()

  // Initial cold layout
  let r0 = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r0.patches)
  assert_eq(r0.stats.visited_nodes, 1101)
  assert_eq(r0.stats.emitted_removes, 0)
  assert_eq(r0.stats.emitted_upserts, 1101)
  assert_eq(r0.stats.text_measure_calls, 100)
  assert_eq(vm.active_shaped_count(), 100)
  assert_true(tree.is_relayout_boundary(cards[57]))

  // Static no-change rerun -> strictly 0 visited, 0 patches, 0 measures
  solver.reset_counts()
  let r_static = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_eq(r_static.stats.visited_nodes, 0)
  assert_eq(r_static.stats.text_measure_calls, 0)
  assert_eq(r_static.patches.length(), 0)
  assert_eq(solver.container_calls.val, 0)

  // Single text Atom edit inside RelayoutBoundary card #57 -> visited_nodes < 20
  solver.reset_counts()
  let old_shaped_57 = tree
    .committed_frame(text_leaves[57])
    .unwrap()
    .shaped_text_id()
  text_atoms[57].set("Card 57 updated text content")
  let r_text = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r_text.patches)
  assert_true(r_text.stats.visited_nodes > 0)
  assert_true(r_text.stats.visited_nodes < 20)
  assert_eq(r_text.stats.text_measure_calls, 1)
  assert_eq(solver.container_calls.val, 1)
  assert_eq(solver.node_calls(cards[57]), 1)
  assert_eq(solver.node_calls(root), 0)
  let new_shaped_57 = tree
    .committed_frame(text_leaves[57])
    .unwrap()
    .shaped_text_id()
  assert_not_eq(new_shaped_57, old_shaped_57)
  assert_false(vm.is_active(old_shaped_57))
  assert_true(vm.is_active(new_shaped_57))
  assert_eq(vm.active_shaped_count(), 100)

  // Single style Atom edit inside RelayoutBoundary card #83 -> visited_nodes < 20
  solver.reset_counts()
  style_atoms[83].set(
    @style.BoxStyle::default().with_size(
      @style.Dimension::px(120.0),
      @style.Dimension::px(24.0),
    ),
  )
  let r_style = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r_style.patches)
  assert_true(r_style.stats.visited_nodes > 0)
  assert_true(r_style.stats.visited_nodes < 20)
  assert_eq(r_style.stats.text_measure_calls, 0)
  assert_eq(solver.node_calls(cards[83]), 1)
  assert_eq(solver.node_calls(root), 0)
  assert_eq(
    tree.committed_frame(styled_leaves[83]).unwrap().rect().width(),
    120.0,
  )

  // Another static rerun -> 0 visited, 0 patches
  let r_static2 = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_eq(r_static2.stats.visited_nodes, 0)
  assert_eq(r_static2.patches.length(), 0)

  // Dispose scope + drain retirements -> strict triple-zero
  scope.dispose()
  assert_eq(tree.release_retired_shaped_texts(vm), 100)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "REQ-05: nested RelayoutBoundary ancestor domination, own-style non-truncation, and AlignItems::Baseline exclusion" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut root = @geom.LayoutNodeId::invalid()
  let mut outer_b = @geom.LayoutNodeId::invalid()
  let mut inner_b = @geom.LayoutNodeId::invalid()
  let mut inner_leaf = @geom.LayoutNodeId::invalid()
  let mut outer_sib = @geom.LayoutNodeId::invalid()
  let mut baseline_parent = @geom.LayoutNodeId::invalid()
  let mut baseline_auto_child = @geom.LayoutNodeId::invalid()
  let mut baseline_auto_leaf = @geom.LayoutNodeId::invalid()
  let mut baseline_optout_child = @geom.LayoutNodeId::invalid()
  let mut baseline_optout_leaf = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    root = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Column,
      ),
    )
    outer_b = tree.create_node(
      style=boundary_style(300.0, 200.0).with_flex_direction(
        @style.FlexDirection::Column,
      ),
    )
    inner_b = tree.create_node(
      style=boundary_style(150.0, 60.0).with_flex_direction(
        @style.FlexDirection::Column,
      ),
    )
    inner_leaf = tree.create_text_node("inner")
    outer_sib = tree.create_text_node("outer-sib")
    assert_true(tree.append_child(root, outer_b))
    assert_true(tree.append_child(outer_b, inner_b))
    assert_true(tree.append_child(inner_b, inner_leaf))
    assert_true(tree.append_child(outer_b, outer_sib))

    // Parent with AlignItems::Baseline
    baseline_parent = tree.create_node(
      style=@style.BoxStyle::default()
        .with_align_items(@style.AlignItems::Baseline)
        .with_flex_direction(@style.FlexDirection::Row),
    )
    baseline_auto_child = tree.create_node(style=boundary_style(100.0, 40.0))
    baseline_auto_leaf = tree.create_text_node("auto-bl")
    baseline_optout_child = tree.create_node(
      style=boundary_style(100.0, 40.0).with_align_self(
        @style.AlignSelf::FlexStart,
      ),
    )
    baseline_optout_leaf = tree.create_text_node("optout-bl")
    assert_true(tree.append_child(root, baseline_parent))
    assert_true(tree.append_child(baseline_parent, baseline_auto_child))
    assert_true(tree.append_child(baseline_auto_child, baseline_auto_leaf))
    assert_true(tree.append_child(baseline_parent, baseline_optout_child))
    assert_true(tree.append_child(baseline_optout_child, baseline_optout_leaf))
  })

  let aw = @style.AvailableSpace::definite(600.0)
  let ah = @style.AvailableSpace::max_content()
  ignore(tree.compute_incremental(root, aw, ah, solver, vm))

  // Check boundary predicates
  assert_true(tree.is_relayout_boundary(outer_b))
  assert_true(tree.is_relayout_boundary(inner_b))
  assert_false(tree.is_relayout_boundary(baseline_auto_child))
  assert_true(tree.is_relayout_boundary(baseline_optout_child))

  // 1. Nested boundary domination: dirty BOTH inner_leaf and outer_sib in same frame
  solver.reset_counts()
  assert_true(tree.set_text(inner_leaf, "inner-2"))
  assert_true(tree.set_text(outer_sib, "outer-sib-2"))
  let r_dom = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r_dom.patches)
  assert_eq(solver.node_calls(root), 0)
  assert_eq(solver.node_calls(outer_b), 1)
  // inner_b MUST be solved exactly once (dominated by outer_b, never solved twice!)
  assert_eq(solver.node_calls(inner_b), 1)

  // 2. Boundary's OWN style mutation MUST NOT truncate at inner_b; must propagate to outer_b
  solver.reset_counts()
  assert_true(
    tree.set_style(
      inner_b,
      boundary_style(180.0, 70.0).with_flex_direction(
        @style.FlexDirection::Column,
      ),
    ),
  )
  let r_own = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r_own.patches)
  assert_eq(solver.node_calls(root), 0)
  assert_eq(solver.node_calls(outer_b), 1)
  assert_eq(solver.node_calls(inner_b), 1)
  assert_eq(tree.committed_frame(inner_b).unwrap().rect().width(), 180.0)

  // 3. AlignItems::Baseline child with align_self=Auto propagates to baseline_parent & root
  solver.reset_counts()
  assert_true(tree.set_text(baseline_auto_leaf, "auto-bl-updated"))
  let _ = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_eq(solver.node_calls(baseline_parent), 1)
  assert_eq(solver.node_calls(root), 1)

  // 4. AlignItems::Baseline child with align_self=FlexStart truncates locally!
  solver.reset_counts()
  assert_true(tree.set_text(baseline_optout_leaf, "optout-bl-updated"))
  let _ = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_eq(solver.node_calls(baseline_optout_child), 1)
  assert_eq(solver.node_calls(baseline_parent), 0)
  assert_eq(solver.node_calls(root), 0)

  scope.dispose()
  ignore(tree.release_retired_shaped_texts(vm))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "REQ-06: two-pass LayoutCache hits, ComputeSize non-pollution, MeasureCache reuse, and NaN-free LayoutInput/Output" {
  // Verify NaN sanitization on LayoutInput & LayoutOutput
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0
  let in1 = @tree.LayoutInput::new(
    known_width=Some(nan),
    known_height=Some(-5.0),
    parent_width=Some(inf),
    parent_height=Some(-0.0),
  )
  let in2 = @tree.LayoutInput::new(
    known_width=None,
    known_height=Some(0.0),
    parent_width=None,
    parent_height=Some(0.0),
  )
  assert_eq(in1, in2)
  let out1 = @tree.LayoutOutput::new(
    size=@geom.Size::new(10.0, 20.0),
    first_baseline=Some(nan),
  )
  let out2 = @tree.LayoutOutput::new(
    size=@geom.Size::new(10.0, 20.0),
    content_size=@geom.Size::new(10.0, 20.0),
    first_baseline=None,
  )
  assert_eq(out1, out2)

  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new(two_pass=true)

  let mut root = @geom.LayoutNodeId::invalid()
  let mut clean_box = @geom.LayoutNodeId::invalid()
  let mut clean_text = @geom.LayoutNodeId::invalid()
  let mut dirty_text = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    root = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Column,
      ),
    )
    clean_box = tree.create_node(
      style=@style.BoxStyle::default()
        .with_padding(
          @style.LengthPercentageEdges::uniform(
            @style.LengthPercentage::px(4.0),
          ),
        )
        .with_border(
          @style.LengthPercentageEdges::uniform(
            @style.LengthPercentage::px(1.0),
          ),
        ),
    )
    clean_text = tree.create_text_node("Unchanged text")
    dirty_text = tree.create_text_node("Mutable text")
    assert_true(tree.append_child(root, clean_box))
    assert_true(tree.append_child(clean_box, clean_text))
    assert_true(tree.append_child(root, dirty_text))
  })

  let aw = @style.AvailableSpace::definite(300.0)
  let ah = @style.AvailableSpace::max_content()
  let r1 = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r1.patches)
  // Two-pass probes text leaves in ComputeSize and then hits MeasureCache in PerformLayout!
  assert_eq(r1.stats.text_measure_calls, 2)
  assert_eq(vm.active_shaped_count(), 2)
  assert_eq(
    tree.committed_frame(clean_box).unwrap().padding(),
    @geom.Edges::uniform(4.0),
  )
  assert_eq(
    tree.committed_frame(clean_box).unwrap().border(),
    @geom.Edges::uniform(1.0),
  )

  // Mutate only dirty_text -> root re-runs, probes clean_box (hits final_entry!)
  // and PerformLayout on clean_box (hits final_entry!) -> zero solver/measurer calls for clean_box!
  solver.reset_counts()
  assert_true(tree.set_text(dirty_text, "Mutable text v2"))
  let r2 = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r2.patches)
  assert_eq(solver.node_calls(clean_box), 0)
  assert_true(r2.stats.layout_cache_hits >= 2)
  assert_eq(r2.stats.text_measure_calls, 1)
  assert_eq(vm.active_shaped_count(), 2)

  scope.dispose()
  ignore(tree.release_retired_shaped_texts(vm))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "REQ-06/REQ-07 (B-02): Display::None hide & recovery, reparent into hidden container, root switch (disjoint & zoom-in)" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut root_a = @geom.LayoutNodeId::invalid()
  let mut box_a = @geom.LayoutNodeId::invalid()
  let mut leaf_a = @geom.LayoutNodeId::invalid()
  let mut hidden_box = @geom.LayoutNodeId::invalid()
  let mut vis_leaf = @geom.LayoutNodeId::invalid()
  let mut root_b = @geom.LayoutNodeId::invalid()
  let mut child_b = @geom.LayoutNodeId::invalid()
  let mut leaf_b = @geom.LayoutNodeId::invalid()
  let mut sib_b = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    root_a = tree.create_node(user_tag=1UL)
    box_a = tree.create_node(user_tag=2UL)
    leaf_a = tree.create_text_node("hello-a", user_tag=3UL)
    hidden_box = tree.create_node(
      style=@style.BoxStyle::default().with_display(@style.Display::None),
      user_tag=4UL,
    )
    vis_leaf = tree.create_text_node("visible-leaf", user_tag=5UL)
    assert_true(tree.append_child(root_a, box_a))
    assert_true(tree.append_child(box_a, leaf_a))
    assert_true(tree.append_child(root_a, hidden_box))
    assert_true(tree.append_child(root_a, vis_leaf))

    root_b = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Column,
      ),
      user_tag=10UL,
    )
    child_b = tree.create_node(user_tag=11UL)
    leaf_b = tree.create_text_node("leaf-b", user_tag=12UL)
    sib_b = tree.create_text_node("sib-b", user_tag=13UL)
    assert_true(tree.append_child(root_b, sib_b))
    assert_true(tree.append_child(root_b, child_b))
    assert_true(tree.append_child(child_b, leaf_b))
  })

  let aw = @style.AvailableSpace::definite(400.0)
  let ah = @style.AvailableSpace::max_content()

  // Initial commit of root_a: hidden_box is Display::None so never committed
  let r1 = tree.compute_incremental(root_a, aw, ah, solver, vm)
  assert_remove_before_upsert(r1.patches)
  assert_eq(tree.committed_frame(hidden_box), None)
  assert_true(tree.committed_frame(box_a) is Some(_))
  assert_true(tree.committed_frame(leaf_a) is Some(_))
  assert_true(tree.committed_frame(vis_leaf) is Some(_))
  let sid_a1 = tree.committed_frame(leaf_a).unwrap().shaped_text_id()
  assert_eq(vm.active_shaped_count(), 2)

  // B-02(1): Hide box_a -> emits Remove for box_a & leaf_a, releases sid_a1, clears LayoutCache
  assert_true(
    tree.set_style(
      box_a,
      @style.BoxStyle::default().with_display(@style.Display::None),
    ),
  )
  let r_hide = tree.compute_incremental(root_a, aw, ah, solver, vm)
  assert_remove_before_upsert(r_hide.patches)
  assert_eq(r_hide.stats.emitted_removes, 2)
  assert_eq(tree.committed_frame(box_a), None)
  assert_eq(tree.committed_frame(leaf_a), None)
  assert_false(vm.is_active(sid_a1))
  assert_eq(vm.active_shaped_count(), 1)

  // Restore box_a to Display::Flex -> MUST re-solve leaf_a, re-measure new ShapedTextId, emit Upsert
  assert_true(
    tree.set_style(
      box_a,
      @style.BoxStyle::default().with_display(@style.Display::Flex),
    ),
  )
  let r_show = tree.compute_incremental(root_a, aw, ah, solver, vm)
  assert_remove_before_upsert(r_show.patches)
  assert_true(tree.committed_frame(box_a) is Some(_))
  assert_true(tree.committed_frame(leaf_a) is Some(_))
  let sid_a2 = tree.committed_frame(leaf_a).unwrap().shaped_text_id()
  assert_not_eq(sid_a2, sid_a1)
  assert_true(vm.is_active(sid_a2))
  assert_eq(vm.active_shaped_count(), 2)

  // B-02(2): Reparent committed visible vis_leaf into already-Display::None hidden_box
  let sid_vis = tree.committed_frame(vis_leaf).unwrap().shaped_text_id()
  assert_true(tree.append_child(hidden_box, vis_leaf))
  let r_reparent_hidden = tree.compute_incremental(root_a, aw, ah, solver, vm)
  assert_remove_before_upsert(r_reparent_hidden.patches)
  assert_eq(r_reparent_hidden.stats.emitted_removes, 1)
  assert_eq(r_reparent_hidden.patches[0].node_id(), vis_leaf)
  assert_eq(tree.committed_frame(vis_leaf), None)
  assert_false(vm.is_active(sid_vis))
  assert_eq(vm.active_shaped_count(), 1)

  // B-02(3): Switch root from root_a to disjoint root_b -> hides root_a, box_a, leaf_a
  let r_switch = tree.compute_incremental(root_b, aw, ah, solver, vm)
  assert_remove_before_upsert(r_switch.patches)
  assert_eq(r_switch.stats.emitted_removes, 3)
  assert_eq(r_switch.stats.emitted_upserts, 4)
  assert_eq(tree.committed_frame(root_a), None)
  assert_eq(tree.committed_frame(leaf_a), None)
  assert_false(vm.is_active(sid_a2))
  assert_eq(vm.active_shaped_count(), 2)

  // N-06: Zoom-in root switch from root_b to descendant child_b -> removes root_b & sib_b,
  // does NOT redundantly Remove child_b or leaf_b!
  let r_zoom = tree.compute_incremental(child_b, aw, ah, solver, vm)
  assert_remove_before_upsert(r_zoom.patches)
  assert_eq(r_zoom.stats.emitted_removes, 2)
  for p in r_zoom.patches {
    if p.is_remove() {
      assert_not_eq(p.node_id(), child_b)
      assert_not_eq(p.node_id(), leaf_b)
    }
  }
  assert_eq(tree.committed_frame(root_b), None)
  assert_eq(tree.committed_frame(sib_b), None)
  assert_true(tree.committed_frame(child_b) is Some(_))
  assert_eq(
    tree.committed_frame(child_b).unwrap().rect().origin(),
    @geom.Point::zero(),
  )
  assert_eq(vm.active_shaped_count(), 1)

  // Display::None on active root itself hides everything cleanly
  assert_true(
    tree.set_style(
      child_b,
      @style.BoxStyle::default().with_display(@style.Display::None),
    ),
  )
  let r_none_root = tree.compute_incremental(child_b, aw, ah, solver, vm)
  assert_eq(r_none_root.stats.emitted_removes, 2)
  assert_eq(r_none_root.stats.emitted_upserts, 0)
  assert_eq(vm.active_shaped_count(), 0)

  scope.dispose()
  ignore(tree.release_retired_shaped_texts(vm))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "REQ-07: transient add+remove cancellation, same-frame delete+slot-reuse ABA Remove-before-Upsert, and RxList detach cleanup" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut root = @geom.LayoutNodeId::invalid()
  let mut n1 = @geom.LayoutNodeId::invalid()
  let mut n2 = @geom.LayoutNodeId::invalid()
  let mut list_box = @geom.LayoutNodeId::invalid()
  let mut item_a = @geom.LayoutNodeId::invalid()
  let mut item_b = @geom.LayoutNodeId::invalid()
  let mut rx_opt : @delta.RxList[@geom.LayoutNodeId]? = None

  rt.with_scope(scope, () => {
    root = tree.create_node(user_tag=1UL)
    n1 = tree.create_text_node("n1", user_tag=101UL)
    n2 = tree.create_text_node("n2", user_tag=102UL)
    list_box = tree.create_node(user_tag=200UL)
    item_a = tree.create_text_node("item-a", user_tag=201UL)
    item_b = tree.create_text_node("item-b", user_tag=202UL)
    assert_true(tree.append_child(root, n1))
    assert_true(tree.append_child(root, n2))
    assert_true(tree.append_child(root, list_box))
    let rx = @delta.rx_list(rt, [item_a, item_b])
    rx_opt = Some(rx)
    assert_true(tree.bind_children(list_box, rx))
  })
  let rx = rx_opt.unwrap()

  let aw = @style.AvailableSpace::definite(500.0)
  let ah = @style.AvailableSpace::max_content()
  let r0 = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r0.patches)
  assert_eq(vm.active_shaped_count(), 4)

  // 1. Same-frame transient add + remove cancels to ZERO patches
  let transient = tree.create_text_node("ephemeral", user_tag=999UL)
  assert_true(tree.append_child(root, transient))
  assert_true(tree.remove_node(transient))
  let r_cancel = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_eq(r_cancel.stats.emitted_removes, 0)
  for p in r_cancel.patches {
    assert_not_eq(p.node_id(), transient)
  }

  // 2. Same-frame remove committed n1 (gen=1) -> allocate n1_reused (same slot index, gen=2)
  //    + mutate n2 -> ALL Remove MUST precede ALL Upsert!
  let old_slot_index = n1.index()
  assert_true(tree.remove_node(n1))
  let n1_reused = tree.create_text_node("n1-new-gen", user_tag=555UL)
  assert_eq(n1_reused.index(), old_slot_index)
  assert_not_eq(n1_reused.generation(), n1.generation())
  assert_true(tree.append_child(root, n1_reused))
  assert_true(tree.set_text(n2, "n2-changed"))

  let r_aba = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r_aba.patches)
  assert_eq(r_aba.stats.emitted_removes, 1)
  assert_true(r_aba.stats.emitted_upserts >= 2)
  assert_eq(
    r_aba.patches[0],
    @geom.LayoutPatch::Remove(node_id=n1, user_tag=101UL),
  )
  let mut found_reused_upsert = false
  for p in r_aba.patches {
    if p.is_upsert() && p.node_id() == n1_reused {
      assert_eq(p.user_tag(), 555UL)
      found_reused_upsert = true
    }
  }
  assert_true(found_reused_upsert)
  assert_eq(vm.active_shaped_count(), 4)

  // 3. RxList Clear detaches committed items without destroying them -> next frame emits Remove & releases ShapedTextId
  rx.clear()
  assert_true(tree.is_alive(item_a))
  assert_true(tree.is_alive(item_b))
  let r_clear = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r_clear.patches)
  assert_eq(r_clear.stats.emitted_removes, 2)
  assert_eq(tree.committed_frame(item_a), None)
  assert_eq(tree.committed_frame(item_b), None)
  assert_eq(vm.active_shaped_count(), 2)

  // Re-attaching item_a via RxList re-commits and re-measures cleanly
  rx.push(item_a)
  let r_readd = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r_readd.patches)
  assert_true(tree.committed_frame(item_a) is Some(_))
  assert_eq(vm.active_shaped_count(), 3)

  assert_true(tree.remove_node(n1_reused))
  scope.dispose()
  ignore(tree.release_retired_shaped_texts(vm))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "REQ-07 (B-01/N-06): high-DPI scale_factor gapless alignment, clean-tree switching (1.0 -> 1.5 -> None -> NaN -> 1.25), and translated clean-child realignment matching cold layout" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let third = 100.0 / 3.0
  let mut root = @geom.LayoutNodeId::invalid()
  let mut leading = @geom.LayoutNodeId::invalid()
  let mut row = @geom.LayoutNodeId::invalid()
  let mut s0 = @geom.LayoutNodeId::invalid()
  let mut s1 = @geom.LayoutNodeId::invalid()
  let mut s2 = @geom.LayoutNodeId::invalid()
  let mut nested_leaf = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    root = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Row,
      ),
      user_tag=1UL,
    )
    leading = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(10.0),
        @style.Dimension::px(20.0),
      ),
      user_tag=2UL,
    )
    row = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Row,
      ),
      user_tag=3UL,
    )
    s0 = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(third),
        @style.Dimension::px(10.333333333333334),
      ),
      user_tag=4UL,
    )
    s1 = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(third),
        @style.Dimension::px(10.333333333333334),
      ),
      user_tag=5UL,
    )
    s2 = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(third),
        @style.Dimension::px(10.333333333333334),
      ),
      user_tag=6UL,
    )
    nested_leaf = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(12.333333333333334),
        @style.Dimension::px(5.333333333333333),
      ),
      user_tag=7UL,
    )
    assert_true(tree.append_child(root, leading))
    assert_true(tree.append_child(root, row))
    assert_true(tree.append_child(row, s0))
    assert_true(tree.append_child(row, s1))
    assert_true(tree.append_child(row, s2))
    assert_true(tree.append_child(s1, nested_leaf))
  })

  let aw = @style.AvailableSpace::definite(500.0)
  let ah = @style.AvailableSpace::max_content()

  // Initial commit at 1.0x
  let r1 = tree.compute_incremental(root, aw, ah, solver, vm, scale_factor=1.0)
  assert_remove_before_upsert(r1.patches)
  let f_s0_1x = tree.committed_frame(s0).unwrap()

  // Switch 1.0 -> 1.5 on CLEAN cached tree: ZERO solver visits, ZERO measurer calls, yet frames realign gaplessly!
  solver.reset_counts()
  let r_15 = tree.compute_incremental(
    root,
    aw,
    ah,
    solver,
    vm,
    scale_factor=1.5,
  )
  assert_eq(r_15.stats.visited_nodes, 0)
  assert_eq(solver.container_calls.val, 0)
  assert_true(r_15.stats.emitted_upserts > 0)
  let f_s0_15 = tree.committed_frame(s0).unwrap().rect()
  let f_s1_15 = tree.committed_frame(s1).unwrap().rect()
  let f_s2_15 = tree.committed_frame(s2).unwrap().rect()
  assert_not_eq(f_s0_15, f_s0_1x.rect())
  assert_eq(f_s0_15.right(), f_s1_15.x())
  assert_eq(f_s1_15.right(), f_s2_15.x())

  // Switch 1.5 -> 1.25 and 1.25 -> 2.0: verify gapless edges at both scales with zero solver visits
  for sf in [1.25, 2.0] {
    solver.reset_counts()
    let r_sf = tree.compute_incremental(
      root,
      aw,
      ah,
      solver,
      vm,
      scale_factor=sf,
    )
    assert_eq(r_sf.stats.visited_nodes, 0)
    assert_eq(solver.container_calls.val, 0)
    let r0 = tree.committed_frame(s0).unwrap().rect()
    let r1_rect = tree.committed_frame(s1).unwrap().rect()
    let r2 = tree.committed_frame(s2).unwrap().rect()
    assert_eq(r0.right(), r1_rect.x())
    assert_eq(r1_rect.right(), r2.x())
  }

  // Switch 2.0 -> None: restores exact unrounded coordinates with zero solver visits
  solver.reset_counts()
  let r_none = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_eq(r_none.stats.visited_nodes, 0)
  assert_eq(solver.container_calls.val, 0)
  assert_eq(tree.committed_frame(s0).unwrap().rect().width(), third)
  assert_eq(
    tree.committed_frame(nested_leaf).unwrap().rect().width(),
    12.333333333333334,
  )

  // Switch None -> NaN / -1.0 / 0.0 (all normalize to None) -> ZERO patches!
  let nan = 0.0 / 0.0
  for invalid_sf in [nan, -1.0, 0.0, 1.0 / 0.0] {
    let r_inv = tree.compute_incremental(
      root,
      aw,
      ah,
      solver,
      vm,
      scale_factor=invalid_sf,
    )
    assert_eq(r_inv.stats.visited_nodes, 0)
    assert_eq(r_inv.patches.length(), 0)
  }

  // Switch None -> 1.5, then translate clean cached `row` by changing `leading` width by +0.3333333333px!
  // `row`, `s0`, `s1`, `s2`, `nested_leaf` MUST hit LayoutCache (0 solver calls) AND match fresh cold layout bit-for-bit!
  ignore(tree.compute_incremental(root, aw, ah, solver, vm, scale_factor=1.5))
  solver.reset_counts()
  assert_true(
    tree.set_style(
      leading,
      @style.BoxStyle::default().with_size(
        @style.Dimension::px(10.333333333333334),
        @style.Dimension::px(20.0),
      ),
    ),
  )
  let r_shift = tree.compute_incremental(
    root,
    aw,
    ah,
    solver,
    vm,
    scale_factor=1.5,
  )
  assert_remove_before_upsert(r_shift.patches)
  assert_eq(solver.node_calls(row), 0)
  assert_eq(solver.node_calls(s0), 0)
  assert_eq(solver.node_calls(s1), 0)
  assert_eq(solver.node_calls(s2), 0)
  assert_eq(solver.node_calls(nested_leaf), 0)
  assert_eq(r_shift.stats.layout_cache_hits, 1)

  // Build identical cold tree at 1.5x and assert bit-identical LayoutFrames for every node!
  let cold_rt = @delta.Runtime::new()
  let cold_tree = @tree.LayoutTree::new(cold_rt)
  let cold_root = cold_tree.create_node(
    style=@style.BoxStyle::default().with_flex_direction(
      @style.FlexDirection::Row,
    ),
    user_tag=1UL,
  )
  let cold_leading = cold_tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(10.333333333333334),
      @style.Dimension::px(20.0),
    ),
    user_tag=2UL,
  )
  let cold_row = cold_tree.create_node(
    style=@style.BoxStyle::default().with_flex_direction(
      @style.FlexDirection::Row,
    ),
    user_tag=3UL,
  )
  let cold_s0 = cold_tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(third),
      @style.Dimension::px(10.333333333333334),
    ),
    user_tag=4UL,
  )
  let cold_s1 = cold_tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(third),
      @style.Dimension::px(10.333333333333334),
    ),
    user_tag=5UL,
  )
  let cold_s2 = cold_tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(third),
      @style.Dimension::px(10.333333333333334),
    ),
    user_tag=6UL,
  )
  let cold_leaf = cold_tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(12.333333333333334),
      @style.Dimension::px(5.333333333333333),
    ),
    user_tag=7UL,
  )
  assert_true(cold_tree.append_child(cold_root, cold_leading))
  assert_true(cold_tree.append_child(cold_root, cold_row))
  assert_true(cold_tree.append_child(cold_row, cold_s0))
  assert_true(cold_tree.append_child(cold_row, cold_s1))
  assert_true(cold_tree.append_child(cold_row, cold_s2))
  assert_true(cold_tree.append_child(cold_s1, cold_leaf))
  ignore(
    cold_tree.compute_incremental(
      cold_root,
      aw,
      ah,
      MockStackSolver::new(),
      vm,
      scale_factor=1.5,
    ),
  )

  assert_eq(tree.committed_frame(root), cold_tree.committed_frame(cold_root))
  assert_eq(
    tree.committed_frame(leading),
    cold_tree.committed_frame(cold_leading),
  )
  assert_eq(tree.committed_frame(row), cold_tree.committed_frame(cold_row))
  assert_eq(tree.committed_frame(s0), cold_tree.committed_frame(cold_s0))
  assert_eq(tree.committed_frame(s1), cold_tree.committed_frame(cold_s1))
  assert_eq(tree.committed_frame(s2), cold_tree.committed_frame(cold_s2))
  assert_eq(
    tree.committed_frame(nested_leaf),
    cold_tree.committed_frame(cold_leaf),
  )

  assert_true(cold_tree.remove_node(cold_root))
  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(cold_tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_true(cold_rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
/// Custom `TextMeasurer` that returns deterministic reused `ShapedTextId` per
/// `(text, width)` key (simulating a host interning shaper) to verify B-03(1):
/// probe eviction from `MeasureCache` followed by same-frame `PerformLayout`
/// re-adoption MUST NOT early-release the adopted `ShapedTextId`.
priv struct ReusingProbeMeasurer {
  active : Map[@geom.ShapedTextId, Unit]
  released : Array[@geom.ShapedTextId]
  mut invalid_releases : Int32
  mut next_id : UInt64
  key_to_id : Map[Double, @geom.ShapedTextId]
}

///|
fn ReusingProbeMeasurer::new() -> ReusingProbeMeasurer {
  {
    active: Map([]),
    released: [],
    invalid_releases: 0,
    next_id: 1UL,
    key_to_id: Map([]),
  }
}

///|
impl @text.TextMeasurer for ReusingProbeMeasurer with fn measure(
  self,
  _text,
  _style,
  avail_w,
  _avail_h,
) {
  let w = avail_w.into_option().unwrap_or(500.0)
  let id = match self.key_to_id.get(w) {
    Some(existing) => existing
    None => {
      let fresh = @geom.ShapedTextId::from_u64(self.next_id)
      self.next_id = self.next_id + 1UL
      self.key_to_id.set(w, fresh)
      fresh
    }
  }
  self.active.set(id, ())
  @text.TextMeasureResult::new(
    size=@geom.Size::new(w, 16.0),
    first_baseline=12.0,
    last_baseline=12.0,
    line_count=1,
    shaped_text_id=id,
  )
}

///|
impl @text.TextMeasurer for ReusingProbeMeasurer with fn release(self, id) {
  if id.is_none() || !self.active.contains(id) {
    self.invalid_releases = self.invalid_releases + 1
  } else {
    self.active.remove(id)
    self.released.push(id)
  }
}

///|
/// Solver that probes its first child at 10 distinct definite widths (evicting
/// probe #1 from the 8-slot `MeasureCache`) before running `PerformLayout` at
/// probe #1's width.
priv struct EvictingProbeSolver {}

///|
impl @tree.ChildSolver for EvictingProbeSolver with fn compute_container(
  _self,
  ctx,
  node_id,
  input,
) {
  if ctx.first_child(node_id) is Some(child) {
    // 10 distinct definite widths > 8 MeasureCache definite slots -> evicts width 100.0 (S1)
    for i = 0; i < 10; i = i + 1 {
      let w = 100.0 + i.to_double() * 10.0
      let probe_in = @tree.LayoutInput::new(
        run_mode=@tree.RunMode::ComputeSize,
        sizing_mode=@tree.SizingMode::InherentSize,
        available_width=@style.AvailableSpace::definite(w),
        available_height=input.available_height(),
      )
      ignore(ctx.compute_child(child, probe_in))
    }
    // Final PerformLayout at width 100.0 -> re-measures & adopts S1 in same frame!
    let final_in = @tree.LayoutInput::new(
      run_mode=input.run_mode(),
      sizing_mode=@tree.SizingMode::InherentSize,
      available_width=@style.AvailableSpace::definite(100.0),
      available_height=input.available_height(),
    )
    let out = ctx.compute_child(child, final_in)
    if input.run_mode() == @tree.RunMode::PerformLayout {
      ctx.set_child_position(child, @geom.Point::zero())
    }
    return out
  }
  @tree.LayoutOutput::zero()
}

///|
test "REQ-06/REQ-07 (B-03): deferred MeasureCache drain prevents early release on probe eviction + adopt, and text->container / clear_text release old ShapedTextId" {
  // Part 1: B-03(1) probe eviction + same-frame re-adopt
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let reusing_vm = ReusingProbeMeasurer::new()
  let root = tree.create_node()
  let leaf = tree.create_text_node("evict-then-adopt")
  assert_true(tree.append_child(root, leaf))

  let aw = @style.AvailableSpace::definite(400.0)
  let ah = @style.AvailableSpace::max_content()
  ignore(
    tree.compute_incremental(root, aw, ah, EvictingProbeSolver::{ }, reusing_vm),
  )
  let adopted = tree.committed_frame(leaf).unwrap().shaped_text_id()
  assert_false(adopted.is_none())
  // S1 (adopted) MUST STILL be active (never early-released!)
  assert_true(reusing_vm.active.contains(adopted))
  assert_eq(reusing_vm.invalid_releases, 0)
  // Non-adopted evicted slots were released at end of frame
  assert_true(reusing_vm.released.length() >= 1)

  assert_true(tree.remove_node(root))
  ignore(tree.release_retired_shaped_texts(reusing_vm))
  assert_eq(reusing_vm.active.length(), 0)
  assert_eq(reusing_vm.invalid_releases, 0)
  assert_true(tree.diagnostics().is_clean())

  // Part 2: B-03(2) text leaf converted to container AND clear_text release old ShapedTextId
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()
  let root2 = tree.create_node()
  let convertible = tree.create_text_node("becomes-container")
  let clearable = tree.create_text_node("will-clear")
  assert_true(tree.append_child(root2, convertible))
  assert_true(tree.append_child(root2, clearable))

  ignore(tree.compute_incremental(root2, aw, ah, solver, vm))
  let sid_conv = tree.committed_frame(convertible).unwrap().shaped_text_id()
  let sid_clear = tree.committed_frame(clearable).unwrap().shaped_text_id()
  assert_eq(vm.active_shaped_count(), 2)

  // Convert text leaf into container by appending a child
  let new_child = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(20.0),
      @style.Dimension::px(10.0),
    ),
  )
  assert_true(tree.append_child(convertible, new_child))
  ignore(tree.compute_incremental(root2, aw, ah, solver, vm))
  assert_true(
    tree.committed_frame(convertible).unwrap().shaped_text_id().is_none(),
  )
  assert_false(vm.is_active(sid_conv))
  assert_true(vm.is_active(sid_clear))
  assert_eq(vm.active_shaped_count(), 1)

  // clear_text keeps sid_clear alive until next layout commit, then releases it
  assert_true(tree.clear_text(clearable))
  assert_true(vm.is_active(sid_clear))
  ignore(tree.compute_incremental(root2, aw, ah, solver, vm))
  assert_true(
    tree.committed_frame(clearable).unwrap().shaped_text_id().is_none(),
  )
  assert_false(vm.is_active(sid_clear))
  assert_eq(vm.active_shaped_count(), 0)

  assert_true(tree.remove_node(root2))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "REQ-08: nested OwnerScope + early manual remove_node + reactive bindings + compute_incremental mixed lifecycle achieves strict triple-zero" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new(two_pass=true)

  let outer = rt.create_scope()
  let mut root = @geom.LayoutNodeId::invalid()
  let mut mid_scope : @delta.OwnerScope? = None
  let mut inner_scope : @delta.OwnerScope? = None
  let early_remove_nodes : Array[@geom.LayoutNodeId] = []
  let mut label_atom_opt : @delta.Atom[String]? = None
  let mut width_atom_opt : @delta.Atom[Double]? = None

  rt.with_scope(outer, () => {
    let label_atom = @delta.atom(rt, "v1")
    let width_atom = @delta.atom(rt, 80.0)
    label_atom_opt = Some(label_atom)
    width_atom_opt = Some(width_atom)
    let child_list = @delta.rx_list(rt, [])
    root = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Column,
      ),
      user_tag=1UL,
    )
    let list_host = tree.create_node(user_tag=2UL)
    assert_true(tree.append_child(root, list_host))
    assert_true(tree.bind_children(list_host, child_list))

    let ms = rt.create_scope()
    mid_scope = Some(ms)
    rt.with_scope(ms, () => {
      for i = 0; i < 6; i = i + 1 {
        let card = tree.create_node(
          style=boundary_style(160.0, 40.0),
          user_tag=(100 + i).to_uint64(),
        )
        let txt = tree.create_node(user_tag=(200 + i).to_uint64())
        assert_true(
          tree.bind_text(txt, fn() {
            ("\{label_atom.get()}-\{i}", @text.TextStyle::default())
          }),
        )
        assert_true(
          tree.bind_style(txt, fn() {
            @style.BoxStyle::default().with_width(
              @style.Dimension::px(width_atom.get()),
            )
          }),
        )
        assert_true(tree.append_child(card, txt))
        child_list.push(card)
        if i % 2 == 0 {
          early_remove_nodes.push(card)
        }
      }

      let isc = rt.create_scope()
      inner_scope = Some(isc)
      rt.with_scope(isc, () => {
        for j = 0; j < 4; j = j + 1 {
          let inner_leaf = tree.create_node(user_tag=(300 + j).to_uint64())
          assert_true(
            tree.bind_text(inner_leaf, fn() {
              ("inner-\{label_atom.get()}-\{j}", @text.TextStyle::default())
            }),
          )
          assert_true(tree.append_child(root, inner_leaf))
          if j == 1 {
            early_remove_nodes.push(inner_leaf)
          }
        }
      })
    })
  })
  let label_atom = label_atom_opt.unwrap()
  let width_atom = width_atom_opt.unwrap()

  let aw = @style.AvailableSpace::definite(600.0)
  let ah = @style.AvailableSpace::max_content()

  // Frame 1: initial layout
  let r1 = tree.compute_incremental(root, aw, ah, solver, vm, scale_factor=1.5)
  assert_remove_before_upsert(r1.patches)
  assert_eq(vm.active_shaped_count(), 10)

  // Frame 2: reactive mutations + manual early remove of subset of mid & inner nodes
  label_atom.set("v2")
  width_atom.set(120.0)
  for n in early_remove_nodes {
    assert_true(tree.remove_node(n))
  }
  let r2 = tree.compute_incremental(root, aw, ah, solver, vm, scale_factor=1.5)
  assert_remove_before_upsert(r2.patches)
  assert_true(r2.stats.emitted_removes > 0)
  // 3 mid cards removed + 1 inner leaf removed => 6 remaining text leaves
  assert_eq(vm.active_shaped_count(), 6)

  // Frame 3: dispose inner scope, mutate again, run layout
  inner_scope.unwrap().dispose()
  label_atom.set("v3")
  let r3 = tree.compute_incremental(root, aw, ah, solver, vm, scale_factor=1.25)
  assert_remove_before_upsert(r3.patches)
  assert_eq(r3.stats.emitted_removes, 3)
  assert_eq(vm.active_shaped_count(), 3)

  // Dispose mid & outer scopes and drain retired shaped texts -> strict triple-zero!
  mid_scope.unwrap().dispose()
  outer.dispose()
  assert_eq(tree.release_retired_shaped_texts(vm), 3)
  assert_eq(tree.release_retired_shaped_texts(vm), 0)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "adversarial: text-leaf RelayoutBoundary, simultaneous boundary edit + scale_factor switch, mutate-while-hidden recovery, and dead-root cleanup" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut root = @geom.LayoutNodeId::invalid()
  let mut text_boundary = @geom.LayoutNodeId::invalid()
  let mut hidden_wrap = @geom.LayoutNodeId::invalid()
  let mut hidden_leaf = @geom.LayoutNodeId::invalid()
  let mut frac_sib = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    root = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Row,
      ),
      user_tag=1UL,
    )
    text_boundary = tree.create_text_node(
      "short",
      style=boundary_style(100.0, 24.0),
      user_tag=2UL,
    )
    frac_sib = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(33.333333333333336),
        @style.Dimension::px(24.0),
      ),
      user_tag=3UL,
    )
    hidden_wrap = tree.create_node(
      style=@style.BoxStyle::default().with_display(@style.Display::None),
      user_tag=4UL,
    )
    hidden_leaf = tree.create_text_node("initial-hidden", user_tag=5UL)
    assert_true(tree.append_child(root, text_boundary))
    assert_true(tree.append_child(root, frac_sib))
    assert_true(tree.append_child(root, hidden_wrap))
    assert_true(tree.append_child(hidden_wrap, hidden_leaf))
  })

  let aw = @style.AvailableSpace::definite(400.0)
  let ah = @style.AvailableSpace::max_content()

  // Frame 1 at 1.5x
  let r1 = tree.compute_incremental(root, aw, ah, solver, vm, scale_factor=1.5)
  assert_remove_before_upsert(r1.patches)
  assert_true(tree.is_relayout_boundary(text_boundary))
  assert_eq(tree.committed_frame(hidden_wrap), None)
  assert_eq(tree.committed_frame(hidden_leaf), None)
  assert_eq(vm.active_shaped_count(), 1)

  // 1. Text-leaf itself IS a RelayoutBoundary: mutating its text visits ONLY itself (1 node, 0 container calls!)
  solver.reset_counts()
  assert_true(tree.set_text(text_boundary, "longer boundary text"))
  let r_tb = tree.compute_incremental(
    root,
    aw,
    ah,
    solver,
    vm,
    scale_factor=1.5,
  )
  assert_eq(r_tb.stats.visited_nodes, 1)
  assert_eq(solver.container_calls.val, 0)
  assert_eq(r_tb.stats.text_measure_calls, 1)
  assert_eq(vm.active_shaped_count(), 1)

  // 2. Simultaneous RelayoutBoundary text edit + scale_factor switch (1.5 -> 1.25):
  //    only text_boundary is solved (visited_nodes == 1, container_calls == 0),
  //    AND frac_sib still realigns to 1.25x!
  solver.reset_counts()
  let frac_15 = tree.committed_frame(frac_sib).unwrap().rect()
  assert_true(tree.set_text(text_boundary, "scaled boundary text"))
  let r_combo = tree.compute_incremental(
    root,
    aw,
    ah,
    solver,
    vm,
    scale_factor=1.25,
  )
  assert_remove_before_upsert(r_combo.patches)
  assert_eq(r_combo.stats.visited_nodes, 1)
  assert_eq(solver.container_calls.val, 0)
  assert_not_eq(tree.committed_frame(frac_sib).unwrap().rect(), frac_15)

  // 3. Mutate text inside Display::None subtree, run a frame (0 removes, 0 measures), then restore Display::Flex
  assert_true(tree.set_text(hidden_leaf, "mutated-while-hidden"))
  let r_hidden_mut = tree.compute_incremental(
    root,
    aw,
    ah,
    solver,
    vm,
    scale_factor=1.25,
  )
  assert_eq(r_hidden_mut.stats.text_measure_calls, 0)
  assert_eq(r_hidden_mut.stats.emitted_removes, 0)
  assert_eq(r_hidden_mut.stats.emitted_upserts, 0)
  assert_eq(vm.active_shaped_count(), 1)

  assert_true(
    tree.set_style(
      hidden_wrap,
      @style.BoxStyle::default().with_display(@style.Display::Flex),
    ),
  )
  let r_unhide = tree.compute_incremental(
    root,
    aw,
    ah,
    solver,
    vm,
    scale_factor=1.25,
  )
  assert_remove_before_upsert(r_unhide.patches)
  assert_true(tree.committed_frame(hidden_leaf) is Some(_))
  assert_eq(r_unhide.stats.text_measure_calls, 1)
  assert_eq(vm.active_shaped_count(), 2)

  // 4. Passing an invalid root_id cleans up the entire previously committed root & releases all ShapedTextId
  let r_dead = tree.compute_incremental(
    @geom.LayoutNodeId::invalid(),
    aw,
    ah,
    solver,
    vm,
  )
  assert_eq(r_dead.stats.emitted_removes, 5)
  assert_eq(r_dead.stats.emitted_upserts, 0)
  assert_eq(vm.active_shaped_count(), 0)

  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
fn assert_no_duplicate_upserts(
  patches : Array[@geom.LayoutPatch],
) -> Unit raise {
  let seen : Map[@geom.LayoutNodeId, Unit] = Map([])
  for p in patches {
    if p.is_upsert() {
      let id = p.node_id()
      assert_false(seen.contains(id))
      seen.set(id, ())
    }
  }
}

///|
test "DEF-02 repro 1 & 3: need_full_root_solve (sibling edit & viewport resize) preserves dirty RelayoutBoundary beneath clean cached intermediate container" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut root = @geom.LayoutNodeId::invalid()
  let mut sib = @geom.LayoutNodeId::invalid()
  let mut mid = @geom.LayoutNodeId::invalid()
  let mut inner_b = @geom.LayoutNodeId::invalid()
  let mut leaf = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    root = tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Column,
      ),
      user_tag=1UL,
    )
    sib = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(100.0),
        @style.Dimension::px(20.0),
      ),
      user_tag=2UL,
    )
    // Fixed-size clean intermediate container (overflow Visible -> NOT a RelayoutBoundary)
    // whose own LayoutInput stays identical across root sibling/viewport changes.
    let mid_wrap = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(220.0),
        @style.Dimension::px(100.0),
      ),
      user_tag=3UL,
    )
    mid = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(200.0),
        @style.Dimension::px(80.0),
      ),
      user_tag=4UL,
    )
    inner_b = tree.create_node(style=boundary_style(160.0, 40.0), user_tag=5UL)
    leaf = tree.create_text_node("initial", user_tag=6UL)
    assert_true(tree.append_child(root, sib))
    assert_true(tree.append_child(root, mid_wrap))
    assert_true(tree.append_child(mid_wrap, mid))
    assert_true(tree.append_child(mid, inner_b))
    assert_true(tree.append_child(inner_b, leaf))
  })

  let aw1 = @style.AvailableSpace::definite(400.0)
  let ah = @style.AvailableSpace::max_content()
  ignore(tree.compute_incremental(root, aw1, ah, solver, vm))
  assert_true(tree.is_relayout_boundary(inner_b))
  assert_false(tree.is_relayout_boundary(mid))
  assert_eq(vm.active_shaped_count(), 1)

  // Repro 1: root sibling style change (need_full_root_solve) + dirty inner_b beneath clean mid
  solver.reset_counts()
  let sid_before_1 = tree.committed_frame(leaf).unwrap().shaped_text_id()
  assert_true(
    tree.set_style(
      sib,
      @style.BoxStyle::default().with_size(
        @style.Dimension::px(100.0),
        @style.Dimension::px(30.0),
      ),
    ),
  )
  assert_true(tree.set_text(leaf, "updated-repro-1"))
  let r1 = tree.compute_incremental(root, aw1, ah, solver, vm)
  assert_remove_before_upsert(r1.patches)
  assert_no_duplicate_upserts(r1.patches)
  assert_eq(solver.node_calls(mid), 0)
  assert_eq(solver.node_calls(inner_b), 1)
  assert_eq(r1.stats.text_measure_calls, 1)
  let sid_after_1 = tree.committed_frame(leaf).unwrap().shaped_text_id()
  assert_not_eq(sid_after_1, sid_before_1)
  assert_false(vm.is_active(sid_before_1))
  assert_true(vm.is_active(sid_after_1))
  assert_false(tree.is_dirty(inner_b))
  assert_false(tree.is_dirty(leaf))

  // Repro 3: viewport root_input change (400 -> 500) + dirty inner_b beneath clean mid
  solver.reset_counts()
  let aw2 = @style.AvailableSpace::definite(500.0)
  assert_true(tree.set_text(leaf, "updated-repro-3"))
  let r3 = tree.compute_incremental(root, aw2, ah, solver, vm)
  assert_remove_before_upsert(r3.patches)
  assert_no_duplicate_upserts(r3.patches)
  assert_eq(solver.node_calls(mid), 0)
  assert_eq(solver.node_calls(inner_b), 1)
  assert_eq(r3.stats.text_measure_calls, 1)
  let sid_after_3 = tree.committed_frame(leaf).unwrap().shaped_text_id()
  assert_not_eq(sid_after_3, sid_after_1)
  assert_false(vm.is_active(sid_after_1))
  assert_true(vm.is_active(sid_after_3))
  assert_false(tree.is_dirty(inner_b))
  assert_eq(vm.active_shaped_count(), 1)

  scope.dispose()
  assert_eq(tree.release_retired_shaped_texts(vm), 1)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "DEF-02 repro 2: nested RelayoutBoundary separated by clean cached mid solves inner_b once while direct child boundary also solves strictly once" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut root = @geom.LayoutNodeId::invalid()
  let mut outer_b = @geom.LayoutNodeId::invalid()
  let mut outer_sib = @geom.LayoutNodeId::invalid()
  let mut mid = @geom.LayoutNodeId::invalid()
  let mut inner_b = @geom.LayoutNodeId::invalid()
  let mut inner_leaf = @geom.LayoutNodeId::invalid()
  let mut direct_b = @geom.LayoutNodeId::invalid()
  let mut direct_leaf = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    root = tree.create_node(user_tag=1UL)
    outer_b = tree.create_node(
      style=boundary_style(400.0, 300.0).with_flex_direction(
        @style.FlexDirection::Column,
      ),
      user_tag=2UL,
    )
    outer_sib = tree.create_text_node("outer-sib-1", user_tag=3UL)
    mid = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(200.0),
        @style.Dimension::px(80.0),
      ),
      user_tag=4UL,
    )
    inner_b = tree.create_node(style=boundary_style(160.0, 40.0), user_tag=5UL)
    inner_leaf = tree.create_text_node("inner-1", user_tag=6UL)
    direct_b = tree.create_node(style=boundary_style(160.0, 40.0), user_tag=7UL)
    direct_leaf = tree.create_text_node("direct-1", user_tag=8UL)

    assert_true(tree.append_child(root, outer_b))
    assert_true(tree.append_child(outer_b, outer_sib))
    assert_true(tree.append_child(outer_b, mid))
    assert_true(tree.append_child(mid, inner_b))
    assert_true(tree.append_child(inner_b, inner_leaf))
    assert_true(tree.append_child(outer_b, direct_b))
    assert_true(tree.append_child(direct_b, direct_leaf))
  })

  let aw = @style.AvailableSpace::definite(500.0)
  let ah = @style.AvailableSpace::max_content()
  ignore(tree.compute_incremental(root, aw, ah, solver, vm))
  assert_eq(vm.active_shaped_count(), 3)

  // Dirty outer_sib (enqueues outer_b), inner_leaf (enqueues inner_b under clean mid),
  // AND direct_leaf (enqueues direct_b directly under outer_b) all in the same frame!
  solver.reset_counts()
  let old_inner_sid = tree.committed_frame(inner_leaf).unwrap().shaped_text_id()
  let old_direct_sid = tree
    .committed_frame(direct_leaf)
    .unwrap()
    .shaped_text_id()
  assert_true(tree.set_text(outer_sib, "outer-sib-2"))
  assert_true(tree.set_text(inner_leaf, "inner-2"))
  assert_true(tree.set_text(direct_leaf, "direct-2"))

  let r = tree.compute_incremental(root, aw, ah, solver, vm)
  assert_remove_before_upsert(r.patches)
  assert_no_duplicate_upserts(r.patches)
  assert_eq(solver.node_calls(root), 0)
  assert_eq(solver.node_calls(outer_b), 1)
  assert_eq(solver.node_calls(mid), 0)
  assert_eq(solver.node_calls(inner_b), 1)
  assert_eq(solver.node_calls(direct_b), 1)
  assert_eq(r.stats.text_measure_calls, 3)
  assert_false(vm.is_active(old_inner_sid))
  assert_false(vm.is_active(old_direct_sid))
  assert_eq(vm.active_shaped_count(), 3)
  assert_false(tree.is_dirty(outer_b))
  assert_false(tree.is_dirty(inner_b))
  assert_false(tree.is_dirty(direct_b))

  scope.dispose()
  assert_eq(tree.release_retired_shaped_texts(vm), 3)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}

///|
test "DEF-02 repro 4 & 3-level nested: high-DPI 1.5x/1.25x/None simultaneous outer translation of clean intermediates + dirty inner boundaries matches cold layout bit-for-bit" {
  let scales : Array[Double?] = [Some(1.5), Some(1.25), None]
  for sf_opt in scales {
    let rt = @delta.Runtime::new()
    let scope = rt.create_scope()
    let tree = @tree.LayoutTree::new(rt)
    let vm = @text.VirtualTextMeasurer::new()
    let solver = MockStackSolver::new()

    let mut root = @geom.LayoutNodeId::invalid()
    let mut b1 = @geom.LayoutNodeId::invalid()
    let mut lead1 = @geom.LayoutNodeId::invalid()
    let mut mid1 = @geom.LayoutNodeId::invalid()
    let mut b2 = @geom.LayoutNodeId::invalid()
    let mut lead2 = @geom.LayoutNodeId::invalid()
    let mut mid2 = @geom.LayoutNodeId::invalid()
    let mut b3 = @geom.LayoutNodeId::invalid()
    let mut leaf3 = @geom.LayoutNodeId::invalid()

    rt.with_scope(scope, () => {
      root = tree.create_node(
        style=@style.BoxStyle::default().with_flex_direction(
          @style.FlexDirection::Row,
        ),
        user_tag=1UL,
      )
      b1 = tree.create_node(
        style=boundary_style(400.0, 200.0).with_flex_direction(
          @style.FlexDirection::Row,
        ),
        user_tag=2UL,
      )
      lead1 = tree.create_node(
        style=@style.BoxStyle::default().with_size(
          @style.Dimension::px(10.0),
          @style.Dimension::px(20.0),
        ),
        user_tag=3UL,
      )
      mid1 = tree.create_node(
        style=@style.BoxStyle::default()
          .with_flex_direction(@style.FlexDirection::Row)
          .with_size(@style.Dimension::px(300.0), @style.Dimension::px(150.0)),
        user_tag=4UL,
      )
      b2 = tree.create_node(
        style=boundary_style(260.0, 120.0).with_flex_direction(
          @style.FlexDirection::Row,
        ),
        user_tag=5UL,
      )
      lead2 = tree.create_node(
        style=@style.BoxStyle::default().with_size(
          @style.Dimension::px(5.0),
          @style.Dimension::px(20.0),
        ),
        user_tag=6UL,
      )
      mid2 = tree.create_node(
        style=@style.BoxStyle::default()
          .with_flex_direction(@style.FlexDirection::Row)
          .with_size(@style.Dimension::px(200.0), @style.Dimension::px(90.0)),
        user_tag=7UL,
      )
      b3 = tree.create_node(
        style=boundary_style(140.0, 50.0).with_flex_direction(
          @style.FlexDirection::Row,
        ),
        user_tag=8UL,
      )
      leaf3 = tree.create_text_node("deep-v1", user_tag=9UL)

      assert_true(tree.append_child(root, b1))
      assert_true(tree.append_child(b1, lead1))
      assert_true(tree.append_child(b1, mid1))
      assert_true(tree.append_child(mid1, b2))
      assert_true(tree.append_child(b2, lead2))
      assert_true(tree.append_child(b2, mid2))
      assert_true(tree.append_child(mid2, b3))
      assert_true(tree.append_child(b3, leaf3))
    })

    let aw = @style.AvailableSpace::definite(500.0)
    let ah = @style.AvailableSpace::max_content()
    ignore(
      tree.compute_incremental(root, aw, ah, solver, vm, scale_factor?=sf_opt),
    )

    // Same frame: translate clean mid1 via lead1 (+0.3333px), translate clean mid2 via lead2 (+0.3333px),
    // AND mutate text inside b3!
    solver.reset_counts()
    let old_sid = tree.committed_frame(leaf3).unwrap().shaped_text_id()
    assert_true(
      tree.set_style(
        lead1,
        @style.BoxStyle::default().with_size(
          @style.Dimension::px(10.333333333333334),
          @style.Dimension::px(20.0),
        ),
      ),
    )
    assert_true(
      tree.set_style(
        lead2,
        @style.BoxStyle::default().with_size(
          @style.Dimension::px(5.333333333333334),
          @style.Dimension::px(20.0),
        ),
      ),
    )
    assert_true(tree.set_text(leaf3, "deep-v2-longer"))

    let r = tree.compute_incremental(
      root,
      aw,
      ah,
      solver,
      vm,
      scale_factor?=sf_opt,
    )
    assert_remove_before_upsert(r.patches)
    assert_no_duplicate_upserts(r.patches)
    assert_eq(solver.node_calls(root), 0)
    assert_eq(solver.node_calls(b1), 1)
    assert_eq(solver.node_calls(mid1), 0)
    assert_eq(solver.node_calls(b2), 1)
    assert_eq(solver.node_calls(mid2), 0)
    assert_eq(solver.node_calls(b3), 1)
    assert_eq(r.stats.text_measure_calls, 1)
    assert_false(vm.is_active(old_sid))
    assert_eq(vm.active_shaped_count(), 1)
    assert_false(tree.is_dirty(b1))
    assert_false(tree.is_dirty(b2))
    assert_false(tree.is_dirty(b3))

    // Build identical cold tree and verify bit-identical geometry for every node!
    let cold_rt = @delta.Runtime::new()
    let cold_tree = @tree.LayoutTree::new(cold_rt)
    let cold_vm = @text.VirtualTextMeasurer::new()
    let c_root = cold_tree.create_node(
      style=@style.BoxStyle::default().with_flex_direction(
        @style.FlexDirection::Row,
      ),
      user_tag=1UL,
    )
    let c_b1 = cold_tree.create_node(
      style=boundary_style(400.0, 200.0).with_flex_direction(
        @style.FlexDirection::Row,
      ),
      user_tag=2UL,
    )
    let c_lead1 = cold_tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(10.333333333333334),
        @style.Dimension::px(20.0),
      ),
      user_tag=3UL,
    )
    let c_mid1 = cold_tree.create_node(
      style=@style.BoxStyle::default()
        .with_flex_direction(@style.FlexDirection::Row)
        .with_size(@style.Dimension::px(300.0), @style.Dimension::px(150.0)),
      user_tag=4UL,
    )
    let c_b2 = cold_tree.create_node(
      style=boundary_style(260.0, 120.0).with_flex_direction(
        @style.FlexDirection::Row,
      ),
      user_tag=5UL,
    )
    let c_lead2 = cold_tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(5.333333333333334),
        @style.Dimension::px(20.0),
      ),
      user_tag=6UL,
    )
    let c_mid2 = cold_tree.create_node(
      style=@style.BoxStyle::default()
        .with_flex_direction(@style.FlexDirection::Row)
        .with_size(@style.Dimension::px(200.0), @style.Dimension::px(90.0)),
      user_tag=7UL,
    )
    let c_b3 = cold_tree.create_node(
      style=boundary_style(140.0, 50.0).with_flex_direction(
        @style.FlexDirection::Row,
      ),
      user_tag=8UL,
    )
    let c_leaf3 = cold_tree.create_text_node("deep-v2-longer", user_tag=9UL)
    assert_true(cold_tree.append_child(c_root, c_b1))
    assert_true(cold_tree.append_child(c_b1, c_lead1))
    assert_true(cold_tree.append_child(c_b1, c_mid1))
    assert_true(cold_tree.append_child(c_mid1, c_b2))
    assert_true(cold_tree.append_child(c_b2, c_lead2))
    assert_true(cold_tree.append_child(c_b2, c_mid2))
    assert_true(cold_tree.append_child(c_mid2, c_b3))
    assert_true(cold_tree.append_child(c_b3, c_leaf3))
    ignore(
      cold_tree.compute_incremental(
        c_root,
        aw,
        ah,
        MockStackSolver::new(),
        cold_vm,
        scale_factor?=sf_opt,
      ),
    )

    assert_eq(tree.committed_frame(root), cold_tree.committed_frame(c_root))
    assert_eq(tree.committed_frame(b1), cold_tree.committed_frame(c_b1))
    assert_eq(tree.committed_frame(lead1), cold_tree.committed_frame(c_lead1))
    assert_eq(tree.committed_frame(mid1), cold_tree.committed_frame(c_mid1))
    assert_eq(tree.committed_frame(b2), cold_tree.committed_frame(c_b2))
    assert_eq(tree.committed_frame(lead2), cold_tree.committed_frame(c_lead2))
    assert_eq(tree.committed_frame(mid2), cold_tree.committed_frame(c_mid2))
    assert_eq(tree.committed_frame(b3), cold_tree.committed_frame(c_b3))
    // For leaf3 compare all geometry/metric fields (ShapedTextId differs across separate measurers)
    let warm_leaf = tree.committed_frame(leaf3).unwrap()
    let cold_leaf = cold_tree.committed_frame(c_leaf3).unwrap()
    assert_eq(
      warm_leaf.with_shaped_text_id(@geom.ShapedTextId::none()),
      cold_leaf.with_shaped_text_id(@geom.ShapedTextId::none()),
    )

    assert_true(cold_tree.remove_node(c_root))
    ignore(cold_tree.release_retired_shaped_texts(cold_vm))
    scope.dispose()
    ignore(tree.release_retired_shaped_texts(vm))
    assert_true(tree.diagnostics().is_clean())
    assert_true(cold_tree.diagnostics().is_clean())
    assert_true(rt.diagnostics().is_clean())
    assert_true(cold_rt.diagnostics().is_clean())
    vm.assert_clean()
    cold_vm.assert_clean()
  }
}

///|
test "DEF-02 repro 5 & same-frame hide clean mid: zoom-out root switch preserves dirty inner boundary, and hiding clean mid skips & cleans dirty inner boundary" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let vm = @text.VirtualTextMeasurer::new()
  let solver = MockStackSolver::new()

  let mut outer = @geom.LayoutNodeId::invalid()
  let mut sub_root = @geom.LayoutNodeId::invalid()
  let mut inner_b = @geom.LayoutNodeId::invalid()
  let mut leaf = @geom.LayoutNodeId::invalid()

  rt.with_scope(scope, () => {
    outer = tree.create_node(
      style=@style.BoxStyle::default()
        .with_flex_direction(@style.FlexDirection::Row)
        .with_size(@style.Dimension::px(400.0), @style.Dimension::px(200.0)),
      user_tag=1UL,
    )
    // sub_root has fixed size so its LayoutInput under `outer` (400x200) matches
    // its LayoutInput when laid out as root under (400, MaxContent) or (400, 200).
    sub_root = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(200.0),
        @style.Dimension::px(100.0),
      ),
      user_tag=2UL,
    )
    inner_b = tree.create_node(style=boundary_style(160.0, 40.0), user_tag=3UL)
    leaf = tree.create_text_node("zoom-v1", user_tag=4UL)
    assert_true(tree.append_child(outer, sub_root))
    assert_true(tree.append_child(sub_root, inner_b))
    assert_true(tree.append_child(inner_b, leaf))
  })

  let aw = @style.AvailableSpace::definite(400.0)
  let ah = @style.AvailableSpace::definite(200.0)
  // Frame 1: lay out sub_root directly
  ignore(tree.compute_incremental(sub_root, aw, ah, solver, vm))
  assert_eq(vm.active_shaped_count(), 1)
  let sid_v1 = tree.committed_frame(leaf).unwrap().shaped_text_id()

  // Repro 5: mutate leaf inside inner_b (truncating at inner_b so sub_root stays CLEAN!)
  // and zoom out to `outer` (root_changed triggers need_full_root_solve, sub_root hits cache!)
  solver.reset_counts()
  assert_true(tree.set_text(leaf, "zoom-v2"))
  let r_zoom_out = tree.compute_incremental(outer, aw, ah, solver, vm)
  assert_remove_before_upsert(r_zoom_out.patches)
  assert_no_duplicate_upserts(r_zoom_out.patches)
  assert_eq(solver.node_calls(sub_root), 0)
  assert_eq(solver.node_calls(inner_b), 1)
  assert_eq(r_zoom_out.stats.text_measure_calls, 1)
  let sid_v2 = tree.committed_frame(leaf).unwrap().shaped_text_id()
  assert_not_eq(sid_v2, sid_v1)
  assert_false(vm.is_active(sid_v1))
  assert_true(vm.is_active(sid_v2))
  assert_false(tree.is_dirty(inner_b))

  // Same-frame hide clean intermediate container:
  // First enqueue inner_b via text edit, then in the SAME frame hide `sub_root` with Display::None!
  // inner_b MUST NOT be solved or upserted, and sub_root/inner_b/leaf MUST be removed & ShapedTextId released.
  solver.reset_counts()
  assert_true(tree.set_text(leaf, "should-not-measure"))
  assert_true(
    tree.set_style(
      sub_root,
      @style.BoxStyle::default().with_display(@style.Display::None),
    ),
  )
  let r_hide = tree.compute_incremental(outer, aw, ah, solver, vm)
  assert_remove_before_upsert(r_hide.patches)
  assert_no_duplicate_upserts(r_hide.patches)
  assert_eq(solver.node_calls(inner_b), 0)
  assert_eq(r_hide.stats.text_measure_calls, 0)
  assert_eq(r_hide.stats.emitted_removes, 3)
  assert_eq(tree.committed_frame(sub_root), None)
  assert_eq(tree.committed_frame(inner_b), None)
  assert_eq(tree.committed_frame(leaf), None)
  assert_false(vm.is_active(sid_v2))
  assert_eq(vm.active_shaped_count(), 0)

  scope.dispose()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  vm.assert_clean()
}
