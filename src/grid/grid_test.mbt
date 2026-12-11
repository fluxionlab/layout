///|
fn assert_near(
  actual : Double,
  expected : Double,
  eps? : Double = 1.0e-6,
) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  if diff > eps {
    fail("expected \{expected}, got \{actual} (diff=\{diff})")
  }
}

///|
fn assert_rect_near(
  frame : @geom.LayoutFrame?,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit raise {
  match frame {
    Some(f) => {
      let r = f.rect()
      assert_near(r.x(), x)
      assert_near(r.y(), y)
      assert_near(r.width(), w)
      assert_near(r.height(), h)
    }
    None => fail("expected committed LayoutFrame, got None")
  }
}

///|
test "M-01 E2E: fixed Px tracks with gap, padding, and border via LayoutTree::compute_incremental" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_border(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(2.0)),
      )
      .with_gap(
        @style.LengthPercentage::px(8.0),
        @style.LengthPercentage::px(12.0),
      )
      .with_grid_template_columns([
        @style.GridTrackSize::px(100.0),
        @style.GridTrackSize::px(150.0),
      ])
      .with_grid_template_rows([
        @style.GridTrackSize::px(40.0),
        @style.GridTrackSize::px(60.0),
      ]),
  )
  let c0 = tree.create_node()
  let c1 = tree.create_node()
  let c2 = tree.create_node()
  let c3 = tree.create_node()
  assert_true(tree.set_children(root, [c0, c1, c2, c3]))

  let res = tree.compute_incremental(
    root,
    @style.AvailableSpace::definite(500.0),
    @style.AvailableSpace::definite(500.0),
    solver,
    measurer,
  )
  assert_eq(res.stats.emitted_upserts, 5)

  // Outer size = tracks + gaps + padding(20) + border(4)
  // width = 100 + 12 + 150 + 24 = 286, height = 40 + 8 + 60 + 24 = 132
  assert_rect_near(tree.committed_frame(root), 0.0, 0.0, 286.0, 132.0)
  // Content origin = (12, 12)
  assert_rect_near(tree.committed_frame(c0), 12.0, 12.0, 100.0, 40.0)
  assert_rect_near(tree.committed_frame(c1), 124.0, 12.0, 150.0, 40.0)
  assert_rect_near(tree.committed_frame(c2), 12.0, 60.0, 100.0, 60.0)
  assert_rect_near(tree.committed_frame(c3), 124.0, 60.0, 150.0, 60.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-01 E2E: Percent, Fr, Repeat, and Auto tracks with spanning item" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // width=400px, col_gap=10px:
  // Col 0 = Percent(0.25) = 100px
  // Remaining after col0 + 2*gap(20) = 280px split across [1fr, 3fr] -> 70px, 210px
  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(400.0), @style.Dimension::px(210.0))
      .with_gap(
        @style.LengthPercentage::px(10.0),
        @style.LengthPercentage::px(10.0),
      )
      .with_grid_template_columns([
        @style.GridTrackSize::percent(0.25),
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(3.0),
      ])
      .with_grid_template_rows([
        @style.GridTrackSize::auto(),
        @style.GridTrackSize::fr(1.0),
      ]),
  )
  let header = tree.create_node(
    style=@style.BoxStyle::default()
      .with_height(@style.Dimension::px(50.0))
      .with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(1),
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::index(-1),
        ),
      ),
  )
  let left = tree.create_node()
  let mid = tree.create_node()
  let right = tree.create_node()
  assert_true(tree.set_children(root, [header, left, mid, right]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(210.0),
      solver,
      measurer,
    ),
  )

  assert_rect_near(tree.committed_frame(root), 0.0, 0.0, 400.0, 210.0)
  assert_rect_near(tree.committed_frame(header), 0.0, 0.0, 400.0, 50.0)
  assert_rect_near(tree.committed_frame(left), 0.0, 60.0, 100.0, 150.0)
  assert_rect_near(tree.committed_frame(mid), 110.0, 60.0, 70.0, 150.0)
  assert_rect_near(tree.committed_frame(right), 190.0, 60.0, 210.0, 150.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-01 E2E: negative out-of-bounds (-5) implicit cyclic tracks shift explicit grid coordinates" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_template_columns([
        @style.GridTrackSize::px(100.0),
        @style.GridTrackSize::px(100.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(40.0)])
      .with_grid_auto_columns([
        @style.GridTrackSize::px(20.0),
        @style.GridTrackSize::px(30.0),
      ])
      .with_grid_auto_rows([@style.GridTrackSize::px(15.0)]),
  )
  let neg_item = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(-3),
        @style.GridLine::index(-5),
      ),
    ),
  )
  let exp_item = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(1),
        @style.GridLine::index(1),
      ),
    ),
  )
  assert_true(tree.set_children(root, [neg_item, exp_item]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(500.0),
      @style.AvailableSpace::definite(500.0),
      solver,
      measurer,
    ),
  )

  assert_rect_near(tree.committed_frame(root), 0.0, 0.0, 250.0, 55.0)
  assert_rect_near(tree.committed_frame(neg_item), 0.0, 0.0, 20.0, 15.0)
  assert_rect_near(tree.committed_frame(exp_item), 50.0, 15.0, 100.0, 40.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-01 E2E: RowDense, order sorting, and Display::None live toggle" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_auto_flow(@style.GridAutoFlow::RowDense)
      .with_grid_template_columns([
        @style.GridTrackSize::repeat(3, [@style.GridTrackSize::px(50.0)]),
      ])
      .with_grid_auto_rows([@style.GridTrackSize::px(30.0)]),
  )
  let blocker = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(1),
        @style.GridLine::index(2),
      ),
    ),
  )
  let span2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_order(1)
      .with_grid_placement(
        @style.GridPlacement::new(column_start=@style.GridLine::span(2)),
      ),
  )
  let small_a = tree.create_node(
    style=@style.BoxStyle::default().with_order(2),
  )
  let small_b = tree.create_node(
    style=@style.BoxStyle::default().with_order(3),
  )
  let hidden = tree.create_node(
    style=@style.BoxStyle::default().with_display(@style.Display::None),
  )
  assert_true(tree.set_children(root, [blocker, small_b, hidden, span2, small_a]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )

  assert_rect_near(tree.committed_frame(blocker), 50.0, 0.0, 50.0, 30.0)
  assert_rect_near(tree.committed_frame(span2), 0.0, 30.0, 100.0, 30.0)
  assert_rect_near(tree.committed_frame(small_a), 0.0, 0.0, 50.0, 30.0)
  assert_rect_near(tree.committed_frame(small_b), 100.0, 0.0, 50.0, 30.0)
  assert_true(tree.committed_frame(hidden) is None)

  // Hide blocker dynamically -> emits Remove patch and span2 moves into (0, 0..2)
  assert_true(
    tree.set_style(
      blocker,
      @style.BoxStyle::default().with_display(@style.Display::None),
    ),
  )
  let res2 = tree.compute_incremental(
    root,
    @style.AvailableSpace::definite(300.0),
    @style.AvailableSpace::definite(300.0),
    solver,
    measurer,
  )
  assert_eq(res2.stats.emitted_removes, 1)
  assert_true(tree.committed_frame(blocker) is None)
  assert_rect_near(tree.committed_frame(span2), 0.0, 0.0, 100.0, 30.0)
  assert_rect_near(tree.committed_frame(small_a), 100.0, 0.0, 50.0, 30.0)
  assert_rect_near(tree.committed_frame(small_b), 0.0, 30.0, 50.0, 30.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
/// Wrapper solver exercising `compute_grid_layout` directly with a `ComputeSize`
/// probe pass before `PerformLayout` to verify `ComputeSize` never pollutes
/// committed frames or edges (REQ-01, REQ-06).
priv struct ProbeThenGridSolver {
  probe_calls : Ref[Int32]
}

///|
impl @tree.ChildSolver for ProbeThenGridSolver with fn compute_container(
  self,
  ctx,
  node_id,
  input,
) {
  let style = ctx.style(node_id).unwrap_or(@style.BoxStyle::default())
  if style.display() == @style.Display::Grid {
    if input.run_mode() == @tree.RunMode::PerformLayout {
      self.probe_calls.val = self.probe_calls.val + 1
      let probe_in = @tree.LayoutInput::new(
        run_mode=@tree.RunMode::ComputeSize,
        sizing_mode=@tree.SizingMode::InherentSize,
        known_width=Some(999.0),
        known_height=Some(888.0),
        parent_width=Some(999.0),
        parent_height=Some(888.0),
        available_width=@style.AvailableSpace::definite(999.0),
        available_height=@style.AvailableSpace::definite(888.0),
      )
      ignore(@grid.compute_grid_layout(ctx, node_id, probe_in))
    }
    @grid.compute_grid_layout(ctx, node_id, input)
  } else {
    @grid.GridSolver::new().compute_container(ctx, node_id, input)
  }
}

///|
test "M-01 E2E: direct compute_grid_layout ComputeSize probe does not pollute PerformLayout committed state" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let wrapper : ProbeThenGridSolver = { probe_calls: Ref(0) }
  let measurer = @text.VirtualTextMeasurer::new()

  let outer = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_grid_template_columns([
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(1.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::fr(1.0)]),
  )
  let child_a = tree.create_node()
  let child_b = tree.create_node()
  assert_true(tree.set_children(outer, [child_a, child_b]))

  ignore(
    tree.compute_incremental(
      outer,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(100.0),
      wrapper,
      measurer,
    ),
  )

  assert_eq(wrapper.probe_calls.val, 1)
  assert_rect_near(tree.committed_frame(outer), 0.0, 0.0, 200.0, 100.0)
  assert_rect_near(tree.committed_frame(child_a), 0.0, 0.0, 100.0, 100.0)
  assert_rect_near(tree.committed_frame(child_b), 100.0, 0.0, 100.0, 100.0)

  assert_true(tree.remove_node(outer))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-01 E2E: nested Grid inside Grid and non-Grid leaf/block compatibility (D-01)" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_gap(
        @style.LengthPercentage::px(10.0),
        @style.LengthPercentage::px(10.0),
      )
      .with_grid_template_columns([
        @style.GridTrackSize::auto(),
        @style.GridTrackSize::auto(),
      ])
      .with_grid_template_rows([@style.GridTrackSize::auto()]),
  )
  let inner_grid = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_template_columns([
        @style.GridTrackSize::px(40.0),
        @style.GridTrackSize::px(50.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(30.0)]),
  )
  let g0 = tree.create_node()
  let g1 = tree.create_node()
  assert_true(tree.set_children(inner_grid, [g0, g1]))

  let block_box = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Block)
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
      ),
  )
  let leaf1 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(60.0),
      @style.Dimension::px(20.0),
    ),
  )
  let leaf2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
      )
      .with_width(@style.Dimension::px(70.0))
      .with_aspect_ratio(Some(2.0)),
  )
  assert_true(tree.set_children(block_box, [leaf1, leaf2]))
  assert_true(tree.set_children(root, [inner_grid, block_box]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )

  // leaf2 (ContentBox, padding 5 all around, content w=70, aspect_ratio=2 -> content h=35):
  // outer w = 70 + 10 = 80, outer h = 35 + 10 = 45
  // block_box: width = 80 + 10 = 90, height = 20 + 45 + 10 = 75
  // root: width = 90 + 10 + 90 = 190, height = 75
  assert_rect_near(tree.committed_frame(root), 0.0, 0.0, 190.0, 75.0)
  assert_rect_near(tree.committed_frame(inner_grid), 0.0, 0.0, 90.0, 75.0)
  assert_rect_near(tree.committed_frame(block_box), 100.0, 0.0, 90.0, 75.0)
  assert_rect_near(tree.committed_frame(leaf1), 5.0, 5.0, 60.0, 20.0)
  assert_rect_near(tree.committed_frame(leaf2), 5.0, 25.0, 80.0, 45.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-01 E2E: ColumnDense, span > explicit_cols, empty template, and Absolute child non-interference" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_auto_flow(@style.GridAutoFlow::ColumnDense)
      .with_grid_template_rows([
        @style.GridTrackSize::px(30.0),
        @style.GridTrackSize::px(40.0),
      ])
      .with_grid_auto_columns([@style.GridTrackSize::px(50.0)]),
  )
  let blocker = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(1),
        @style.GridLine::index(1),
      ),
    ),
  )
  let tall = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::new(row_start=@style.GridLine::span(2)),
    ),
  )
  let filler = tree.create_node()
  let abs_child = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(12.0), @style.Dimension::px(12.0))
      .with_grid_placement(
        @style.GridPlacement::row_col(
          @style.GridLine::index(10),
          @style.GridLine::index(10),
        ),
      ),
  )
  assert_true(tree.set_children(root, [blocker, tall, filler, abs_child]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(200.0),
      solver,
      measurer,
    ),
  )

  assert_rect_near(tree.committed_frame(root), 0.0, 0.0, 100.0, 70.0)
  assert_rect_near(tree.committed_frame(blocker), 0.0, 0.0, 50.0, 30.0)
  assert_rect_near(tree.committed_frame(tall), 50.0, 0.0, 50.0, 70.0)
  assert_rect_near(tree.committed_frame(filler), 0.0, 30.0, 50.0, 40.0)

  // Empty explicit template + span > explicit_cols
  let root2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_auto_columns([
        @style.GridTrackSize::px(25.0),
        @style.GridTrackSize::px(35.0),
      ])
      .with_grid_auto_rows([@style.GridTrackSize::px(20.0)]),
  )
  let wide = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::new(column_start=@style.GridLine::span(3)),
    ),
  )
  let next_cell = tree.create_node()
  assert_true(tree.set_children(root2, [wide, next_cell]))

  ignore(
    tree.compute_incremental(
      root2,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(200.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(root2), 0.0, 0.0, 85.0, 40.0)
  assert_rect_near(tree.committed_frame(wide), 0.0, 0.0, 85.0, 20.0)
  assert_rect_near(tree.committed_frame(next_cell), 0.0, 20.0, 25.0, 20.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.remove_node(root2))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}
