///|
priv struct FontFixture {
  mut baseline : Double
  mut calls : Int32
}

///|
impl @layout.TextMeasurer for FontFixture with fn measure(self, text, _, _, _) {
  let baseline = if text == "peer" {
    14.0
  } else {
    self.calls += 1
    self.baseline
  }
  @layout.TextMeasureResult::new(
    size=@layout.Size::new(24.0, 24.0),
    first_baseline=baseline,
    last_baseline=baseline,
    line_count=1,
    shaped_text_id=@layout.ShapedTextId::none(),
  )
}

///|
impl @layout.TextMeasurer for FontFixture with fn release(_, _) {
  abort("none must never be released")
}

///|
fn clipped_box(
  style~ : @layout.BoxStyle = @layout.block_style(),
) -> @layout.BoxStyle {
  style
  .with_size(@layout.px(100.0), @layout.px(40.0))
  .with_overflow(@layout.OverflowAxes::both(@layout.Overflow::Hidden))
}

///|
test "font change in a fixed text boundary updates the parent baseline before committing" {
  let sample = fn(warm : Bool) raise {
    let rt = @delta.Runtime::new()
    let e = @layout.LayoutEngine::new(rt)
    let m : FontFixture = {
      baseline: if warm {
        10.0
      } else {
        18.0
      },
      calls: 0,
    }
    let root = e.create_node(style=@layout.flex_column())
    let a = e.create_text_node("x", style=clipped_box())
    let b = e.create_node(style=clipped_box())
    assert_true(e.set_children(root, [a, b]))
    let run = fn() { e.compute(root, 300.0, 500.0, m) }
    ignore(run())
    if warm {
      assert_true(e.is_relayout_boundary(a))
      m.baseline = 18.0
      assert_true(e.invalidate_text_measurement(a))
      let res = run()
      assert_eq(res.stats.text_measure_calls, 1)
      assert_eq(res.stats.emitted_upserts, 2)
      assert_eq(res.stats.visited_nodes, 2)
      assert_eq(run().stats, @layout.SolverStats::zero())
    }
    let result = (
      e.committed_frame(a).unwrap(),
      e.committed_frame(root).unwrap(),
    )
    assert_true(e.remove_node(root))
    assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
    result
  }
  let cold = sample(false)
  assert_eq(cold.1.first_baseline(), Some(18.0))
  assert_eq(sample(true), cold)
}

///|
#derive(Eq)
priv enum BaselineEdit {
  Refresh
  Change
  Clear
}

///|
/// A clipped box exports the first item's baseline through a cached wrapper
/// to the outer alignment group. A second solve must not emit an interim frame.
fn baseline_frames(
  outer : @layout.BoxStyle,
  edit : BaselineEdit,
  warm~ : Bool,
  resize~ : Bool = false,
  next~ : Double = 18.0,
  wrapper_style~ : @layout.BoxStyle = @layout.block_style(),
  inner_style~ : @layout.BoxStyle = @layout.flex_column(),
) -> Array[@layout.LayoutFrame] raise {
  let rt = @delta.Runtime::new()
  let e = @layout.LayoutEngine::new(rt)
  let m : FontFixture = { baseline: if warm { 10.0 } else { next }, calls: 0, }
  let root = e.create_node(
    style=outer.with_align_items(@layout.AlignItems::Baseline),
  )
  let wrapper = e.create_node(style=clipped_box(style=wrapper_style))
  let inner = e.create_node(style=clipped_box(style=inner_style))
  let text = if !warm && edit == Clear {
    e.create_node(style=clipped_box())
  } else {
    e.create_text_node(
      if !warm && edit == Change {
        "y"
      } else {
        "x"
      },
      style=clipped_box(),
    )
  }
  let peer = e.create_text_node("peer", style=clipped_box())
  assert_true(e.set_children(root, [wrapper, peer]))
  assert_true(e.append_child(wrapper, inner))
  assert_true(e.append_child(inner, text))
  let nodes = [root, wrapper, inner, text, peer]
  ignore(
    e.compute(
      root,
      if warm && resize {
        280.0
      } else {
        300.0
      },
      500.0,
      m,
      scale_factor=1.25,
    ),
  )
  if warm {
    assert_true(e.is_relayout_boundary(inner) && e.is_relayout_boundary(text))
    let previous = nodes.map(id => e.committed_frame(id).unwrap())
    let calls = m.calls
    m.baseline = next
    match edit {
      Refresh => assert_true(e.invalidate_text_measurement(text))
      Change => assert_true(e.set_text(text, "y"))
      Clear => assert_true(e.clear_text(text))
    }
    let result = e.compute(root, 300.0, 500.0, m, scale_factor=1.25)
    assert_eq(m.calls - calls, if edit == Clear { 0 } else { 1 })
    for i, id in nodes {
      let frame = e.committed_frame(id).unwrap()
      let patches = result.patches.filter(p => p.node_id() == id)
      if frame != previous[i] {
        assert_eq(patches, [
          @layout.LayoutPatch::Upsert(node_id=id, user_tag=0UL, frame~),
        ])
      } else {
        assert_eq(patches, [])
      }
    }
    assert_eq(
      e.compute(root, 300.0, 500.0, m, scale_factor=1.25).stats,
      @layout.SolverStats::zero(),
    )
  }
  let frames = nodes.map(id => e.committed_frame(id).unwrap())
  assert_true(e.remove_node(root))
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
  frames
}

///|
test "changed and cleared baselines cross nested boundaries to flex and grid peers in the same frame" {
  for
    outer in [
      @layout.flex_row(),
      @layout.grid_style(columns=[
        @layout.track_px(100.0),
        @layout.track_px(100.0),
      ]),
    ] {
    for edit in [Refresh, Change, Clear] {
      let cold = baseline_frames(outer, edit, warm=false, resize=false)
      assert_eq(
        cold[0].first_baseline(),
        if edit == Clear {
          Some(40.0)
        } else {
          Some(18.0)
        },
      )
      assert_true(cold[4].rect().y() > 0.0)
      for resize in [false, true] {
        assert_eq(baseline_frames(outer, edit, warm=true, resize~), cold)
      }
    }
  }
}

///|
test "nested flex, block and grid baseline changes in both directions match cold layout" {
  let boxes = [
    @layout.flex_column(),
    @layout.flex_row(),
    @layout.block_style(),
    @layout.grid_style(columns=[@layout.fr(1.0)]),
  ]
  for wrapper_style in boxes {
    for inner_style in boxes {
      for next in [6.0, 18.0] {
        let sample = fn(warm : Bool) raise {
          baseline_frames(
            @layout.flex_row(),
            Refresh,
            warm~,
            next~,
            wrapper_style~,
            inner_style~,
          )
        }
        assert_eq(sample(true), sample(false))
      }
    }
  }
}

///|
test "two changed text boundaries share a parent solve and stop at its stable exported baseline" {
  let rt = @delta.Runtime::new()
  let e = @layout.LayoutEngine::new(rt)
  let m : FontFixture = { baseline: 10.0, calls: 0, }
  let root = e.create_node(style=@layout.flex_column())
  let panel = e.create_node(
    style=@layout.flex_column()
      .with_size(@layout.px(100.0), @layout.px(120.0))
      .with_overflow(@layout.OverflowAxes::both(@layout.Overflow::Hidden)),
  )
  let first = e.create_text_node("peer", style=clipped_box())
  let a = e.create_text_node("a", style=clipped_box())
  let b = e.create_text_node("b", style=clipped_box())
  assert_true(e.set_children(panel, [first, a, b]))
  assert_true(e.append_child(root, panel))
  let run = fn() { e.compute(root, 300.0, 500.0, m) }
  ignore(run())
  m.baseline = 18.0
  assert_true(e.invalidate_text_measurement(a))
  assert_true(e.set_text(b, "new"))
  let result = run()
  assert_eq(result.stats.text_measure_calls, 2)
  assert_eq(result.stats.visited_nodes, 3)
  assert_eq(result.stats.emitted_upserts, 2)
  for node in [a, b] {
    assert_eq(e.committed_frame(node).unwrap().first_baseline(), Some(18.0))
  }
  for node in [first, panel, root] {
    assert_eq(e.committed_frame(node).unwrap().first_baseline(), Some(14.0))
  }
  assert_eq(run().stats, @layout.SolverStats::zero())

  // The sibling edit also schedules panel, which solves first before the
  // deeper candidate's own turn. Its final baseline must still reach root.
  m.baseline = 20.0
  assert_true(e.set_text(first, "new first"))
  assert_true(e.set_user_tag(first, 77UL))
  assert_true(e.set_style(b, clipped_box().with_height(@layout.px(36.0))))
  let mixed = run()
  assert_eq(mixed.stats.text_measure_calls, 1)
  for node in [first, panel, root] {
    assert_eq(e.committed_frame(node).unwrap().first_baseline(), Some(20.0))
    assert_eq(mixed.patches.filter(p => p.node_id() == node).length(), 1)
  }
  assert_true(
    mixed.patches.any(p => p.node_id() == first && p.user_tag() == 77UL),
  )
  assert_eq(run().stats, @layout.SolverStats::zero())
  assert_true(e.remove_node(root))
  assert_true(e.diagnostics().is_clean() && rt.diagnostics().is_clean())
}
