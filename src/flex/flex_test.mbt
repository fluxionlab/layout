///|
fn assert_approx(
  actual : Double,
  expected : Double,
  tol~ : Double = 1.0e-5,
) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  assert_true(diff <= tol)
}

///|
fn assert_rect(
  frame : @geom.LayoutFrame?,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit raise {
  match frame {
    Some(f) => {
      let r = f.rect()
      assert_approx(r.x(), x)
      assert_approx(r.y(), y)
      assert_approx(r.width(), w)
      assert_approx(r.height(), h)
    }
    None => fail("expected committed LayoutFrame")
  }
}

///|
fn assert_triple_clean(
  tree : @tree.LayoutTree,
  rt : @delta.Runtime,
  measurer : @text.VirtualTextMeasurer,
) -> Unit raise {
  ignore(tree.release_retired_shaped_texts(measurer))
  measurer.assert_clean()
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "M-01 REQ-02: all 4 FlexDirections, padding/border/margin percentages, negative margins, and set_node_edges" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // Container: 240x140 (BorderBox), padding = 5% of 400 = 20 on top/bottom/left/right?
  // Put root inside viewport AvailableSpace::definite(400) so parent_width = 400.
  // padding = 5% (20px), border = 2.5% (10px) => h_inset = 60, v_inset = 60 => inner = 180 x 80
  let pad_edges = @style.LengthPercentageEdges::uniform(
    @style.LengthPercentage::percent(0.05),
  )
  let brd_edges = @style.LengthPercentageEdges::uniform(
    @style.LengthPercentage::percent(0.025),
  )

  let c_style_base = @style.BoxStyle::default()
    .with_width(@style.Dimension::px(240.0))
    .with_height(@style.Dimension::px(140.0))
    .with_padding(pad_edges)
    .with_border(brd_edges)
    .with_align_items(@style.AlignItems::FlexStart)

  // Child A: 40x20, margin: left=10% (18), right=-4, top=5, bottom=0
  // Child B: 60x30, margin: left=6, right=10, top=0, bottom=0
  let style_a = @style.BoxStyle::default()
    .with_width(@style.Dimension::px(40.0))
    .with_height(@style.Dimension::px(20.0))
    .with_margin(
      @style.DimensionEdges::new(
        @style.Dimension::px(5.0),
        @style.Dimension::px(-4.0),
        @style.Dimension::zero(),
        @style.Dimension::percent(0.1),
      ),
    )
  let style_b = @style.BoxStyle::default()
    .with_width(@style.Dimension::px(60.0))
    .with_height(@style.Dimension::px(30.0))
    .with_margin(
      @style.DimensionEdges::new(
        @style.Dimension::zero(),
        @style.Dimension::px(10.0),
        @style.Dimension::zero(),
        @style.Dimension::px(6.0),
      ),
    )

  let root = tree.create_node(style=c_style_base)
  let a = tree.create_node(style=style_a)
  let b = tree.create_node(style=style_b)
  assert_true(tree.append_child(root, a))
  assert_true(tree.append_child(root, b))

  // 1. Row: content origin = (30, 30), inner = 180 x 80
  // A: x = 30 + 18 = 48, y = 30 + 5 = 35, w = 40, h = 20
  // B: cursor after A = 18 + 40 + (-4) = 54 => x = 30 + 54 + 6 = 90, y = 30, w = 60, h = 30
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(400.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(root), 0.0, 0.0, 240.0, 140.0)
  match tree.committed_frame(root) {
    Some(f) => {
      assert_eq(f.padding(), @geom.Edges::uniform(20.0))
      assert_eq(f.border(), @geom.Edges::uniform(10.0))
    }
    None => fail("missing root frame")
  }
  assert_rect(tree.committed_frame(a), 48.0, 35.0, 40.0, 20.0)
  assert_rect(tree.committed_frame(b), 90.0, 30.0, 60.0, 30.0)

  // 2. RowReverse: content x = [30, 210]
  // A: margin_main_start = right = -4, margin_main_end = left = 18
  // A right edge = 210 - (-4) = 214 => A.x = 214 - 40 = 174
  // Cursor after A = -4 + 40 + 18 = 54
  // B: margin_main_start = right = 10 => B right edge = 210 - (54 + 10) = 146 => B.x = 146 - 60 = 86
  assert_true(
    tree.set_style(
      root,
      c_style_base.with_flex_direction(@style.FlexDirection::RowReverse),
    ),
  )
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(400.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(a), 174.0, 35.0, 40.0, 20.0)
  assert_rect(tree.committed_frame(b), 86.0, 30.0, 60.0, 30.0)

  // 3. Column: content y = [30, 110]
  // A: y = 30 + 5 = 35, x = 30 + 18 = 48
  // B: cursor after A = 5 + 20 + 0 = 25 => y = 30 + 25 = 55, x = 30 + 6 = 36
  assert_true(
    tree.set_style(
      root,
      c_style_base.with_flex_direction(@style.FlexDirection::Column),
    ),
  )
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(400.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(a), 48.0, 35.0, 40.0, 20.0)
  assert_rect(tree.committed_frame(b), 36.0, 55.0, 60.0, 30.0)

  // 4. ColumnReverse: content y = [30, 110]
  // A: margin_main_start = bottom = 0, margin_main_end = top = 5
  // A bottom edge = 110 - 0 = 110 => A.y = 90
  // Cursor after A = 0 + 20 + 5 = 25
  // B: margin_main_start = bottom = 0 => B bottom = 110 - 25 = 85 => B.y = 55
  assert_true(
    tree.set_style(
      root,
      c_style_base.with_flex_direction(@style.FlexDirection::ColumnReverse),
    ),
  )
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(400.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(a), 48.0, 90.0, 40.0, 20.0)
  assert_rect(tree.committed_frame(b), 36.0, 55.0, 60.0, 30.0)

  assert_true(tree.remove_node(root))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 REQ-02: BoxSizing ContentBox vs BorderBox, flex_basis BoxSizing (N-03), and min > max" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(400.0))
      .with_height(@style.Dimension::px(100.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  // ContentBox child: width=50, height=30, padding=10, border=5 => outer = 80 x 60
  let c1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_width(@style.Dimension::px(50.0))
      .with_height(@style.Dimension::px(30.0))
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_border(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
      ),
  )
  // BorderBox child: width=50, height=30, padding=10, border=5 => outer = 50 x 30
  let c2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_box_sizing(@style.BoxSizing::BorderBox)
      .with_width(@style.Dimension::px(50.0))
      .with_height(@style.Dimension::px(30.0))
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_border(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
      ),
  )
  // ContentBox flex_basis=40 with padding=5 => outer flex_base = 50 (N-03)
  let c3 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_flex_basis(@style.Dimension::px(40.0))
      .with_height(@style.Dimension::px(20.0))
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
      ),
  )
  // min_width (70) > max_width (30) => min wins => width = 70
  let c4 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(50.0))
      .with_min_width(@style.Dimension::px(70.0))
      .with_max_width(@style.Dimension::px(30.0))
      .with_height(@style.Dimension::px(20.0)),
  )
  assert_true(tree.set_children(root, [c1, c2, c3, c4]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(200.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(c1), 0.0, 0.0, 80.0, 60.0)
  assert_rect(tree.committed_frame(c2), 80.0, 0.0, 50.0, 30.0)
  assert_rect(tree.committed_frame(c3), 130.0, 0.0, 50.0, 30.0)
  assert_rect(tree.committed_frame(c4), 180.0, 0.0, 70.0, 20.0)

  assert_true(tree.remove_node(root))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 REQ-02: aspect_ratio cross-axis derivation (BorderBox, ContentBox, single-line stretch N-03, transferred min/max)" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // Row container with FlexStart so items don't stretch unless tested separately
  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(600.0))
      .with_height(@style.Dimension::px(200.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  // 1. BorderBox: width=100, height=Auto, aspect_ratio=2.0 => 100 x 50
  let a = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(100.0))
      .with_aspect_ratio(Some(2.0)),
  )
  // 2. ContentBox: width=100 (padding 10 => outer_w = 120), height=Auto, aspect_ratio=2.0
  //    content_h = 100 / 2.0 = 50 => outer_h = 50 + 20 = 70
  let b = tree.create_node(
    style=@style.BoxStyle::default()
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_width(@style.Dimension::px(100.0))
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_aspect_ratio(Some(2.0)),
  )
  // 3. Definite height -> derived flex_base_size width (W3C §9.2.3 Step B):
  //    BorderBox height=40, aspect_ratio=2.5 => width=100, height=40
  let c = tree.create_node(
    style=@style.BoxStyle::default()
      .with_height(@style.Dimension::px(40.0))
      .with_aspect_ratio(Some(2.5)),
  )
  // 4. Both definite width=60 & height=50 + aspect_ratio=4.0 => aspect_ratio ignored (60 x 50)
  let d = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(60.0))
      .with_height(@style.Dimension::px(50.0))
      .with_aspect_ratio(Some(4.0)),
  )
  // 5. Indefinite both + min_height=30 + aspect_ratio=2.0 => transferred min_width=60 => 60 x 30
  let e = tree.create_node(
    style=@style.BoxStyle::default()
      .with_min_height(@style.Dimension::px(30.0))
      .with_aspect_ratio(Some(2.0)),
  )
  assert_true(tree.set_children(root, [a, b, c, d, e]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(600.0),
      @style.AvailableSpace::definite(200.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(a), 0.0, 0.0, 100.0, 50.0)
  assert_rect(tree.committed_frame(b), 100.0, 0.0, 120.0, 70.0)
  assert_rect(tree.committed_frame(c), 220.0, 0.0, 100.0, 40.0)
  assert_rect(tree.committed_frame(d), 320.0, 0.0, 60.0, 50.0)
  assert_rect(tree.committed_frame(e), 380.0, 0.0, 60.0, 30.0)

  // 6. Single-line definite cross stretch + aspect_ratio (N-03 / W3C §9.8):
  //    Row(height=80, align_items=Stretch) -> child(width=Auto, height=Auto, aspect_ratio=1.5)
  //    stretched cross height = 80 => derived width = 80 * 1.5 = 120 => 120 x 80
  let stretch_row = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(300.0))
      .with_height(@style.Dimension::px(80.0))
      .with_align_items(@style.AlignItems::Stretch),
  )
  let s_child = tree.create_node(
    style=@style.BoxStyle::default().with_aspect_ratio(Some(1.5)),
  )
  assert_true(tree.append_child(stretch_row, s_child))
  ignore(
    tree.compute_incremental(
      stretch_row,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(80.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(s_child), 0.0, 0.0, 120.0, 80.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.remove_node(stretch_row))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 REQ-02: stable order sorting, Display::None filtering, and Position::Absolute out-of-flow separation" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(300.0))
      .with_height(@style.Dimension::px(100.0))
      .with_column_gap(@style.LengthPercentage::px(10.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let n0 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(30.0))
      .with_height(@style.Dimension::px(20.0))
      .with_order(2),
  )
  let n1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(40.0))
      .with_height(@style.Dimension::px(20.0))
      .with_order(-1),
  )
  let hidden = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::None)
      .with_width(@style.Dimension::px(99.0))
      .with_height(@style.Dimension::px(99.0)),
  )
  let abs_node = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_width(@style.Dimension::px(25.0))
      .with_height(@style.Dimension::px(25.0)),
  )
  let n2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(50.0))
      .with_height(@style.Dimension::px(20.0))
      .with_order(2),
  )
  let n3 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(20.0))
      .with_height(@style.Dimension::px(20.0))
      .with_order(-1),
  )
  assert_true(tree.set_children(root, [n0, n1, hidden, abs_node, n2, n3]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  // Expected sorted in-flow order: [n1 (order=-1, dom=1), n3 (order=-1, dom=5), n0 (order=2, dom=0), n2 (order=2, dom=4)]
  // Gaps only between the 4 in-flow items (hidden & abs_node take 0 space and 0 gap):
  // n1: x=0, w=40
  // n3: x=50, w=20
  // n0: x=80, w=30
  // n2: x=120, w=50
  assert_rect(tree.committed_frame(n1), 0.0, 0.0, 40.0, 20.0)
  assert_rect(tree.committed_frame(n3), 50.0, 0.0, 20.0, 20.0)
  assert_rect(tree.committed_frame(n0), 80.0, 0.0, 30.0, 20.0)
  assert_rect(tree.committed_frame(n2), 120.0, 0.0, 50.0, 20.0)
  assert_eq(tree.committed_frame(hidden), None)
  assert_true(tree.committed_frame(abs_node) is Some(_))

  assert_true(tree.remove_node(root))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 REQ-03: NoWrap/Wrap/WrapReverse with gaps, B-02 auto+max_width wrap, and multi-line indefinite flex_grow" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // 1. Wrap with column_gap=10, row_gap=15 in 150px width:
  // Items: [60x20, 60x30, 60x25]
  // Line 0: item0 (60) + gap (10) + item1 (60) = 130 <= 150 (height = 30)
  // Line 1: item2 (60) (height = 25), starts at y = 30 + 15 = 45
  let wrap_root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(150.0))
      .with_flex_wrap(@style.FlexWrap::Wrap)
      .with_gap(
        @style.LengthPercentage::px(15.0),
        @style.LengthPercentage::px(10.0),
      )
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let w0 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(60.0),
      @style.Dimension::px(20.0),
    ),
  )
  let w1 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(60.0),
      @style.Dimension::px(30.0),
    ),
  )
  let w2 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(60.0),
      @style.Dimension::px(25.0),
    ),
  )
  assert_true(tree.set_children(wrap_root, [w0, w1, w2]))

  ignore(
    tree.compute_incremental(
      wrap_root,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(wrap_root), 0.0, 0.0, 150.0, 70.0)
  assert_rect(tree.committed_frame(w0), 0.0, 0.0, 60.0, 20.0)
  assert_rect(tree.committed_frame(w1), 70.0, 0.0, 60.0, 30.0)
  assert_rect(tree.committed_frame(w2), 0.0, 45.0, 60.0, 25.0)

  // 2. WrapReverse flips cross axis: total height=70
  // Line 0 (height 30) at bottom: y in [40, 70]; FlexStart is bottom edge => w0.y = 70-20 = 50, w1.y = 70-30 = 40
  // Line 1 (height 25) at top: y in [0, 25]; FlexStart is bottom edge => w2.y = 25-25 = 0
  assert_true(
    tree.set_style(
      wrap_root,
      tree
      .style(wrap_root)
      .unwrap()
      .with_flex_wrap(@style.FlexWrap::WrapReverse),
    ),
  )
  ignore(
    tree.compute_incremental(
      wrap_root,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(wrap_root), 0.0, 0.0, 150.0, 70.0)
  assert_rect(tree.committed_frame(w0), 0.0, 50.0, 60.0, 20.0)
  assert_rect(tree.committed_frame(w1), 70.0, 40.0, 60.0, 30.0)
  assert_rect(tree.committed_frame(w2), 0.0, 0.0, 60.0, 25.0)

  // 3. B-02 regression: width=Auto + max_width=Px(200) + flex_wrap=Wrap under MaxContent
  // Items: [120 (grow=1), 120, 60] =>
  // Line 0: [120] (120 <= 200; next 120+120=240 > 200 => break)
  // Line 1: [120, 60] (180 <= 200)
  // max_line_hypothetical_main = max(120, 180) = 180 => target_main = 180!
  // Line 0 item0 (flex_grow=1) grows from 120 to 180 to align with Line 1!
  let auto_wrap = tree.create_node(
    style=@style.BoxStyle::default()
      .with_max_width(@style.Dimension::px(200.0))
      .with_flex_wrap(@style.FlexWrap::Wrap)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let a0 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(120.0), @style.Dimension::px(20.0))
      .with_flex_grow(1.0),
  )
  let a1 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(120.0),
      @style.Dimension::px(20.0),
    ),
  )
  let a2 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(60.0),
      @style.Dimension::px(20.0),
    ),
  )
  assert_true(tree.set_children(auto_wrap, [a0, a1, a2]))
  ignore(
    tree.compute_incremental(
      auto_wrap,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(auto_wrap), 0.0, 0.0, 180.0, 40.0)
  assert_rect(tree.committed_frame(a0), 0.0, 0.0, 180.0, 20.0)
  assert_rect(tree.committed_frame(a1), 0.0, 20.0, 120.0, 20.0)
  assert_rect(tree.committed_frame(a2), 120.0, 20.0, 60.0, 20.0)

  assert_true(tree.remove_node(wrap_root))
  assert_true(tree.remove_node(auto_wrap))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 REQ-04: end-to-end W3C §9.7 flex_grow, weighted flex_shrink freeze loop, and sum_factors < 1.0" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // 1. Weighted flex_shrink with cascading min_width freeze:
  // Container 200px:
  // i0: width=100, flex_shrink=1, min_width=90
  // i1: width=200, flex_shrink=2, min_width=0
  // free = -100, scaled weights = 100 vs 400 (1:4)
  // iter 1: i0 = 100 - 20 = 80 -> clamped to 90 (+10 viol), i1 = 200 - 80 = 120 => freeze i0 at 90
  // iter 2: remaining = 200 - (90 + 200) = -90 => i1 = 200 - 90 = 110
  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_height(@style.Dimension::px(50.0)),
  )
  let i0 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(100.0))
      .with_min_width(@style.Dimension::px(90.0))
      .with_flex_shrink(1.0),
  )
  let i1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_min_width(@style.Dimension::zero())
      .with_flex_shrink(2.0),
  )
  assert_true(tree.set_children(root, [i0, i1]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(50.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(i0), 0.0, 0.0, 90.0, 50.0)
  assert_rect(tree.committed_frame(i1), 90.0, 0.0, 110.0, 50.0)

  // 2. Total flex_grow < 1.0 (0.2 + 0.3 = 0.5):
  // Container 300px, two 50px items => initial_free = 200 => scaled = 100 => [90, 110]
  assert_true(
    tree.set_style(
      root,
      @style.BoxStyle::default()
      .with_width(@style.Dimension::px(300.0))
      .with_height(@style.Dimension::px(50.0)),
    ),
  )
  assert_true(
    tree.set_style(
      i0,
      @style.BoxStyle::default()
      .with_width(@style.Dimension::px(50.0))
      .with_flex_grow(0.2),
    ),
  )
  assert_true(
    tree.set_style(
      i1,
      @style.BoxStyle::default()
      .with_width(@style.Dimension::px(50.0))
      .with_flex_grow(0.3),
    ),
  )
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(50.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(i0), 0.0, 0.0, 90.0, 50.0)
  assert_rect(tree.committed_frame(i1), 90.0, 0.0, 110.0, 50.0)

  assert_true(tree.remove_node(root))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 REQ-03 & REQ-07: §4.5 automatic min size (Visible vs Hidden/Scroll/Clip), lazy MinContent, and text wrapping cache hits" {
  let solver = @flex.FlexSolver::new()

  // With font_size=16, line_height=Px(20):
  // ASCII char width = 8px. "alpha beta gamma" = 16 chars * 8 = 128px single line;
  // longest word = "alpha"/"gamma" = 5 * 8 = 40px.
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  // Scenario A: Non-shrinking Row (width=200 > 128), min_width=Auto, overflow=Visible
  // Lazy MinContent MUST NOT fire => measure_calls == 1!
  let rt_a = @delta.Runtime::new()
  let tree_a = @tree.LayoutTree::new(rt_a)
  let measurer_a = @text.VirtualTextMeasurer::new()
  let root_a = tree_a.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(200.0)),
  )
  let txt_a = tree_a.create_text_node("alpha beta gamma", text_style=ts)
  assert_true(tree_a.append_child(root_a, txt_a))
  ignore(
    tree_a.compute_incremental(
      root_a,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer_a,
    ),
  )
  assert_rect(tree_a.committed_frame(txt_a), 0.0, 0.0, 128.0, 20.0)
  assert_rect(tree_a.committed_frame(root_a), 0.0, 0.0, 200.0, 20.0)
  assert_eq(measurer_a.measure_calls(), 1)
  assert_true(tree_a.remove_node(root_a))
  assert_triple_clean(tree_a, rt_a, measurer_a)

  // Scenario B1: Shrinking Row (width=60) with min_width=Px(0) -> text wraps to 3 lines ("alpha", "beta", "gamma"),
  // cross height expands to 60px!
  // Only 2 measurements: MaxContent (base) + Definite(60) (wrap height); PerformLayout is 100% cache hit!
  let rt_b1 = @delta.Runtime::new()
  let tree_b1 = @tree.LayoutTree::new(rt_b1)
  let measurer_b1 = @text.VirtualTextMeasurer::new()
  let root_b1 = tree_b1.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(60.0)),
  )
  let txt_b1 = tree_b1.create_text_node(
    "alpha beta gamma",
    text_style=ts,
    style=@style.BoxStyle::default().with_min_width(@style.Dimension::zero()),
  )
  assert_true(tree_b1.append_child(root_b1, txt_b1))
  ignore(
    tree_b1.compute_incremental(
      root_b1,
      @style.AvailableSpace::definite(60.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer_b1,
    ),
  )
  // At 60px: "alpha" (40) + " " + "beta" (32) = 80 > 60 => 3 lines * 20 = 60px height
  assert_rect(tree_b1.committed_frame(txt_b1), 0.0, 0.0, 60.0, 60.0)
  assert_rect(tree_b1.committed_frame(root_b1), 0.0, 0.0, 60.0, 60.0)
  assert_eq(measurer_b1.measure_calls(), 2)
  assert_true(tree_b1.remove_node(root_b1))
  assert_triple_clean(tree_b1, rt_b1, measurer_b1)

  // Scenario B2: §4.5 Overflow::Visible protects longest word (40px) when container is 24px wide!
  // 3 measurements: MaxContent (128) + lazy MinContent (40) + Definite(40) (wrap height = 60);
  // PerformLayout is 100% cache hit!
  let rt_b2 = @delta.Runtime::new()
  let tree_b2 = @tree.LayoutTree::new(rt_b2)
  let measurer_b2 = @text.VirtualTextMeasurer::new()
  let root_b2 = tree_b2.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(24.0)),
  )
  let txt_b2 = tree_b2.create_text_node("alpha beta gamma", text_style=ts)
  assert_true(tree_b2.append_child(root_b2, txt_b2))
  ignore(
    tree_b2.compute_incremental(
      root_b2,
      @style.AvailableSpace::definite(24.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer_b2,
    ),
  )
  assert_rect(tree_b2.committed_frame(txt_b2), 0.0, 0.0, 40.0, 60.0)
  assert_eq(measurer_b2.measure_calls(), 3)

  // Switch txt_b2 to Overflow::Hidden / Scroll / Clip => allowed to shrink to 24px (< 40px)
  for
    ov in [
      @style.Overflow::Hidden,
      @style.Overflow::Scroll,
      @style.Overflow::Clip,
    ] {
    assert_true(
      tree_b2.set_style(txt_b2, @style.BoxStyle::default().with_overflow_x(ov)),
    )
    ignore(
      tree_b2.compute_incremental(
        root_b2,
        @style.AvailableSpace::definite(24.0),
        @style.AvailableSpace::max_content(),
        solver,
        measurer_b2,
      ),
    )
    match tree_b2.committed_frame(txt_b2) {
      Some(f) => assert_approx(f.rect().width(), 24.0)
      None => fail("missing frame for non-visible overflow")
    }
  }

  assert_true(tree_b2.remove_node(root_b2))
  assert_triple_clean(tree_b2, rt_b2, measurer_b2)
}

///|
test "M-01 REQ-07 & D-08 (B-01): fixed-height Row text overflow, sibling stretch, and nested Row>Column>Text zero-redundant cache hits" {
  // 1. Fixed-height Row (height=30, align_items=FlexStart) where shrinking text
  //    wraps to height=60 (> container height=30): D-08 MaxContent available_height
  //    probe guarantees PerformLayout is a 100% MeasureCache hit (exact 2 calls).
  let rt1 = @delta.Runtime::new()
  let tree1 = @tree.LayoutTree::new(rt1)
  let solver = @flex.FlexSolver::new()
  let m1 = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  let row1 = tree1.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(60.0))
      .with_height(@style.Dimension::px(30.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let txt1 = tree1.create_text_node(
    "alpha beta gamma",
    text_style=ts,
    style=@style.BoxStyle::default().with_min_width(@style.Dimension::zero()),
  )
  assert_true(tree1.append_child(row1, txt1))
  ignore(
    tree1.compute_incremental(
      row1,
      @style.AvailableSpace::definite(60.0),
      @style.AvailableSpace::definite(30.0),
      solver,
      m1,
    ),
  )
  assert_rect(tree1.committed_frame(row1), 0.0, 0.0, 60.0, 30.0)
  assert_rect(tree1.committed_frame(txt1), 0.0, 0.0, 60.0, 60.0)
  assert_eq(m1.measure_calls(), 2)
  assert_true(tree1.remove_node(row1))
  assert_triple_clean(tree1, rt1, m1)

  // 2. Sibling-stretched Row (height=Auto, align_items=Stretch) where a tall sibling
  //    stretches the text node from 60px to 120px: PerformLayout(Definite(60), Definite(120))
  //    still 100% hits MeasureCache (exact 2 calls)!
  let rt2 = @delta.Runtime::new()
  let tree2 = @tree.LayoutTree::new(rt2)
  let m2 = @text.VirtualTextMeasurer::new()
  let row2 = tree2.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(100.0))
      .with_align_items(@style.AlignItems::Stretch),
  )
  let tall_sib = tree2.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(40.0))
      .with_height(@style.Dimension::px(120.0))
      .with_flex_shrink(0.0),
  )
  let txt2 = tree2.create_text_node(
    "alpha beta gamma",
    text_style=ts,
    style=@style.BoxStyle::default().with_min_width(@style.Dimension::zero()),
  )
  assert_true(tree2.set_children(row2, [tall_sib, txt2]))
  ignore(
    tree2.compute_incremental(
      row2,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::max_content(),
      solver,
      m2,
    ),
  )
  assert_rect(tree2.committed_frame(tall_sib), 0.0, 0.0, 40.0, 120.0)
  assert_rect(tree2.committed_frame(txt2), 40.0, 0.0, 60.0, 120.0)
  assert_eq(m2.measure_calls(), 2)
  assert_true(tree2.remove_node(row2))
  assert_triple_clean(tree2, rt2, m2)

  // 3. Nested Row > (Fixed Sibling + Shrinking Column > Text):
  //    Outer Row width=100, sibling=40 (shrink=0), inner Column shrinks to 60,
  //    nested Text wraps to 3 lines (height=60) and grows both Column & outer Row to height=60!
  let rt3 = @delta.Runtime::new()
  let tree3 = @tree.LayoutTree::new(rt3)
  let m3 = @text.VirtualTextMeasurer::new()
  let outer_row = tree3.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(100.0)),
  )
  let fixed_left = tree3.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(40.0))
      .with_height(@style.Dimension::px(20.0))
      .with_flex_shrink(0.0),
  )
  let inner_col = tree3.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_min_width(@style.Dimension::zero()),
  )
  let nested_txt = tree3.create_text_node(
    "alpha beta gamma",
    text_style=ts,
    style=@style.BoxStyle::default().with_min_width(@style.Dimension::zero()),
  )
  assert_true(tree3.append_child(inner_col, nested_txt))
  assert_true(tree3.set_children(outer_row, [fixed_left, inner_col]))

  let res1 = tree3.compute_incremental(
    outer_row,
    @style.AvailableSpace::definite(100.0),
    @style.AvailableSpace::max_content(),
    solver,
    m3,
  )
  assert_rect(tree3.committed_frame(outer_row), 0.0, 0.0, 100.0, 60.0)
  assert_rect(tree3.committed_frame(inner_col), 40.0, 0.0, 60.0, 60.0)
  assert_rect(tree3.committed_frame(nested_txt), 0.0, 0.0, 60.0, 60.0)
  assert_eq(m3.measure_calls(), 2)
  assert_eq(res1.stats.text_measure_calls, 2)

  // Second clean incremental pass must incur 0 text measurements and 0 patches
  let res2 = tree3.compute_incremental(
    outer_row,
    @style.AvailableSpace::definite(100.0),
    @style.AvailableSpace::max_content(),
    solver,
    m3,
  )
  assert_eq(m3.measure_calls(), 2)
  assert_eq(res2.stats.text_measure_calls, 0)
  assert_eq(res2.patches.length(), 0)

  assert_true(tree3.remove_node(outer_row))
  assert_triple_clean(tree3, rt3, m3)
}

///|
test "M-01 self-audit edge cases: min>max aspect transfer, unresolvable percent flex_basis, and flex_basis=0 §4.5 min floor" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  // 1. min_height (40) > max_height (20) with aspect_ratio=2.0 and indefinite width/height:
  //    min_height wins => transferred min/max width = 80 => final 80 x 40
  let r1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_height(@style.Dimension::px(100.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let ar_child = tree.create_node(
    style=@style.BoxStyle::default()
      .with_min_height(@style.Dimension::px(40.0))
      .with_max_height(@style.Dimension::px(20.0))
      .with_aspect_ratio(Some(2.0)),
  )
  assert_true(tree.append_child(r1, ar_child))
  ignore(
    tree.compute_incremental(
      r1,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(ar_child), 0.0, 0.0, 80.0, 40.0)

  // 2. Unresolvable Percent flex_basis in indefinite-width Row resolves as `content`
  //    rather than falling back to style.width:
  //    Text "alpha" has natural width 40px, style.width=120px, flex_basis=Percent(0.5)
  //    With container width=Auto, flex_basis is unresolvable => uses content width 40px!
  let r2 = tree.create_node(
    style=@style.BoxStyle::default().with_align_items(
      @style.AlignItems::FlexStart,
    ),
  )
  let pct_basis_txt = tree.create_text_node(
    "alpha",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(120.0))
      .with_flex_basis(@style.Dimension::percent(0.5)),
  )
  assert_true(tree.append_child(r2, pct_basis_txt))
  ignore(
    tree.compute_incremental(
      r2,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(pct_basis_txt), 0.0, 0.0, 40.0, 20.0)
  assert_rect(tree.committed_frame(r2), 0.0, 0.0, 40.0, 20.0)

  // 3. flex_basis=0 + flex_grow=1 + min_width=Auto + Overflow::Visible protects
  //    longest word (40px) in 60px container, giving sibling the remaining 20px!
  let r3 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(60.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let flex_txt = tree.create_text_node(
    "alpha beta",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_flex_basis(@style.Dimension::zero())
      .with_flex_grow(1.0),
  )
  let flex_box = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_basis(@style.Dimension::zero())
      .with_flex_grow(1.0)
      .with_height(@style.Dimension::px(20.0)),
  )
  assert_true(tree.set_children(r3, [flex_txt, flex_box]))
  ignore(
    tree.compute_incremental(
      r3,
      @style.AvailableSpace::definite(60.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(flex_txt), 0.0, 0.0, 40.0, 40.0)
  assert_rect(tree.committed_frame(flex_box), 40.0, 0.0, 20.0, 20.0)

  assert_true(tree.remove_node(r1))
  assert_true(tree.remove_node(r2))
  assert_true(tree.remove_node(r3))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 DEF-01 regression: non-shrinking Auto-width, exact-fit, and multi-line Rows incur zero MinContent probes" {
  let solver = @flex.FlexSolver::new()
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  // 1. Auto-width Row > Text("alpha beta gamma") (natural 128x20): exact 1 measure call
  let rt1 = @delta.Runtime::new()
  let tree1 = @tree.LayoutTree::new(rt1)
  let m1 = @text.VirtualTextMeasurer::new()
  let row1 = tree1.create_node()
  let txt1 = tree1.create_text_node("alpha beta gamma", text_style=ts)
  assert_true(tree1.append_child(row1, txt1))
  ignore(
    tree1.compute_incremental(
      row1,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      m1,
    ),
  )
  assert_rect(tree1.committed_frame(row1), 0.0, 0.0, 128.0, 20.0)
  assert_rect(tree1.committed_frame(txt1), 0.0, 0.0, 128.0, 20.0)
  assert_eq(m1.measure_calls(), 1)
  assert_true(tree1.remove_node(row1))
  assert_triple_clean(tree1, rt1, m1)

  // 2. Exact-fit Row(width: Px(128)) > Text("alpha beta gamma"): exact 1 measure call
  let rt2 = @delta.Runtime::new()
  let tree2 = @tree.LayoutTree::new(rt2)
  let m2 = @text.VirtualTextMeasurer::new()
  let row2 = tree2.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(128.0)),
  )
  let txt2 = tree2.create_text_node("alpha beta gamma", text_style=ts)
  assert_true(tree2.append_child(row2, txt2))
  ignore(
    tree2.compute_incremental(
      row2,
      @style.AvailableSpace::definite(128.0),
      @style.AvailableSpace::max_content(),
      solver,
      m2,
    ),
  )
  assert_rect(tree2.committed_frame(row2), 0.0, 0.0, 128.0, 20.0)
  assert_rect(tree2.committed_frame(txt2), 0.0, 0.0, 128.0, 20.0)
  assert_eq(m2.measure_calls(), 1)
  assert_true(tree2.remove_node(row2))
  assert_triple_clean(tree2, rt2, m2)

  // 3. Auto-width Row > Column(width: Auto) > Text("alpha beta gamma"): exact 1 measure call
  let rt3 = @delta.Runtime::new()
  let tree3 = @tree.LayoutTree::new(rt3)
  let m3 = @text.VirtualTextMeasurer::new()
  let row3 = tree3.create_node()
  let col3 = tree3.create_node(
    style=@style.BoxStyle::default().with_flex_direction(
      @style.FlexDirection::Column,
    ),
  )
  let txt3 = tree3.create_text_node("alpha beta gamma", text_style=ts)
  assert_true(tree3.append_child(col3, txt3))
  assert_true(tree3.append_child(row3, col3))
  ignore(
    tree3.compute_incremental(
      row3,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      m3,
    ),
  )
  assert_rect(tree3.committed_frame(row3), 0.0, 0.0, 128.0, 20.0)
  assert_rect(tree3.committed_frame(col3), 0.0, 0.0, 128.0, 20.0)
  assert_rect(tree3.committed_frame(txt3), 0.0, 0.0, 128.0, 20.0)
  assert_eq(m3.measure_calls(), 1)
  assert_true(tree3.remove_node(row3))
  assert_triple_clean(tree3, rt3, m3)

  // 4. Multi-line Wrap Row(width: 128) with two 128px text items (each fits its line exactly):
  //    exact 1 measure call per text leaf => total 2 measure calls
  let rt4 = @delta.Runtime::new()
  let tree4 = @tree.LayoutTree::new(rt4)
  let m4 = @text.VirtualTextMeasurer::new()
  let row4 = tree4.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(128.0))
      .with_flex_wrap(@style.FlexWrap::Wrap),
  )
  let t4a = tree4.create_text_node("alpha beta gamma", text_style=ts)
  let t4b = tree4.create_text_node("alpha beta gamma", text_style=ts)
  assert_true(tree4.set_children(row4, [t4a, t4b]))
  ignore(
    tree4.compute_incremental(
      row4,
      @style.AvailableSpace::definite(128.0),
      @style.AvailableSpace::max_content(),
      solver,
      m4,
    ),
  )
  assert_rect(tree4.committed_frame(row4), 0.0, 0.0, 128.0, 40.0)
  assert_rect(tree4.committed_frame(t4a), 0.0, 0.0, 128.0, 20.0)
  assert_rect(tree4.committed_frame(t4b), 0.0, 20.0, 128.0, 20.0)
  assert_eq(m4.measure_calls(), 2)
  assert_true(tree4.remove_node(row4))
  assert_triple_clean(tree4, rt4, m4)
}

///|
test "M-01 DEF-02 regression: transferred min_cross via aspect_ratio preserved across Overflow::Hidden/Scroll/Clip, flex_basis, and max_width" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(500.0))
      .with_height(@style.Dimension::px(100.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )

  // 1. Overflow::Hidden / Scroll / Clip all preserve transferred min_width = 80 (40 * 2.0)
  let c_hidden = tree.create_node(
    style=@style.BoxStyle::default()
      .with_min_height(@style.Dimension::px(40.0))
      .with_aspect_ratio(Some(2.0))
      .with_overflow_x(@style.Overflow::Hidden),
  )
  let c_scroll = tree.create_node(
    style=@style.BoxStyle::default()
      .with_min_height(@style.Dimension::px(40.0))
      .with_aspect_ratio(Some(2.0))
      .with_overflow_x(@style.Overflow::Scroll),
  )
  let c_clip = tree.create_node(
    style=@style.BoxStyle::default()
      .with_min_height(@style.Dimension::px(40.0))
      .with_aspect_ratio(Some(2.0))
      .with_overflow_x(@style.Overflow::Clip),
  )
  // 2. Definite flex_basis=10 + overflow Hidden + transferred min_width=80 => 80 x 40
  let c_basis = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_basis(@style.Dimension::px(10.0))
      .with_min_height(@style.Dimension::px(40.0))
      .with_aspect_ratio(Some(2.0))
      .with_overflow_x(@style.Overflow::Hidden),
  )
  // 3. Explicit max_width=60 caps transferred min_width (80 -> 60), min_height=40 => 60 x 40
  let c_capped = tree.create_node(
    style=@style.BoxStyle::default()
      .with_max_width(@style.Dimension::px(60.0))
      .with_min_height(@style.Dimension::px(40.0))
      .with_aspect_ratio(Some(2.0))
      .with_overflow_x(@style.Overflow::Hidden),
  )
  assert_true(
    tree.set_children(root, [c_hidden, c_scroll, c_clip, c_basis, c_capped]),
  )

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(500.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(c_hidden), 0.0, 0.0, 80.0, 40.0)
  assert_rect(tree.committed_frame(c_scroll), 80.0, 0.0, 80.0, 40.0)
  assert_rect(tree.committed_frame(c_clip), 160.0, 0.0, 80.0, 40.0)
  assert_rect(tree.committed_frame(c_basis), 240.0, 0.0, 80.0, 40.0)
  assert_rect(tree.committed_frame(c_capped), 320.0, 0.0, 60.0, 40.0)

  assert_true(tree.remove_node(root))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-01 DEF-03 regression: non-empty nested container re-solves cross size with known_main = Some(target_main)" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // 1. Exact DEF-03 reproducer:
  //    Row(200, FlexStart) > Column(width: Auto, FlexStart) > [Box(100x10), Box(width: 50%, aspect_ratio: 1.0)]
  //    Must resolve Column = 100 x 60, pct_sq = 50 x 50, outer_row = 200 x 60!
  let outer_row = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let col = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let wide_box = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(100.0),
      @style.Dimension::px(10.0),
    ),
  )
  let pct_sq = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::percent(0.5))
      .with_aspect_ratio(Some(1.0)),
  )
  assert_true(tree.set_children(col, [wide_box, pct_sq]))
  assert_true(tree.append_child(outer_row, col))

  ignore(
    tree.compute_incremental(
      outer_row,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(outer_row), 0.0, 0.0, 200.0, 60.0)
  assert_rect(tree.committed_frame(col), 0.0, 0.0, 100.0, 60.0)
  assert_rect(tree.committed_frame(wide_box), 0.0, 0.0, 100.0, 10.0)
  assert_rect(tree.committed_frame(pct_sq), 0.0, 10.0, 50.0, 50.0)

  // 2. Sibling variant: nested Column containing a percentage-width wrapping text leaf:
  //    Row(200, FlexStart) > Column(width: Auto, FlexStart) > [Box(140x10), Text(width: 50%, "alpha beta gamma")]
  //    At known_w=140 (> 128 natural text width), 50% = 70px => text wraps to 3 lines (70x60) => Column = 140 x 70!
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))
  let row_txt = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let col_txt = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let header = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(140.0),
      @style.Dimension::px(10.0),
    ),
  )
  let pct_txt = tree.create_text_node(
    "alpha beta gamma",
    text_style=ts,
    style=@style.BoxStyle::default().with_width(@style.Dimension::percent(0.5)),
  )
  assert_true(tree.set_children(col_txt, [header, pct_txt]))
  assert_true(tree.append_child(row_txt, col_txt))

  ignore(
    tree.compute_incremental(
      row_txt,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(row_txt), 0.0, 0.0, 200.0, 70.0)
  assert_rect(tree.committed_frame(col_txt), 0.0, 0.0, 140.0, 70.0)
  assert_rect(tree.committed_frame(header), 0.0, 0.0, 140.0, 10.0)
  assert_rect(tree.committed_frame(pct_txt), 0.0, 10.0, 70.0, 60.0)

  assert_true(tree.remove_node(outer_row))
  assert_true(tree.remove_node(row_txt))
  assert_triple_clean(tree, rt, measurer)
}
