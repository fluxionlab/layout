///|
/// The host interns equal shapes, including across nodes and constraints.
priv struct SharedMeasurer {
  released : Array[UInt64]
  mut calls : Int32
  mut shape : UInt64
  mut width : Double
}

///|
fn SharedMeasurer::new() -> SharedMeasurer {
  { released: [], calls: 0, shape: 42UL, width: 12.0, }
}

///|
impl @layout.TextMeasurer for SharedMeasurer with fn measure(
  self,
  _text,
  _style,
  _w,
  _h,
) {
  self.calls += 1
  @layout.TextMeasureResult::new(
    size=@layout.Size::new(self.width, 12.0),
    first_baseline=10.0,
    last_baseline=10.0,
    line_count=1,
    shaped_text_id=@layout.ShapedTextId::from_u64(self.shape),
  )
}

///|
impl @layout.TextMeasurer for SharedMeasurer with fn release(self, id) {
  self.released.push(id.to_u64())
}

///|
test "shared 42 survives the first removal and retires once for same or separate frames" {
  for together in [false, true] {
    let rt = @delta.Runtime::new()
    let e = @layout.LayoutEngine::new(rt)
    let m = SharedMeasurer::new()
    let root = e.create_node(style=@layout.flex_column())
    let a = e.create_text_node("x")
    let b = e.create_text_node("x")
    assert_true(e.set_children(root, [a, b]))
    let run = fn() { e.compute(root, 300.0, 500.0, m) }
    ignore(run())
    for node in [a, b] {
      assert_eq(
        e.committed_frame(node).unwrap().shaped_text_id().to_u64(),
        42UL,
      )
    }
    assert_true(e.remove_node(a))
    if !together {
      ignore(run())
      assert_eq(e.committed_frame(b).unwrap().shaped_text_id().to_u64(), 42UL)
      assert_eq(m.released, [])
    }
    assert_true(e.remove_node(b))
    ignore(run())
    assert_eq(m.released, [42UL])
    assert_eq(run().stats, @layout.SolverStats::zero())
    assert_true(e.remove_node(root))
    assert_eq(e.release_retired_shaped_texts(m), 0)
    assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
  }
}

///|
test "same-frame handoff, hiding and switching roots preserve a shared shape until teardown" {
  let rt = @delta.Runtime::new()
  let owner = rt.create_scope()
  let e = @layout.LayoutEngine::new(rt)
  let m = SharedMeasurer::new()
  let root = e.create_node(style=@layout.flex_column(), owner~)
  let a = e.create_text_node("x", owner~)
  assert_true(e.append_child(root, a))
  ignore(e.compute(root, 300.0, 500.0, m))
  assert_true(e.remove_node(a))
  let b = e.create_text_node("x", owner~)
  assert_true(e.append_child(root, b))
  ignore(e.compute(root, 300.0, 500.0, m))
  assert_eq(m.released, [])
  let c = e.create_text_node("x", owner~)
  assert_true(e.append_child(root, c))
  ignore(e.compute(root, 300.0, 500.0, m))
  assert_eq(e.diagnostics().active_shaped_texts, 1)
  assert_true(
    e.set_style(b, @layout.flex_row().with_display(@layout.Display::None)),
  )
  ignore(e.compute(root, 300.0, 500.0, m))
  assert_eq(e.committed_frame(b), None)
  assert_eq(m.released, [])
  let d = e.create_text_node("x", owner~)
  ignore(e.compute(d, 300.0, 500.0, m))
  assert_eq(e.committed_frame(c), None)
  assert_eq(e.committed_frame(d).unwrap().shaped_text_id().to_u64(), 42UL)
  assert_eq(m.released, [])
  owner.dispose()
  assert_eq(e.diagnostics().active_shaped_texts, 1)
  assert_eq(e.release_retired_shaped_texts(m), 1)
  assert_eq(m.released, [42UL])
  assert_eq(e.drain_retired_shaped_texts(), [])
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "shared adopted shapes survive invalidation and clear until the last local reference disappears" {
  let rt = @delta.Runtime::new()
  let e = @layout.LayoutEngine::new(rt)
  let m = SharedMeasurer::new()
  let root = e.create_node(style=@layout.flex_column())
  let a = e.create_text_node("x")
  let b = e.create_text_node("x")
  assert_true(e.set_children(root, [a, b]))
  let run = fn() { e.compute(root, 300.0, 500.0, m) }
  ignore(run())
  let calls = m.calls
  m.shape = 43UL
  m.width = 24.0
  assert_true(e.set_text(a, "y"))
  assert_eq(e.drain_retired_shaped_texts(), [])
  ignore(run())
  assert_true(m.calls > calls)
  assert_eq(e.committed_frame(a).unwrap().shaped_text_id().to_u64(), 43UL)
  assert_eq(e.committed_frame(b).unwrap().shaped_text_id().to_u64(), 42UL)
  assert_eq(m.released, [])
  assert_true(e.clear_text(b))
  assert_eq(e.drain_retired_shaped_texts(), [])
  ignore(run())
  assert_eq(m.released, [42UL])
  assert_true(e.remove_node(root))
  assert_eq(e.drain_retired_shaped_texts(), [
    @layout.ShapedTextId::from_u64(43UL),
  ])
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "host can refresh unchanged text within a single boundary and switch back to the shared ID" {
  let rt = @delta.Runtime::new()
  let e = @layout.LayoutEngine::new(rt)
  let m = SharedMeasurer::new()
  let root = e.create_node(style=@layout.flex_column())
  let style = @layout.block_style()
    .with_size(@layout.px(100.0), @layout.px(40.0))
    .with_overflow(@layout.OverflowAxes::both(@layout.Overflow::Hidden))
  let a = e.create_text_node("x", style~)
  let b = e.create_text_node("x", style~)
  assert_true(e.set_children(root, [a, b]))
  let run = fn() { e.compute(root, 300.0, 500.0, m) }
  ignore(run())
  let original = e.committed_frame(a).unwrap()
  let sibling = e.committed_frame(b)
  let measured = m.calls
  assert_true(e.is_relayout_boundary(a))
  m.shape = 43UL
  m.width = 24.0
  assert_true(e.set_text(a, "x"))
  assert_eq(run().stats, @layout.SolverStats::zero())
  assert_false(e.invalidate_text_measurement(root))
  assert_true(e.invalidate_text_measurement(a))
  assert_true(e.invalidate_text_measurement(a))
  assert_eq(e.committed_frame(a), Some(original))
  assert_eq(e.drain_retired_shaped_texts(), [])
  let changed = run()
  assert_eq(changed.stats.visited_nodes, 1)
  assert_eq(changed.stats.text_measure_calls, 1)
  assert_eq(changed.stats.emitted_upserts, 1)
  assert_eq(m.calls, measured + 1)
  assert_eq(e.committed_frame(a).unwrap().content_size().width(), 24.0)
  assert_eq(e.committed_frame(a).unwrap().shaped_text_id().to_u64(), 43UL)
  assert_eq(e.committed_frame(b), sibling)
  assert_eq(m.released, [])
  m.shape = 42UL
  m.width = 12.0
  assert_true(e.tree().invalidate_text_measurement(a))
  ignore(run())
  assert_eq(e.committed_frame(a), Some(original))
  assert_eq(m.released, [43UL])
  assert_eq(run().stats, @layout.SolverStats::zero())
  assert_true(e.remove_node(root))
  assert_false(e.invalidate_text_measurement(a))
  assert_eq(e.release_retired_shaped_texts(m), 1)
  assert_eq(m.released, [43UL, 42UL])
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "each tree sends its own last-reference notice to a shared host pool" {
  let rt = @delta.Runtime::new()
  let m = SharedMeasurer::new()
  let a = @layout.LayoutEngine::new(rt)
  let b = @layout.LayoutEngine::new(rt)
  let left = a.create_text_node("x")
  let right = b.create_text_node("x")
  ignore(a.compute(left, 100.0, 100.0, m))
  ignore(b.compute(right, 100.0, 100.0, m))
  assert_true(a.remove_node(left))
  assert_eq(a.release_retired_shaped_texts(m), 1)
  assert_eq(m.released, [42UL])
  assert_eq(b.committed_frame(right).unwrap().shaped_text_id().to_u64(), 42UL)
  assert_eq(b.release_retired_shaped_texts(m), 0)
  assert_true(b.remove_node(right))
  ignore(b.compute(right, 100.0, 100.0, m))
  assert_eq(m.released, [42UL, 42UL])
  assert_true(a.diagnostics().is_clean() && b.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
