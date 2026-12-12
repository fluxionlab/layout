///|
/// First child adopts width 100, second probes 100 and adopts 110.
/// Later extra probes evict both widths from the second child's LRU.
priv struct SharedProbeSolver {
  probe_node : @geom.LayoutNodeId
  mut probes : Array[Double]
}

///|
impl @tree.ChildSolver for SharedProbeSolver with fn compute_container(
  self,
  ctx,
  id,
  input,
) {
  let h = input.available_height()
  for child in ctx.children(id) {
    let probe = child == self.probe_node
    if probe {
      for width in self.probes {
        ignore(
          ctx.measure_text(child, @style.AvailableSpace::definite(width), h),
        )
      }
    }
    ignore(
      ctx.compute_child(
        child,
        @tree.LayoutInput::new(
          run_mode=input.run_mode(),
          available_width=@style.AvailableSpace::definite(
            if probe {
              110.0
            } else {
              100.0
            },
          ),
          available_height=h,
        ),
      ),
    )
  }
  @tree.LayoutOutput::zero()
}

///|
test "a probe alone pins another node's adopted ID until eviction, and adoption alone survives eviction" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let m = ReusingProbeMeasurer::new()
  let root = tree.create_node()
  let a = tree.create_text_node("x")
  let b = tree.create_text_node("x")
  assert_true(tree.set_children(root, [a, b]))
  let solver : SharedProbeSolver = { probe_node: b, probes: [100.0], }
  let run = fn(w) {
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(w),
      @style.AvailableSpace::max_content(),
      solver,
      m,
    )
  }
  ignore(run(300.0))
  let first = tree.committed_frame(a).unwrap().shaped_text_id()
  let second = tree.committed_frame(b).unwrap().shaped_text_id()
  assert_true(first != second)
  assert_true(tree.remove_node(a))
  assert_eq(tree.drain_retired_shaped_texts(), [])
  solver.probes = [120.0, 130.0, 140.0, 150.0, 160.0, 170.0, 180.0, 190.0]
  ignore(run(301.0))
  assert_eq(m.released, [first])
  assert_true(m.active.contains(second))
  assert_eq(tree.diagnostics().active_shaped_texts, 9)
  assert_true(tree.remove_node(root))
  assert_eq(tree.release_retired_shaped_texts(m), 9)
  assert_eq(m.invalid_releases, 0)
  assert_eq(m.active.length(), 0)
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}

///|
test "cross-cache reacquisition cancels a pending retirement and later eviction reorders it" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let m = ReusingProbeMeasurer::new()
  let root = tree.create_node()
  let a = tree.create_text_node("x")
  let b = tree.create_text_node("x")
  let solver : SharedProbeSolver = {
    probe_node: b,
    probes: [
      90.0, 100.0, 120.0, 130.0, 140.0, 150.0, 160.0, 170.0, 180.0, 190.0,
    ],
  }
  let run = fn() {
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::max_content(),
      solver,
      m,
    )
  }
  assert_true(tree.append_child(root, a))
  ignore(run())
  let first = tree.committed_frame(a).unwrap().shaped_text_id()
  assert_true(tree.remove_node(a))
  assert_true(tree.append_child(root, b))
  // 100 retires, is probed again, then retires after 90. Final layout evicts 120.
  ignore(run())
  assert_eq(m.released, [
    m.key_to_id.get(90.0).unwrap(),
    first,
    m.key_to_id.get(120.0).unwrap(),
  ])
  assert_true(tree.remove_node(root))
  assert_eq(tree.release_retired_shaped_texts(m), 8)
  assert_eq(m.invalid_releases, 0)
  assert_eq(m.active.length(), 0)
  assert_true(tree.diagnostics().is_clean() && rt.diagnostics().is_clean())
}
