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

///|
test "M-02 REQ-05: full 4 FlexDirection x 3 FlexWrap x 6 JustifyContent matrix (positive & overflow)" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let dirs = [
    @style.FlexDirection::Row,
    @style.FlexDirection::RowReverse,
    @style.FlexDirection::Column,
    @style.FlexDirection::ColumnReverse,
  ]
  let wraps = [
    @style.FlexWrap::NoWrap,
    @style.FlexWrap::Wrap,
    @style.FlexWrap::WrapReverse,
  ]
  let justifies = [
    @style.JustifyContent::FlexStart,
    @style.JustifyContent::FlexEnd,
    @style.JustifyContent::Center,
    @style.JustifyContent::SpaceBetween,
    @style.JustifyContent::SpaceAround,
    @style.JustifyContent::SpaceEvenly,
  ]

  // Part A: Positive free space across all 4 * 3 * 6 = 72 combinations.
  // Container inner main = 200, cross = 100 (padding=10, border=5 => outer 230x130 for Row, 130x230 for Column).
  // 3 items of main=30, cross=20, main_gap=10 => used_main = 30*3 + 10*2 = 110, free_main = 90.
  let pad = @style.LengthPercentageEdges::uniform(
    @style.LengthPercentage::px(10.0),
  )
  let brd = @style.LengthPercentageEdges::uniform(
    @style.LengthPercentage::px(5.0),
  )
  let origin = 15.0

  for dir in dirs {
    let is_row = dir.is_row()
    let is_rev = dir.is_reverse()
    let (cw, ch) = if is_row { (230.0, 130.0) } else { (130.0, 230.0) }
    let (iw, ih) = if is_row { (30.0, 20.0) } else { (20.0, 30.0) }
    for wrap in wraps {
      let is_cross_rev = wrap == @style.FlexWrap::WrapReverse
      for justify in justifies {
        let root = tree.create_node(
          style=@style.BoxStyle::default()
            .with_size(@style.Dimension::px(cw), @style.Dimension::px(ch))
            .with_padding(pad)
            .with_border(brd)
            .with_flex_direction(dir)
            .with_flex_wrap(wrap)
            .with_justify_content(justify)
            .with_align_items(@style.AlignItems::FlexStart)
            .with_align_content(@style.AlignContent::FlexStart)
            .with_gap(
              @style.LengthPercentage::px(10.0),
              @style.LengthPercentage::px(10.0),
            ),
        )
        let c0 = tree.create_node(
          style=@style.BoxStyle::default()
            .with_size(@style.Dimension::px(iw), @style.Dimension::px(ih))
            .with_flex_shrink(0.0),
        )
        let c1 = tree.create_node(
          style=@style.BoxStyle::default()
            .with_size(@style.Dimension::px(iw), @style.Dimension::px(ih))
            .with_flex_shrink(0.0),
        )
        let c2 = tree.create_node(
          style=@style.BoxStyle::default()
            .with_size(@style.Dimension::px(iw), @style.Dimension::px(ih))
            .with_flex_shrink(0.0),
        )
        assert_true(tree.set_children(root, [c0, c1, c2]))
        ignore(
          tree.compute_incremental(
            root,
            @style.AvailableSpace::definite(400.0),
            @style.AvailableSpace::definite(400.0),
            solver,
            measurer,
          ),
        )
        let (init_m, extra_g) = match justify {
          @style.JustifyContent::FlexStart => (0.0, 0.0)
          @style.JustifyContent::FlexEnd => (90.0, 0.0)
          @style.JustifyContent::Center => (45.0, 0.0)
          @style.JustifyContent::SpaceBetween => (0.0, 45.0)
          @style.JustifyContent::SpaceAround => (15.0, 30.0)
          @style.JustifyContent::SpaceEvenly => (22.5, 22.5)
        }
        let exp_cross = if is_cross_rev {
          origin + 100.0 - 20.0
        } else {
          origin
        }
        let children = [c0, c1, c2]
        for idx = 0; idx < 3; idx = idx + 1 {
          let logical_m = init_m + idx.to_double() * (30.0 + 10.0 + extra_g)
          let exp_main = if is_rev {
            origin + 200.0 - logical_m - 30.0
          } else {
            origin + logical_m
          }
          let (ex, ey) = if is_row {
            (exp_main, exp_cross)
          } else {
            (exp_cross, exp_main)
          }
          assert_rect(tree.committed_frame(children[idx]), ex, ey, iw, ih)
        }
        assert_true(tree.remove_node(root))
      }
    }
  }

  // Part B: Negative free space overflow fallback across all 4 directions x 6 JustifyContent (NoWrap).
  // Container inner main = 100, 2 inflexible items of main = 70 each => used = 140, free = -40.
  // CSS Box Alignment §5.3: SpaceBetween -> FlexStart (0), SpaceAround/SpaceEvenly -> Center (-20), FlexEnd -> -40.
  for dir in dirs {
    let is_row = dir.is_row()
    let is_rev = dir.is_reverse()
    let (cw, ch) = if is_row { (100.0, 40.0) } else { (40.0, 100.0) }
    let (iw, ih) = if is_row { (70.0, 20.0) } else { (20.0, 70.0) }
    for justify in justifies {
      let root = tree.create_node(
        style=@style.BoxStyle::default()
          .with_size(@style.Dimension::px(cw), @style.Dimension::px(ch))
          .with_flex_direction(dir)
          .with_flex_wrap(@style.FlexWrap::NoWrap)
          .with_justify_content(justify)
          .with_align_items(@style.AlignItems::FlexStart),
      )
      let c0 = tree.create_node(
        style=@style.BoxStyle::default()
          .with_size(@style.Dimension::px(iw), @style.Dimension::px(ih))
          .with_flex_shrink(0.0),
      )
      let c1 = tree.create_node(
        style=@style.BoxStyle::default()
          .with_size(@style.Dimension::px(iw), @style.Dimension::px(ih))
          .with_flex_shrink(0.0),
      )
      assert_true(tree.set_children(root, [c0, c1]))
      ignore(
        tree.compute_incremental(
          root,
          @style.AvailableSpace::definite(200.0),
          @style.AvailableSpace::definite(200.0),
          solver,
          measurer,
        ),
      )
      let init_m = match justify {
        @style.JustifyContent::FlexStart
        | @style.JustifyContent::SpaceBetween => 0.0
        @style.JustifyContent::FlexEnd => -40.0
        @style.JustifyContent::Center
        | @style.JustifyContent::SpaceAround
        | @style.JustifyContent::SpaceEvenly => -20.0
      }
      let exp0 = if is_rev { 100.0 - init_m - 70.0 } else { init_m }
      let exp1 = if is_rev {
        100.0 - (init_m + 70.0) - 70.0
      } else {
        init_m + 70.0
      }
      if is_row {
        assert_rect(tree.committed_frame(c0), exp0, 0.0, 70.0, 20.0)
        assert_rect(tree.committed_frame(c1), exp1, 0.0, 70.0, 20.0)
      } else {
        assert_rect(tree.committed_frame(c0), 0.0, exp0, 20.0, 70.0)
        assert_rect(tree.committed_frame(c1), 0.0, exp1, 20.0, 70.0)
      }
      assert_true(tree.remove_node(root))
    }
  }

  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 REQ-05: full 4 FlexDirection x 3 FlexWrap x 5 AlignItems and AlignSelf overrides" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let dirs = [
    @style.FlexDirection::Row,
    @style.FlexDirection::RowReverse,
    @style.FlexDirection::Column,
    @style.FlexDirection::ColumnReverse,
  ]
  let wraps = [
    @style.FlexWrap::NoWrap,
    @style.FlexWrap::Wrap,
    @style.FlexWrap::WrapReverse,
  ]
  let aligns = [
    @style.AlignItems::Stretch,
    @style.AlignItems::FlexStart,
    @style.AlignItems::FlexEnd,
    @style.AlignItems::Center,
    @style.AlignItems::Baseline,
  ]

  // All 4 * 3 * 5 = 60 combinations.
  // Container inner main = 200, cross = 100 (AlignContent::Stretch so single line in Wrap also spans 100).
  // Item 0: definite main=40, Auto cross (so Stretch stretches it to 100; others keep 0+inset=20 via padding=10).
  // Item 1: definite main=40, definite cross=30, margin cross-start=4, cross-end=6 (physical top=4,bottom=6 for Row; left=4,right=6 for Column).
  // Item 2: explicit AlignSelf::Center override, definite main=40, cross=20.
  let pad10 = @style.LengthPercentageEdges::uniform(
    @style.LengthPercentage::px(10.0),
  )

  for dir in dirs {
    let is_row = dir.is_row()
    let (cw, ch) = if is_row { (200.0, 100.0) } else { (100.0, 200.0) }
    for wrap in wraps {
      let is_cross_rev = wrap == @style.FlexWrap::WrapReverse
      for align in aligns {
        let root = tree.create_node(
          style=@style.BoxStyle::default()
            .with_size(@style.Dimension::px(cw), @style.Dimension::px(ch))
            .with_flex_direction(dir)
            .with_flex_wrap(wrap)
            .with_align_items(align)
            .with_align_content(@style.AlignContent::Stretch),
        )
        let s0 = if is_row {
          @style.BoxStyle::default()
          .with_width(@style.Dimension::px(40.0))
          .with_padding(pad10)
        } else {
          @style.BoxStyle::default()
          .with_height(@style.Dimension::px(40.0))
          .with_padding(pad10)
        }
        let s1 = if is_row {
          @style.BoxStyle::default()
          .with_size(@style.Dimension::px(40.0), @style.Dimension::px(30.0))
          .with_margin(
            @style.DimensionEdges::new(
              @style.Dimension::px(4.0),
              @style.Dimension::zero(),
              @style.Dimension::px(6.0),
              @style.Dimension::zero(),
            ),
          )
        } else {
          @style.BoxStyle::default()
          .with_size(@style.Dimension::px(30.0), @style.Dimension::px(40.0))
          .with_margin(
            @style.DimensionEdges::new(
              @style.Dimension::zero(),
              @style.Dimension::px(6.0),
              @style.Dimension::zero(),
              @style.Dimension::px(4.0),
            ),
          )
        }
        let s2 = if is_row {
          @style.BoxStyle::default()
          .with_size(@style.Dimension::px(40.0), @style.Dimension::px(20.0))
          .with_align_self(@style.AlignSelf::Center)
        } else {
          @style.BoxStyle::default()
          .with_size(@style.Dimension::px(20.0), @style.Dimension::px(40.0))
          .with_align_self(@style.AlignSelf::Center)
        }
        let c0 = tree.create_node(style=s0)
        let c1 = tree.create_node(style=s1)
        let c2 = tree.create_node(style=s2)
        assert_true(tree.set_children(root, [c0, c1, c2]))
        ignore(
          tree.compute_incremental(
            root,
            @style.AvailableSpace::definite(300.0),
            @style.AvailableSpace::definite(300.0),
            solver,
            measurer,
          ),
        )

        // Check c0 cross size & cross pos
        let exp0_cross_sz = match align {
          @style.AlignItems::Stretch => 100.0
          _ => 20.0
        }
        // For Baseline in Row: c0 (empty, h=20, margin.top=0 -> ascent=20) & c1 (empty, h=30, margin.top=4 -> ascent=34)
        // => line max_ascent = 34 => c0 y = 34 - 20 = 14, c1 y = 34 - 30 = 4!
        let exp0_cross_pos = match align {
          @style.AlignItems::Stretch => 0.0
          @style.AlignItems::FlexStart => if is_cross_rev { 80.0 } else { 0.0 }
          @style.AlignItems::FlexEnd => if is_cross_rev { 0.0 } else { 80.0 }
          @style.AlignItems::Center => 40.0
          @style.AlignItems::Baseline =>
            if is_row {
              14.0
            } else if is_cross_rev {
              80.0
            } else {
              0.0
            }
        }
        let exp1_cross_pos = match align {
          @style.AlignItems::Stretch | @style.AlignItems::FlexStart =>
            if is_cross_rev {
              100.0 - 6.0 - 30.0
            } else {
              4.0
            }
          @style.AlignItems::FlexEnd =>
            if is_cross_rev {
              4.0
            } else {
              100.0 - 6.0 - 30.0
            }
          @style.AlignItems::Center =>
            // free = 100 - 30 - 10 = 60 => margin box starts at 30 => top/left margin=4 => phys=34
            // Under WrapReverse: in_line = m_start(6) + 30 = 36 => phys = 100 - 36 - 30 = 34
            34.0
          @style.AlignItems::Baseline =>
            if is_row {
              4.0
            } else if is_cross_rev {
              100.0 - 6.0 - 30.0
            } else {
              4.0
            }
        }

        match tree.committed_frame(c0) {
          Some(f0) => {
            let r = f0.rect()
            if is_row {
              assert_approx(r.y(), exp0_cross_pos)
              assert_approx(r.height(), exp0_cross_sz)
            } else {
              assert_approx(r.x(), exp0_cross_pos)
              assert_approx(r.width(), exp0_cross_sz)
            }
          }
          None => fail("missing c0 frame")
        }
        match tree.committed_frame(c1) {
          Some(f1) => {
            let r = f1.rect()
            if is_row {
              assert_approx(r.y(), exp1_cross_pos)
              assert_approx(r.height(), 30.0)
            } else {
              assert_approx(r.x(), exp1_cross_pos)
              assert_approx(r.width(), 30.0)
            }
          }
          None => fail("missing c1 frame")
        }
        // c2 always overrides AlignSelf::Center => cross pos = (100 - 20) / 2 = 40.0
        match tree.committed_frame(c2) {
          Some(f2) => {
            let r = f2.rect()
            if is_row {
              assert_approx(r.y(), 40.0)
              assert_approx(r.height(), 20.0)
            } else {
              assert_approx(r.x(), 40.0)
              assert_approx(r.width(), 20.0)
            }
          }
          None => fail("missing c2 frame")
        }
        assert_true(tree.remove_node(root))
      }
    }
  }

  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 REQ-05: full 4 FlexDirection x Wrap/WrapReverse x 7 AlignContent matrix (multi-line, single-line wrap, overflow, NoWrap)" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let dirs = [
    @style.FlexDirection::Row,
    @style.FlexDirection::RowReverse,
    @style.FlexDirection::Column,
    @style.FlexDirection::ColumnReverse,
  ]
  let multi_wraps = [@style.FlexWrap::Wrap, @style.FlexWrap::WrapReverse]
  let align_contents = [
    @style.AlignContent::Stretch,
    @style.AlignContent::FlexStart,
    @style.AlignContent::FlexEnd,
    @style.AlignContent::Center,
    @style.AlignContent::SpaceBetween,
    @style.AlignContent::SpaceAround,
    @style.AlignContent::SpaceEvenly,
  ]

  // Part A: 2-line multi-line container across all 4 * 2 * 7 = 56 combinations.
  // Container inner main = 100, inner cross = 180, cross_gap = 10.
  // 2 items of main = 60 (forces 2 lines), cross = 20 (Stretch -> item auto cross stretches to line cross!).
  // Use auto cross + min_cross = 20 so AlignContent::Stretch demonstrably stretches lines from 20 to 85!
  // Base total_lines_cross = 20 + 10 + 20 = 50, free_cross = 130.
  for dir in dirs {
    let is_row = dir.is_row()
    let (cw, ch) = if is_row { (100.0, 180.0) } else { (180.0, 100.0) }
    for wrap in multi_wraps {
      let is_cross_rev = wrap == @style.FlexWrap::WrapReverse
      for ac in align_contents {
        let root = tree.create_node(
          style=@style.BoxStyle::default()
            .with_size(@style.Dimension::px(cw), @style.Dimension::px(ch))
            .with_flex_direction(dir)
            .with_flex_wrap(wrap)
            .with_align_items(@style.AlignItems::Stretch)
            .with_align_content(ac)
            .with_gap(
              @style.LengthPercentage::px(10.0),
              @style.LengthPercentage::px(10.0),
            ),
        )
        let item_style = if is_row {
          @style.BoxStyle::default()
          .with_width(@style.Dimension::px(60.0))
          .with_min_height(@style.Dimension::px(20.0))
        } else {
          @style.BoxStyle::default()
          .with_height(@style.Dimension::px(60.0))
          .with_min_width(@style.Dimension::px(20.0))
        }
        let c0 = tree.create_node(style=item_style)
        let c1 = tree.create_node(style=item_style)
        assert_true(tree.set_children(root, [c0, c1]))
        ignore(
          tree.compute_incremental(
            root,
            @style.AvailableSpace::definite(300.0),
            @style.AvailableSpace::definite(300.0),
            solver,
            measurer,
          ),
        )

        let line_sz = if ac == @style.AlignContent::Stretch {
          20.0 + 130.0 / 2.0
        } else {
          20.0
        }
        let (init_c, extra_g) = match ac {
          @style.AlignContent::Stretch | @style.AlignContent::FlexStart =>
            (0.0, 0.0)
          @style.AlignContent::FlexEnd => (130.0, 0.0)
          @style.AlignContent::Center => (65.0, 0.0)
          @style.AlignContent::SpaceBetween => (0.0, 130.0)
          @style.AlignContent::SpaceAround => (32.5, 65.0)
          @style.AlignContent::SpaceEvenly => (130.0 / 3.0, 130.0 / 3.0)
        }
        let l0_logical = init_c
        let l1_logical = init_c + line_sz + 10.0 + extra_g
        let exp0 = if is_cross_rev {
          180.0 - l0_logical - line_sz
        } else {
          l0_logical
        }
        let exp1 = if is_cross_rev {
          180.0 - l1_logical - line_sz
        } else {
          l1_logical
        }
        match (tree.committed_frame(c0), tree.committed_frame(c1)) {
          (Some(f0), Some(f1)) =>
            if is_row {
              assert_approx(f0.rect().y(), exp0)
              assert_approx(f0.rect().height(), line_sz)
              assert_approx(f1.rect().y(), exp1)
              assert_approx(f1.rect().height(), line_sz)
            } else {
              assert_approx(f0.rect().x(), exp0)
              assert_approx(f0.rect().width(), line_sz)
              assert_approx(f1.rect().x(), exp1)
              assert_approx(f1.rect().width(), line_sz)
            }
          _ => fail("missing frames")
        }
        assert_true(tree.remove_node(root))
      }
    }
  }

  // Part B: Wrap container with ONLY 1 line STILL applies AlignContent (Center -> y=40),
  // whereas NoWrap ignores AlignContent (FlexStart -> y=0, line cross = container inner cross = 100).
  let wrap_one = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_flex_wrap(@style.FlexWrap::Wrap)
      .with_align_content(@style.AlignContent::Center)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let w_child = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(50.0),
      @style.Dimension::px(20.0),
    ),
  )
  assert_true(tree.append_child(wrap_one, w_child))
  ignore(
    tree.compute_incremental(
      wrap_one,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(w_child), 0.0, 40.0, 50.0, 20.0)

  let nowrap_one = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_flex_wrap(@style.FlexWrap::NoWrap)
      .with_align_content(@style.AlignContent::FlexEnd)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let nw_child = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(50.0),
      @style.Dimension::px(20.0),
    ),
  )
  assert_true(tree.append_child(nowrap_one, nw_child))
  ignore(
    tree.compute_incremental(
      nowrap_one,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(nw_child), 0.0, 0.0, 50.0, 20.0)

  // Part C: AlignContent negative free-space overflow fallback (free_cross = 60 - 100 = -40)
  // SpaceBetween -> FlexStart (0), SpaceAround/SpaceEvenly -> Center (-20), FlexEnd -> -40.
  for
    ac in [
      @style.AlignContent::SpaceBetween,
      @style.AlignContent::SpaceAround,
      @style.AlignContent::SpaceEvenly,
      @style.AlignContent::FlexEnd,
    ] {
    let ov_root = tree.create_node(
      style=@style.BoxStyle::default()
        .with_size(@style.Dimension::px(100.0), @style.Dimension::px(60.0))
        .with_flex_wrap(@style.FlexWrap::Wrap)
        .with_align_content(ac)
        .with_align_items(@style.AlignItems::FlexStart),
    )
    let a = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(70.0),
        @style.Dimension::px(50.0),
      ),
    )
    let b = tree.create_node(
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(70.0),
        @style.Dimension::px(50.0),
      ),
    )
    assert_true(tree.set_children(ov_root, [a, b]))
    ignore(
      tree.compute_incremental(
        ov_root,
        @style.AvailableSpace::definite(200.0),
        @style.AvailableSpace::definite(200.0),
        solver,
        measurer,
      ),
    )
    let exp_y0 = match ac {
      @style.AlignContent::SpaceBetween => 0.0
      @style.AlignContent::SpaceAround | @style.AlignContent::SpaceEvenly =>
        -20.0
      @style.AlignContent::FlexEnd => -40.0
      _ => 0.0
    }
    assert_rect(tree.committed_frame(a), 0.0, exp_y0, 70.0, 50.0)
    assert_rect(tree.committed_frame(b), 0.0, exp_y0 + 50.0, 70.0, 50.0)
    assert_true(tree.remove_node(ov_root))
  }

  assert_true(tree.remove_node(wrap_one))
  assert_true(tree.remove_node(nowrap_one))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 REQ-05: main-axis and cross-axis margin:auto across directions, WrapReverse, and overflow" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // 1. Row: JustifyContent::FlexEnd is suppressed when positive free space is absorbed by auto margins.
  //    Container 200x100; A (40x20, margin.right=Auto), B (40x20, margin.left=Auto, margin.top=Auto, margin.bottom=Auto).
  //    free_main = 120 split across 2 auto margins => 60 each.
  //    A at x=0, B at x=40+60+60=160, y=(100-20)/2=40 (cross auto overrides AlignItems::Stretch!).
  let row = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_justify_content(@style.JustifyContent::FlexEnd)
      .with_align_items(@style.AlignItems::Stretch),
  )
  let a = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(20.0))
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::zero(),
          @style.Dimension::auto(),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
        ),
      ),
  )
  let b = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(40.0))
      .with_min_height(@style.Dimension::px(20.0))
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::auto(),
          @style.Dimension::zero(),
          @style.Dimension::auto(),
          @style.Dimension::auto(),
        ),
      ),
  )
  assert_true(tree.set_children(row, [a, b]))
  ignore(
    tree.compute_incremental(
      row,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(a), 0.0, 0.0, 40.0, 20.0)
  // b has Auto height + cross auto margin => does NOT stretch to 100, stays at min_height=20, centered at y=40!
  assert_rect(tree.committed_frame(b), 160.0, 40.0, 40.0, 20.0)

  // 2. RowReverse + WrapReverse with single auto margins on main & cross:
  //    Container 200x100. Item 50x30, margin: top=Auto, bottom=10, left=Auto, right=15.
  //    RowReverse: main_start=right(15), main_end=left(Auto -> absorbs 135) => phys x = 200 - 15 - 50 = 135!
  //    WrapReverse: cross_start=bottom(10), cross_end=top(Auto -> absorbs 60) => phys y = 100 - 10 - 30 = 60!
  let rev = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_flex_direction(@style.FlexDirection::RowReverse)
      .with_flex_wrap(@style.FlexWrap::WrapReverse)
      .with_align_content(@style.AlignContent::Stretch),
  )
  let r_item = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(50.0), @style.Dimension::px(30.0))
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::auto(),
          @style.Dimension::px(15.0),
          @style.Dimension::px(10.0),
          @style.Dimension::auto(),
        ),
      ),
  )
  assert_true(tree.append_child(rev, r_item))
  ignore(
    tree.compute_incremental(
      rev,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(r_item), 135.0, 60.0, 50.0, 30.0)

  // 3. Overflowing item with margin:auto on BOTH axes:
  //    Container 100x40, JustifyContent::Center. Inflexible item 140x60 with uniform margin:auto.
  //    free_main = -40 <= 0 => auto main margins collapse to 0, JustifyContent::Center applies => x = -20.
  //    free_cross = -20 <= 0 => auto cross margins collapse to 0, overflows cross-end => y = 0.
  let ov = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(40.0))
      .with_justify_content(@style.JustifyContent::Center),
  )
  let ov_child = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(140.0), @style.Dimension::px(60.0))
      .with_flex_shrink(0.0)
      .with_margin(@style.DimensionEdges::auto()),
  )
  assert_true(tree.append_child(ov, ov_child))
  ignore(
    tree.compute_incremental(
      ov,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(200.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(ov_child), -20.0, 0.0, 140.0, 60.0)

  assert_true(tree.remove_node(row))
  assert_true(tree.remove_node(rev))
  assert_true(tree.remove_node(ov))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 REQ-05: first-line Baseline alignment and multi-level W3C §8.5 propagation" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // VirtualTextMeasurer: default ascent = font_size * 0.8 (16 * 0.8 = 12.8; 32 * 0.8 = 25.6).
  // line_height=20 => 16px text baseline = (20-16)/2? Let's verify exact baseline via VirtualTextMeasurer!
  // Actually VirtualTextMeasurer::measure computes baseline cleanly; let's measure expected baselines from standalone text leaves or exact formula.
  let ts16 = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))
  let ts32 = @text.TextStyle::default()
    .with_font_size(32.0)
    .with_line_height(@text.LineHeight::px(40.0))

  // 1. Multi-level nested Row(Auto height, AlignItems::Baseline) containing:
  //    - Item 0: Text("Hi", ts16) with padding.top=6, margin.top=4
  //    - Item 1: Nested Column(padding.top=10, margin.top=2) > Text("Big", ts32)
  //    - Item 2: Fixed-size Box(100x80, AlignItems::Center) > Text("Mid", ts16)
  //      (tests D-06 ComputeSize baseline fidelity for fixed-size containers!)
  //    - Item 3: Empty box (40x24, no children, no text) -> baseline falls back to bottom edge (24.0)
  //    - Item 4: Nested container with ONLY a Display::None child (30x18) -> no baseline -> bottom edge (18.0)
  let outer_col = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_width(@style.Dimension::px(400.0))
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::px(5.0),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      ),
  )
  let row = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Row)
      .with_align_items(@style.AlignItems::Baseline)
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::px(7.0),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      ),
  )
  let t0 = tree.create_text_node(
    "Hi",
    text_style=ts16,
    style=@style.BoxStyle::default()
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::px(6.0),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      )
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::px(4.0),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
        ),
      ),
  )
  let nested_col = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::px(10.0),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      )
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::px(2.0),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
        ),
      ),
  )
  let t1 = tree.create_text_node("Big", text_style=ts32)
  assert_true(tree.append_child(nested_col, t1))

  let fixed_box = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(80.0))
      .with_align_items(@style.AlignItems::Center),
  )
  let t2 = tree.create_text_node("Mid", text_style=ts16)
  assert_true(tree.append_child(fixed_box, t2))

  let empty_box = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(40.0),
      @style.Dimension::px(24.0),
    ),
  )
  let hidden_holder = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(30.0),
      @style.Dimension::px(18.0),
    ),
  )
  let hidden_leaf = tree.create_text_node(
    "Hidden",
    text_style=ts16,
    style=@style.BoxStyle::default().with_display(@style.Display::None),
  )
  assert_true(tree.append_child(hidden_holder, hidden_leaf))

  assert_true(
    tree.set_children(row, [t0, nested_col, fixed_box, empty_box, hidden_holder]),
  )
  assert_true(tree.append_child(outer_col, row))

  ignore(
    tree.compute_incremental(
      outer_col,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )

  let f_outer = tree.committed_frame(outer_col).unwrap()
  let f_row = tree.committed_frame(row).unwrap()
  let f_t0 = tree.committed_frame(t0).unwrap()
  let f_ncol = tree.committed_frame(nested_col).unwrap()
  let f_t1 = tree.committed_frame(t1).unwrap()
  let f_fbox = tree.committed_frame(fixed_box).unwrap()
  let f_t2 = tree.committed_frame(t2).unwrap()
  let f_empty = tree.committed_frame(empty_box).unwrap()
  let f_hhold = tree.committed_frame(hidden_holder).unwrap()

  // Every participating item's baseline in row coordinates MUST align identically!
  let bl0 = f_t0.first_baseline().unwrap()
  let bl1 = f_ncol.first_baseline().unwrap()
  let bl2 = f_fbox.first_baseline().unwrap()
  assert_approx(bl1, 10.0 + f_t1.first_baseline().unwrap())
  // fixed_box (height=80, align_items=Center) places t2 (h=20) at y=30 => bl2 = 30 + t2.baseline
  assert_approx(f_t2.rect().y(), 30.0)
  assert_approx(bl2, 30.0 + f_t2.first_baseline().unwrap())
  // empty_box & hidden_holder have no baseline
  assert_true(f_empty.first_baseline() is None)
  assert_true(f_hhold.first_baseline() is None)

  let shared_row_bl = f_row.first_baseline().unwrap()
  assert_approx(f_t0.rect().y() + bl0, shared_row_bl)
  assert_approx(f_ncol.rect().y() + bl1, shared_row_bl)
  assert_approx(f_fbox.rect().y() + bl2, shared_row_bl)
  assert_approx(f_empty.rect().y() + 24.0, shared_row_bl)
  assert_approx(f_hhold.rect().y() + 18.0, shared_row_bl)

  // outer_col (padding.top=5) propagates row's baseline upward: 5 + shared_row_bl
  assert_approx(f_outer.first_baseline().unwrap(), 5.0 + shared_row_bl)

  // Ensure each of the 3 visible text leaves was measured at most once (MeasureCache hit!)
  assert_eq(measurer.measure_calls(), 3)

  // 2. Verify clamped nested container & stretched nested container ComputeSize == PerformLayout baseline!
  //    outer_row (AlignItems::Baseline) has:
  //    - left_col: Wrap container (height=100, AlignContent::Stretch) > stretched_inner (AlignItems::Center) > Text("S", ts16)
  //      stretched_inner is probed at height=20, then stretched to height=100 => t_s moves to y=40!
  //    - right_clamped: nested container with min_height=70, AlignItems::Center > Text("C", ts16)
  //      probed at height=20, clamped to 70 => t_c moves to y=25!
  //    - ref_txt: Text("R", ts16)
  let base_row = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(400.0))
      .with_align_items(@style.AlignItems::Baseline),
  )
  let wrap_parent = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(100.0))
      .with_flex_wrap(@style.FlexWrap::Wrap)
      .with_align_content(@style.AlignContent::Stretch)
      .with_align_items(@style.AlignItems::Stretch),
  )
  let stretched_inner = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(100.0))
      .with_align_items(@style.AlignItems::Center),
  )
  let t_s = tree.create_text_node("S", text_style=ts16)
  assert_true(tree.append_child(stretched_inner, t_s))
  assert_true(tree.append_child(wrap_parent, stretched_inner))

  let clamped_box = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(100.0))
      .with_min_height(@style.Dimension::px(70.0))
      .with_align_items(@style.AlignItems::Center),
  )
  let t_c = tree.create_text_node("C", text_style=ts16)
  assert_true(tree.append_child(clamped_box, t_c))

  let ref_txt = tree.create_text_node("R", text_style=ts16)
  assert_true(tree.set_children(base_row, [wrap_parent, clamped_box, ref_txt]))

  ignore(
    tree.compute_incremental(
      base_row,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )

  let f_br = tree.committed_frame(base_row).unwrap()
  let f_wp = tree.committed_frame(wrap_parent).unwrap()
  let f_cb = tree.committed_frame(clamped_box).unwrap()
  let f_rt = tree.committed_frame(ref_txt).unwrap()
  let br_bl = f_br.first_baseline().unwrap()
  // All three MUST align precisely on their real PerformLayout baselines!
  assert_approx(f_wp.rect().y() + f_wp.first_baseline().unwrap(), br_bl)
  assert_approx(f_cb.rect().y() + f_cb.first_baseline().unwrap(), br_bl)
  assert_approx(f_rt.rect().y() + f_rt.first_baseline().unwrap(), br_bl)
  // Specifically, wrap_parent stretched stretched_inner to 100 -> t_s centered at y=40!
  assert_approx(tree.committed_frame(t_s).unwrap().rect().y(), 40.0)
  // clamped_box clamped to min_height=70 -> t_c centered at y=25!
  assert_approx(tree.committed_frame(t_c).unwrap().rect().y(), 25.0)
  // So wrap_parent baseline = 40 + 12.8 = 52.8, clamped_box baseline = 25 + 12.8 = 37.8, ref_txt baseline = 12.8!
  // Thus ref_txt must be pushed down by 40px to align with t_s!
  assert_approx(f_rt.rect().y(), 40.0)
  assert_approx(f_cb.rect().y(), 15.0)

  // 3. Column with AlignItems::Baseline falls back to FlexStart (horizontal cross axis)
  let col_bl = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_align_items(@style.AlignItems::Baseline),
  )
  let col_t = tree.create_text_node("Col", text_style=ts16)
  assert_true(tree.append_child(col_bl, col_t))
  ignore(
    tree.compute_incremental(
      col_bl,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_approx(tree.committed_frame(col_t).unwrap().rect().x(), 0.0)
  assert_approx(
    tree.committed_frame(col_bl).unwrap().first_baseline().unwrap(),
    tree.committed_frame(col_t).unwrap().first_baseline().unwrap(),
  )

  assert_true(tree.remove_node(outer_col))
  assert_true(tree.remove_node(base_row))
  assert_true(tree.remove_node(col_bl))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 REQ-06: Position::Absolute padding-box inset stretch, anchors, margin:auto, aspect_ratio, and static fallback" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // Container: outer 260x180, asymmetric border=(4,6,8,10), padding=(10,20,30,40)
  // => padding box origin = (10, 4), size = (260 - 16, 180 - 12) = (244, 168)
  // => content box origin = (50, 14), size = (244 - 60, 168 - 40) = (184, 128)
  let cont_style = @style.BoxStyle::default()
    .with_size(@style.Dimension::px(260.0), @style.Dimension::px(180.0))
    .with_border(
      @style.LengthPercentageEdges::new(
        @style.LengthPercentage::px(4.0),
        @style.LengthPercentage::px(6.0),
        @style.LengthPercentage::px(8.0),
        @style.LengthPercentage::px(10.0),
      ),
    )
    .with_padding(
      @style.LengthPercentageEdges::new(
        @style.LengthPercentage::px(10.0),
        @style.LengthPercentage::px(20.0),
        @style.LengthPercentage::px(30.0),
        @style.LengthPercentage::px(40.0),
      ),
    )
    .with_justify_content(@style.JustifyContent::FlexEnd)
    .with_align_items(@style.AlignItems::Center)

  let root = tree.create_node(style=cont_style)

  // Child 1: Opposite-edge stretch (left=10%, right=20, top=12, bottom=16) with margin=(2,4,6,8)
  // left = 0.1 * 244 = 24.4, right = 20 => stretched_w = 244 - 24.4 - 20 - (8+4) = 187.6
  // top = 12, bottom = 16 => stretched_h = 168 - 12 - 16 - (2+6) = 132
  // x = 10 + 24.4 + 8 = 42.4, y = 4 + 12 + 2 = 18
  let abs_stretch = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::px(12.0),
          @style.Dimension::px(20.0),
          @style.Dimension::px(16.0),
          @style.Dimension::percent(0.1),
        ),
      )
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::px(2.0),
          @style.Dimension::px(4.0),
          @style.Dimension::px(6.0),
          @style.Dimension::px(8.0),
        ),
      ),
  )

  // Child 2: Dual-inset + margin:auto centering (left=14, right=10, top=8, bottom=10, w=80, h=40)
  // free_x = 244 - 14 - 10 - 80 = 140 => x = 10 + 14 + 70 = 94
  // free_y = 168 - 8 - 10 - 40 = 110 => y = 4 + 8 + 55 = 67
  let abs_center = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(80.0), @style.Dimension::px(40.0))
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::px(8.0),
          @style.Dimension::px(10.0),
          @style.Dimension::px(10.0),
          @style.Dimension::px(14.0),
        ),
      )
      .with_margin(@style.DimensionEdges::auto()),
  )

  // Child 3: Dual-inset + margin:auto OVERFLOW (w=300 > cb_w=244, left=10, right=10)
  // free_x < 0 => start margin collapses to 0 => x = 10 + 10 = 20!
  // Vertical: top=10, bottom=10, h=20, margin.top=Auto, margin.bottom=5 => free_y = 168-10-10-20-5 = 123 => y = 4 + 10 + 123 = 137 (bottom = 157, +5+10 = 172 = 4+168)
  let abs_ov = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(300.0), @style.Dimension::px(20.0))
      .with_inset(@style.DimensionEdges::uniform(@style.Dimension::px(10.0)))
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::auto(),
          @style.Dimension::auto(),
          @style.Dimension::px(5.0),
          @style.Dimension::auto(),
        ),
      ),
  )

  // Child 4: Single-edge anchor (right=-6, bottom=14) + aspect_ratio=2.0 with ContentBox & padding=5
  // w=Auto, h=Px(30) ContentBox => outer_h = 30 + 10 = 40; derived content_w = 30 * 2 = 60 => outer_w = 70!
  // x = 10 + 244 - (-6) - 70 = 190, y = 4 + 168 - 14 - 40 = 118
  let abs_anchor_ar = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
      )
      .with_height(@style.Dimension::px(30.0))
      .with_aspect_ratio(Some(2.0))
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::auto(),
          @style.Dimension::px(-6.0),
          @style.Dimension::px(14.0),
          @style.Dimension::auto(),
        ),
      ),
  )

  // Child 5: Left+Right stretch + aspect_ratio=2.0 (BorderBox) + max_width=100 -> w=100, h=50;
  // Static Y fallback (top=Auto, bottom=Auto): container AlignItems::Center in content box (y=14, h=128) => y = 14 + (128 - 50)/2 = 53!
  let abs_stretch_ar = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_max_width(@style.Dimension::px(100.0))
      .with_aspect_ratio(Some(2.0))
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::auto(),
          @style.Dimension::px(20.0),
          @style.Dimension::auto(),
          @style.Dimension::px(20.0),
        ),
      ),
  )

  // Child 6: Full static position fallback (all insets Auto) + AlignSelf::FlexEnd override!
  // Container is Row, JustifyContent::FlexEnd, content box=(50, 14, 184, 128).
  // Child 6 size 44x28 => x = 50 + (184 - 44) = 190, y = 14 + (128 - 28) = 114!
  let abs_static = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(44.0), @style.Dimension::px(28.0))
      .with_align_self(@style.AlignSelf::FlexEnd),
  )

  // Child 7: Absolute text leaf (width=Auto, height=Auto, left=20, top=10) -> single MeasureCache measurement!
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))
  let abs_text = tree.create_text_node(
    "Badge",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::px(10.0),
          @style.Dimension::auto(),
          @style.Dimension::auto(),
          @style.Dimension::px(20.0),
        ),
      ),
  )

  // Plus 1 in-flow child (50x30) to verify absolute children do NOT disrupt flex line or gap!
  let in_flow = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(50.0),
      @style.Dimension::px(30.0),
    ),
  )

  assert_true(
    tree.set_children(root, [
      abs_stretch, abs_center, abs_ov, abs_anchor_ar, abs_stretch_ar, abs_static,
      abs_text, in_flow,
    ]),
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

  assert_rect(tree.committed_frame(abs_stretch), 42.4, 18.0, 187.6, 132.0)
  assert_rect(tree.committed_frame(abs_center), 94.0, 67.0, 80.0, 40.0)
  assert_rect(tree.committed_frame(abs_ov), 20.0, 137.0, 300.0, 20.0)
  assert_rect(tree.committed_frame(abs_anchor_ar), 190.0, 118.0, 70.0, 40.0)
  assert_rect(tree.committed_frame(abs_stretch_ar), 30.0, 53.0, 100.0, 50.0)
  assert_rect(tree.committed_frame(abs_static), 190.0, 114.0, 44.0, 28.0)
  // abs_text: "Badge" = 5 chars * 8px = 40px x 20px, positioned at (10+20, 4+10) = (30, 14)
  assert_rect(tree.committed_frame(abs_text), 30.0, 14.0, 40.0, 20.0)
  assert_eq(measurer.measure_calls(), 1)
  // in_flow is unaffected by the 7 absolute siblings: JustifyContent::FlexEnd + AlignItems::Center in (50,14,184,128)
  assert_rect(tree.committed_frame(in_flow), 184.0, 63.0, 50.0, 30.0)

  // Verify static fallback under RowReverse + WrapReverse + ColumnReverse:
  let rev_root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_flex_direction(@style.FlexDirection::RowReverse)
      .with_flex_wrap(@style.FlexWrap::WrapReverse)
      .with_justify_content(@style.JustifyContent::FlexStart)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let rev_abs = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(25.0)),
  )
  assert_true(tree.append_child(rev_root, rev_abs))
  ignore(
    tree.compute_incremental(
      rev_root,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  // RowReverse FlexStart => flush right (200-40=160); WrapReverse FlexStart => flush bottom (100-25=75)!
  assert_rect(tree.committed_frame(rev_abs), 160.0, 75.0, 40.0, 25.0)

  // Verify absolute child does NOT inflate auto-sized container!
  let auto_root = tree.create_node(
    style=@style.BoxStyle::default().with_align_items(
      @style.AlignItems::FlexStart,
    ),
  )
  let tiny_flow = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(30.0),
      @style.Dimension::px(20.0),
    ),
  )
  let huge_abs = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(500.0), @style.Dimension::px(400.0))
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::zero(),
          @style.Dimension::auto(),
          @style.Dimension::auto(),
          @style.Dimension::zero(),
        ),
      ),
  )
  assert_true(tree.set_children(auto_root, [tiny_flow, huge_abs]))
  ignore(
    tree.compute_incremental(
      auto_root,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(auto_root), 0.0, 0.0, 30.0, 20.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.remove_node(rev_root))
  assert_true(tree.remove_node(auto_root))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 REQ-06: unclipped overflow content_size across empty, auto, scroll, nested Visible/Hidden, text, and absolute" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // 1. Empty / all-Display::None container => content_size == Size::zero()
  let empty = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(80.0))
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      ),
  )
  let hidden = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::None)
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(200.0)),
  )
  assert_true(tree.append_child(empty, hidden))
  ignore(
    tree.compute_incremental(
      empty,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  assert_eq(
    tree.committed_frame(empty).unwrap().content_size(),
    @geom.Size::zero(),
  )

  // 2. Auto-sized container with asymmetric padding=(10,20,30,40), border=5 => content_size == padding_box.size()!
  let auto_c = tree.create_node(
    style=@style.BoxStyle::default()
      .with_border(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
      )
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::px(10.0),
          @style.LengthPercentage::px(20.0),
          @style.LengthPercentage::px(30.0),
          @style.LengthPercentage::px(40.0),
        ),
      )
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let auto_item = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(100.0),
      @style.Dimension::px(50.0),
    ),
  )
  assert_true(tree.append_child(auto_c, auto_item))
  ignore(
    tree.compute_incremental(
      auto_c,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  let f_auto = tree.committed_frame(auto_c).unwrap()
  assert_eq(f_auto.content_size(), f_auto.padding_box().size())
  assert_approx(f_auto.content_size().width(), 160.0)
  assert_approx(f_auto.content_size().height(), 90.0)

  // 3. Nested overflow propagation WITHOUT double-counting child border (D-07):
  //    Outer (100x60, pad=10, brd=2, Scroll) > Mid (80x40, pad=5, brd=3, Visible) > Grandchild (200x90)
  //    Mid.content_size = (5+200+5, 5+90+5) = (210, 100)
  //    Outer.eff(Mid) = (max(80, 3+210), max(40, 3+100)) = (213, 103)
  //    Outer.content_size = (10 + 213 + 10, 10 + 103 + 10) = (233, 123)
  let outer = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(60.0))
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_border(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(2.0)),
      )
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Scroll))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let mid_style_visible = @style.BoxStyle::default()
    .with_size(@style.Dimension::px(80.0), @style.Dimension::px(40.0))
    .with_flex_shrink(0.0)
    .with_padding(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
    )
    .with_border(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(3.0)),
    )
    .with_align_items(@style.AlignItems::FlexStart)
  let mid = tree.create_node(style=mid_style_visible)
  let grand = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(90.0))
      .with_flex_shrink(0.0),
  )
  assert_true(tree.append_child(mid, grand))
  assert_true(tree.append_child(outer, mid))
  ignore(
    tree.compute_incremental(
      outer,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  let f_mid = tree.committed_frame(mid).unwrap()
  let f_outer = tree.committed_frame(outer).unwrap()
  assert_approx(f_mid.content_size().width(), 210.0)
  assert_approx(f_mid.content_size().height(), 100.0)
  assert_approx(f_outer.content_size().width(), 233.0)
  assert_approx(f_outer.content_size().height(), 123.0)

  // Switch Mid to Overflow::Hidden => clips Grandchild to Mid's border-box (80x40) => Outer.content_size = (100, 60)
  assert_true(
    tree.set_style(
      mid,
      mid_style_visible.with_overflow(
        @style.OverflowAxes::both(@style.Overflow::Hidden),
      ),
    ),
  )
  ignore(
    tree.compute_incremental(
      outer,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  let f_outer_clipped = tree.committed_frame(outer).unwrap()
  assert_approx(f_outer_clipped.content_size().width(), 100.0)
  assert_approx(f_outer_clipped.content_size().height(), 60.0)

  // 4. Text leaf overflow (Visible vs Hidden) + Absolute child extending content_size:
  //    Container 100x50 (pad=0, brd=2), text leaf fixed 40x20 with NoWrap "SuperLongUnbreakableToken" (25*8=200px), pad=4, brd=1.
  //    Text Visible eff_w = max(40, 1 + 4 + 200 + 4) = 209!
  //    Absolute child at left=150, top=10, size 80x90 => right edge in padding-box = 150 + 80 = 230, bottom = 10 + 90 = 100!
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))
    .with_wrap(@text.TextWrap::NoWrap)
  let txt_host = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(50.0))
      .with_border(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(2.0)),
      )
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let txt_style = @style.BoxStyle::default()
    .with_size(@style.Dimension::px(40.0), @style.Dimension::px(20.0))
    .with_flex_shrink(0.0)
    .with_padding(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(4.0)),
    )
    .with_border(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(1.0)),
    )
  let long_txt = tree.create_text_node(
    "SuperLongUnbreakableToken",
    text_style=ts,
    style=txt_style,
  )
  assert_true(tree.append_child(txt_host, long_txt))
  ignore(
    tree.compute_incremental(
      txt_host,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  assert_approx(
    tree.committed_frame(txt_host).unwrap().content_size().width(),
    209.0,
  )

  // Clip text leaf to Hidden + add absolute child overflowing to (230, 100)
  assert_true(
    tree.set_style(
      long_txt,
      txt_style.with_overflow(
        @style.OverflowAxes::both(@style.Overflow::Hidden),
      ),
    ),
  )
  let abs_ov_child = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(80.0), @style.Dimension::px(90.0))
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::px(10.0),
          @style.Dimension::auto(),
          @style.Dimension::auto(),
          @style.Dimension::px(150.0),
        ),
      ),
  )
  assert_true(tree.append_child(txt_host, abs_ov_child))
  ignore(
    tree.compute_incremental(
      txt_host,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  let f_th2 = tree.committed_frame(txt_host).unwrap()
  assert_approx(f_th2.content_size().width(), 230.0)
  assert_approx(f_th2.content_size().height(), 100.0)

  assert_true(tree.remove_node(empty))
  assert_true(tree.remove_node(auto_c))
  assert_true(tree.remove_node(outer))
  assert_true(tree.remove_node(txt_host))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 REQ-07: RelayoutBoundary local pruning, @delta OwnerScope bindings, high-DPI pixel alignment, and triple clean" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  // 1. Build a 44-node tree: root + 20 untouched sibling branches (each container + text leaf = 40 nodes)
  //    + 1 RelayoutBoundary branch (fixed 120x80, overflow Hidden) containing an inner Flex box + reactive text leaf.
  let root = tree.create_node(
    owner=scope,
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(600.0), @style.Dimension::px(300.0))
      .with_flex_wrap(@style.FlexWrap::Wrap)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let sibling_texts : Array[@geom.LayoutNodeId] = []
  for i = 0; i < 20; i = i + 1 {
    let sib = tree.create_node(
      owner=scope,
      style=@style.BoxStyle::default()
        .with_size(@style.Dimension::px(80.0), @style.Dimension::px(40.0))
        .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden)),
    )
    let sib_t = tree.create_text_node(
      "Sib" + i.to_string(),
      text_style=ts,
      owner=scope,
    )
    assert_true(tree.append_child(sib, sib_t))
    assert_true(tree.append_child(root, sib))
    sibling_texts.push(sib_t)
  }

  let boundary = tree.create_node(
    owner=scope,
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(120.0), @style.Dimension::px(80.0))
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let inner_box = tree.create_node(
    owner=scope,
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let (width_atom, text_atom) = scope.with_scope(fn() {
    (@delta.atom(rt, 40.0), @delta.atom(rt, "One"))
  })
  let dyn_leaf = tree.create_text_node("One", text_style=ts, owner=scope)
  assert_true(
    tree.bind_style(dyn_leaf, fn() {
      @style.BoxStyle::default()
      .with_width(@style.Dimension::px(width_atom.get()))
      .with_height(@style.Dimension::px(20.0))
    }),
  )
  assert_true(tree.bind_text(dyn_leaf, fn() { (text_atom.get(), ts) }))
  assert_true(tree.append_child(inner_box, dyn_leaf))
  assert_true(tree.append_child(boundary, inner_box))
  assert_true(tree.append_child(root, boundary))

  // Frame 1: cold full layout (44 total nodes)
  let res1 = tree.compute_incremental(
    root,
    @style.AvailableSpace::definite(600.0),
    @style.AvailableSpace::definite(300.0),
    solver,
    measurer,
  )
  assert_true(res1.stats.visited_nodes >= 44)
  assert_true(tree.is_relayout_boundary(boundary))
  let calls_after_f1 = measurer.measure_calls()
  assert_eq(calls_after_f1, 21)
  assert_rect(tree.committed_frame(dyn_leaf), 0.0, 0.0, 40.0, 20.0)

  // Frame 2: mutate ONLY the reactive leaf inside RelayoutBoundary
  width_atom.set(96.0)
  text_atom.set("Updated")
  let res2 = tree.compute_incremental(
    root,
    @style.AvailableSpace::definite(600.0),
    @style.AvailableSpace::definite(300.0),
    solver,
    measurer,
  )
  // Relayout MUST stay strictly inside the 3-node boundary subtree (boundary + inner_box + dyn_leaf <= 7 visits, vs >= 44 full tree)!
  assert_true(res2.stats.visited_nodes <= 7)
  // Only dyn_leaf was re-measured; all 20 untouched sibling text leaves had ZERO re-measurements!
  assert_eq(measurer.measure_calls() - calls_after_f1, 1)
  // Minimal patches emitted (only boundary subtree nodes that changed, never untouched siblings)
  assert_true(res2.patches.length() <= 3)
  assert_rect(tree.committed_frame(dyn_leaf), 0.0, 0.0, 96.0, 20.0)
  // Untouched sibling frames remain intact
  assert_true(tree.committed_frame(sibling_texts[0]) is Some(_))

  // 2. Baseline-aligned parent MUST disqualify fixed overflow:Hidden child from RelayoutBoundary
  let bl_parent = tree.create_node(
    owner=scope,
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_align_items(@style.AlignItems::Baseline),
  )
  let bl_box = tree.create_node(
    owner=scope,
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(80.0), @style.Dimension::px(40.0))
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden)),
  )
  let bl_leaf = tree.create_text_node("B", text_style=ts, owner=scope)
  assert_true(tree.append_child(bl_box, bl_leaf))
  assert_true(tree.append_child(bl_parent, bl_box))
  ignore(
    tree.compute_incremental(
      bl_parent,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_false(tree.is_relayout_boundary(bl_box))

  // 3. High-DPI scale_factor (1.5, 2.0, 3.0) pixel-grid alignment: zero cracks between adjacent fractional flex items
  for sf in [1.5, 2.0, 3.0] {
    // 3 equal flex_grow=1 items in 100px Row (each 33.3333...px)
    let dpi_row = tree.create_node(
      owner=scope,
      style=@style.BoxStyle::default().with_size(
        @style.Dimension::px(100.0),
        @style.Dimension::px(100.0),
      ),
    )
    let i0 = tree.create_node(
      owner=scope,
      style=@style.BoxStyle::default().with_flex_grow(1.0),
    )
    let i1 = tree.create_node(
      owner=scope,
      style=@style.BoxStyle::default().with_flex_grow(1.0),
    )
    let i2 = tree.create_node(
      owner=scope,
      style=@style.BoxStyle::default().with_flex_grow(1.0),
    )
    assert_true(tree.set_children(dpi_row, [i0, i1, i2]))
    ignore(
      tree.compute_incremental(
        dpi_row,
        @style.AvailableSpace::definite(100.0),
        @style.AvailableSpace::definite(100.0),
        solver,
        measurer,
        scale_factor=sf,
      ),
    )
    let r0 = tree.committed_frame(i0).unwrap().rect()
    let r1 = tree.committed_frame(i1).unwrap().rect()
    let r2 = tree.committed_frame(i2).unwrap().rect()
    // Edge-to-edge seamless abutment (zero cracks, zero overlaps)
    assert_approx(r0.x(), 0.0)
    assert_approx(r0.right(), r1.x())
    assert_approx(r1.right(), r2.x())
    assert_approx(r2.right(), 100.0)
    // Every snapped coordinate lies on the 1/sf physical pixel grid
    for coord in [r0.x(), r0.right(), r1.right(), r2.right()] {
      let scaled = coord * sf
      let nearest = scaled.round()
      assert_approx(scaled, nearest, tol=1.0e-6)
    }
    assert_true(tree.remove_node(dpi_row))
  }

  // Dispose OwnerScope -> deterministically unmounts all owned nodes & reactive bindings -> triple clean!
  scope.dispose()
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 self-check: cross margin:auto vs Baseline, order-modified first_baseline, abs Display::None & aspect_ratio intrinsic" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  // 1. Cross-axis margin:auto disqualifies item from Baseline alignment (W3C §9.4),
  //    while non-auto sibling still establishes line baseline & container first_baseline.
  let row_bl = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(100.0))
      .with_align_items(@style.AlignItems::Baseline),
  )
  let auto_m_item = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(20.0))
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::auto(),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
        ),
      ),
  )
  let bl_txt = tree.create_text_node("Base", text_style=ts)
  assert_true(tree.set_children(row_bl, [auto_m_item, bl_txt]))
  ignore(
    tree.compute_incremental(
      row_bl,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  // auto_m_item pushed to bottom (y = 80), bl_txt at y = 0, row_bl baseline = bl_txt baseline (not 80+20)
  assert_rect(tree.committed_frame(auto_m_item), 0.0, 80.0, 40.0, 20.0)
  assert_approx(tree.committed_frame(bl_txt).unwrap().rect().y(), 0.0)
  assert_approx(
    tree.committed_frame(row_bl).unwrap().first_baseline().unwrap(),
    tree.committed_frame(bl_txt).unwrap().first_baseline().unwrap(),
  )

  // 2. Order-modified first_baseline (W3C §8.5): DOM [high(order=2, h=50), low(order=1, h=20)]
  //    With AlignItems::FlexStart, order=1 item is first -> container first_baseline = 20.0 (not 50.0)
  let ord_row = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(60.0))
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let o_high = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(50.0))
      .with_order(2),
  )
  let o_low = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(20.0))
      .with_order(1),
  )
  assert_true(tree.set_children(ord_row, [o_high, o_low]))
  ignore(
    tree.compute_incremental(
      ord_row,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(60.0),
      solver,
      measurer,
    ),
  )
  assert_approx(
    tree.committed_frame(ord_row).unwrap().first_baseline().unwrap(),
    20.0,
  )

  // 3. Position::Absolute + Display::None skipped, plus Position::Absolute with Auto w/h + aspect_ratio=2.0
  //    deriving width from intrinsic child height (0x30 -> 60x30), plus ColumnReverse static fallback!
  let abs_host = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(120.0))
      .with_flex_direction(@style.FlexDirection::ColumnReverse)
      .with_justify_content(@style.JustifyContent::FlexStart)
      .with_align_items(@style.AlignItems::FlexEnd),
  )
  let abs_hidden = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::None)
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(500.0), @style.Dimension::px(500.0)),
  )
  let abs_ar_holder = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_aspect_ratio(Some(2.0)),
  )
  let tall_zero_w = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::zero(),
      @style.Dimension::px(30.0),
    ),
  )
  assert_true(tree.append_child(abs_ar_holder, tall_zero_w))
  assert_true(tree.set_children(abs_host, [abs_hidden, abs_ar_holder]))
  ignore(
    tree.compute_incremental(
      abs_host,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(120.0),
      solver,
      measurer,
    ),
  )
  assert_true(tree.committed_frame(abs_hidden) is None)
  // ColumnReverse FlexStart => bottom (y = 120 - 30 = 90), AlignItems::FlexEnd => right (x = 200 - 60 = 140), size = 60 x 30!
  assert_rect(tree.committed_frame(abs_ar_holder), 140.0, 90.0, 60.0, 30.0)
  // content_size excludes abs_hidden (500x500), equals abs_ar_holder bounds (200x120)
  assert_approx(
    tree.committed_frame(abs_host).unwrap().content_size().width(),
    200.0,
  )
  assert_approx(
    tree.committed_frame(abs_host).unwrap().content_size().height(),
    120.0,
  )

  assert_true(tree.remove_node(row_bl))
  assert_true(tree.remove_node(ord_row))
  assert_true(tree.remove_node(abs_host))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 DEF-04 regression: Position::Absolute Auto w/h text leaf with min_width > imcb_w, offset, min>max, ContentBox, and MeasureCache hit" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  // 1. Direct DEF-04 repro: cb_w = 100, min_width = 200, text "Hello world foo bar" (19*8 = 152px)
  //    Must lay out as single-line 200.0 x 20.0 (NOT wrapped 200.0 x 40.0) with measure_calls() == 1!
  let c1 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(100.0),
      @style.Dimension::px(100.0),
    ),
  )
  let t1 = tree.create_text_node(
    "Hello world foo bar",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_min_width(@style.Dimension::px(200.0)),
  )
  assert_true(tree.append_child(c1, t1))
  ignore(
    tree.compute_incremental(
      c1,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(t1), 0.0, 0.0, 200.0, 20.0)
  assert_eq(measurer.measure_calls(), 1)

  // 2. Single-edge left offset makes imcb_w = 200 - 120 = 80 < min_width = 160
  //    152px text must fit on 1 line at 160.0 x 20.0 with +1 measure call!
  let calls_before_2 = measurer.measure_calls()
  let c2 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(200.0),
      @style.Dimension::px(100.0),
    ),
  )
  let t2 = tree.create_text_node(
    "Hello world foo bar",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_min_width(@style.Dimension::px(160.0))
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::zero(),
          @style.Dimension::auto(),
          @style.Dimension::auto(),
          @style.Dimension::px(120.0),
        ),
      ),
  )
  assert_true(tree.append_child(c2, t2))
  ignore(
    tree.compute_incremental(
      c2,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(t2), 120.0, 0.0, 160.0, 20.0)
  assert_eq(measurer.measure_calls() - calls_before_2, 1)

  // 3. CSS min_width > max_width (min wins) + BoxSizing::ContentBox + padding=10 (h_inset=20)
  //    cb_w = 100, min_width = 160 ContentBox (outer=180), max_width = 100 ContentBox (outer=120)
  //    Effective inner width = 160 >= 152 => single line outer 180.0 x 40.0 with +1 measure call!
  let calls_before_3 = measurer.measure_calls()
  let c3 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(100.0),
      @style.Dimension::px(100.0),
    ),
  )
  let t3 = tree.create_text_node(
    "Hello world foo bar",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_min_width(@style.Dimension::px(160.0))
      .with_max_width(@style.Dimension::px(100.0)),
  )
  assert_true(tree.append_child(c3, t3))
  ignore(
    tree.compute_incremental(
      c3,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(t3), 0.0, 0.0, 180.0, 40.0)
  assert_eq(measurer.measure_calls() - calls_before_3, 1)

  // 4. Short text with min_width <= imcb_w (cb_w=244, min_width=80, "Badge" = 40px)
  //    Must clamp width to 80.0 x 20.0 and hit MeasureCache (+1 measure call)!
  let calls_before_4 = measurer.measure_calls()
  let c4 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(244.0),
      @style.Dimension::px(100.0),
    ),
  )
  let t4 = tree.create_text_node(
    "Badge",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_min_width(@style.Dimension::px(80.0)),
  )
  assert_true(tree.append_child(c4, t4))
  ignore(
    tree.compute_incremental(
      c4,
      @style.AvailableSpace::definite(244.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(t4), 0.0, 0.0, 80.0, 20.0)
  assert_eq(measurer.measure_calls() - calls_before_4, 1)

  // 5. Nested container (Wrap Row) as Position::Absolute with width:Auto, height:Auto, min_width=160 > cb_w=100
  //    Two 70x20 items wrap to 2 lines (h=40) at w=100, but fit on 1 line (h=20) at min_width=160!
  let c5 = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(100.0),
      @style.Dimension::px(100.0),
    ),
  )
  let abs_wrap = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_flex_wrap(@style.FlexWrap::Wrap)
      .with_min_width(@style.Dimension::px(160.0)),
  )
  let w_a = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(70.0),
      @style.Dimension::px(20.0),
    ),
  )
  let w_b = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(70.0),
      @style.Dimension::px(20.0),
    ),
  )
  assert_true(tree.set_children(abs_wrap, [w_a, w_b]))
  assert_true(tree.append_child(c5, abs_wrap))
  ignore(
    tree.compute_incremental(
      c5,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect(tree.committed_frame(abs_wrap), 0.0, 0.0, 160.0, 20.0)

  assert_true(tree.remove_node(c1))
  assert_true(tree.remove_node(c2))
  assert_true(tree.remove_node(c3))
  assert_true(tree.remove_node(c4))
  assert_true(tree.remove_node(c5))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "M-02 DEF-05 regression: Auto-width Row/Column consistent parent_width across sizing, baseline, text MeasureCache, and definite-width non-regression" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::default()
    .with_font_size(16.0)
    .with_line_height(@text.LineHeight::px(20.0))

  // 1. DEF-05a: Auto-width Row(AlignItems::Baseline) > [Box(100x60, pad.top=20%) > Text("A"), Text("B")]
  //    Container width is Auto (node_inner_w == None), so % padding on Box resolves consistently to 0.0 across
  //    ALL stages: Box.padding.top == 0.0, box0_y + box0_bl == row_bl == tb_y + tb_bl!
  let row_bl = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Row)
      .with_align_items(@style.AlignItems::Baseline),
  )
  let box0 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(60.0))
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::percent(0.2),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      )
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let ta = tree.create_text_node("A", text_style=ts)
  let tb = tree.create_text_node("B", text_style=ts)
  assert_true(tree.append_child(box0, ta))
  assert_true(tree.set_children(row_bl, [box0, tb]))
  ignore(
    tree.compute_incremental(
      row_bl,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  let f_row_bl = tree.committed_frame(row_bl).unwrap()
  let f_box0 = tree.committed_frame(box0).unwrap()
  let f_tb = tree.committed_frame(tb).unwrap()
  let rbl = f_row_bl.first_baseline().unwrap()
  assert_approx(f_box0.padding().top(), 0.0)
  assert_approx(f_box0.rect().y() + f_box0.first_baseline().unwrap(), rbl)
  assert_approx(f_tb.rect().y() + f_tb.first_baseline().unwrap(), rbl)
  assert_eq(measurer.measure_calls(), 2)

  // 2. DEF-05b: Auto-width Row > Text("Hello world", padding=20%)
  //    Consistent parent_width=None => padding=0.0 across sizing & PerformLayout,
  //    outer=88x20, content_size=(88, 20), and single MeasureCache hit (+1 call)!
  let calls_before_5b = measurer.measure_calls()
  let row_txt = tree.create_node(
    style=@style.BoxStyle::default().with_align_items(
      @style.AlignItems::FlexStart,
    ),
  )
  let txt_pct = tree.create_text_node(
    "Hello world",
    text_style=ts,
    style=@style.BoxStyle::default().with_padding(
      @style.LengthPercentageEdges::uniform(
        @style.LengthPercentage::percent(0.2),
      ),
    ),
  )
  assert_true(tree.append_child(row_txt, txt_pct))
  ignore(
    tree.compute_incremental(
      row_txt,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  let f_tp = tree.committed_frame(txt_pct).unwrap()
  assert_rect(Some(f_tp), 0.0, 0.0, 88.0, 20.0)
  assert_approx(f_tp.padding().left(), 0.0)
  assert_approx(f_tp.content_size().width(), 88.0)
  assert_approx(f_tp.content_size().height(), 20.0)
  assert_eq(measurer.measure_calls() - calls_before_5b, 1)

  // 3. Column(width: Auto) with % border + % padding text leaf and nested child box
  let calls_before_col = measurer.measure_calls()
  let col_auto = tree.create_node(
    style=@style.BoxStyle::default()
      .with_flex_direction(@style.FlexDirection::Column)
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let col_txt = tree.create_text_node(
    "Hello world",
    text_style=ts,
    style=@style.BoxStyle::default()
      .with_padding(
        @style.LengthPercentageEdges::uniform(
          @style.LengthPercentage::percent(0.15),
        ),
      )
      .with_border(
        @style.LengthPercentageEdges::uniform(
          @style.LengthPercentage::percent(0.05),
        ),
      ),
  )
  assert_true(tree.append_child(col_auto, col_txt))
  ignore(
    tree.compute_incremental(
      col_auto,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  let f_ct = tree.committed_frame(col_txt).unwrap()
  assert_rect(Some(f_ct), 0.0, 0.0, 88.0, 20.0)
  assert_approx(f_ct.padding().left(), 0.0)
  assert_approx(f_ct.border().left(), 0.0)
  assert_approx(f_ct.content_size().width(), 88.0)
  assert_approx(f_ct.content_size().height(), 20.0)
  assert_eq(measurer.measure_calls() - calls_before_col, 1)

  // 4. Non-regression: Definite-width Row (width=200, AlignItems::Baseline) with % padding child box
  //    AND grandchildren inside Auto-width parent's definite-size child still resolve % against child's inner width!
  let def_row = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_align_items(@style.AlignItems::Baseline),
  )
  let def_box = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(60.0))
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::percent(0.1),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      )
      .with_align_items(@style.AlignItems::FlexStart),
  )
  let def_ta = tree.create_text_node("A", text_style=ts)
  let def_tb = tree.create_text_node("B", text_style=ts)
  assert_true(tree.append_child(def_box, def_ta))
  assert_true(tree.set_children(def_row, [def_box, def_tb]))
  ignore(
    tree.compute_incremental(
      def_row,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  let f_dr = tree.committed_frame(def_row).unwrap()
  let f_db = tree.committed_frame(def_box).unwrap()
  let f_dtb = tree.committed_frame(def_tb).unwrap()
  // 10% of definite 200 = 20px padding.top! And baselines MUST align identically!
  assert_approx(f_db.padding().top(), 20.0)
  assert_approx(
    f_db.rect().y() + f_db.first_baseline().unwrap(),
    f_dr.first_baseline().unwrap(),
  )
  assert_approx(
    f_dtb.rect().y() + f_dtb.first_baseline().unwrap(),
    f_dr.first_baseline().unwrap(),
  )
  assert_approx(f_dtb.rect().y(), 20.0)

  assert_true(tree.remove_node(row_bl))
  assert_true(tree.remove_node(row_txt))
  assert_true(tree.remove_node(col_auto))
  assert_true(tree.remove_node(def_row))
  assert_triple_clean(tree, rt, measurer)
}

///|
test "REQ-06 regression: flex_grow avoids double rounding so 3-way equal split matches single division and closes cleanly" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @flex.FlexSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  for vw in [7.0, 148.0] {
    let row = tree.create_node(
      style=@style.BoxStyle::default()
        .with_flex_direction(@style.FlexDirection::Row)
        .with_size(@style.Dimension::px(vw), @style.Dimension::px(20.0)),
    )
    let items : Array[@geom.LayoutNodeId] = []
    for _i = 0; _i < 3; _i = _i + 1 {
      items.push(
        tree.create_node(
          style=@style.BoxStyle::default()
            .with_flex_grow(1.0)
            .with_flex_basis(@style.Dimension::px(0.0)),
        ),
      )
    }
    assert_true(tree.set_children(row, items))
    // Unrounded layout: each item's width must equal `vw / 3.0` (single division, no double rounding).
    ignore(
      tree.compute_incremental(
        row,
        @style.AvailableSpace::definite(vw),
        @style.AvailableSpace::definite(20.0),
        solver,
        measurer,
      ),
    )
    let f0 = tree.committed_frame(items[0]).unwrap()
    let f2 = tree.committed_frame(items[2]).unwrap()
    assert_eq(f0.rect().width(), vw / 3.0)
    assert_eq(f2.rect().x() + f2.rect().width(), vw)
    // Also verify high-DPI 1.5x closure against parent right edge.
    ignore(
      tree.compute_incremental(
        row,
        @style.AvailableSpace::definite(vw),
        @style.AvailableSpace::definite(20.0),
        solver,
        measurer,
        scale_factor=1.5,
      ),
    )
    let f_row_hi = tree.committed_frame(row).unwrap()
    let f2_hi = tree.committed_frame(items[2]).unwrap()
    assert_eq(
      ((f2_hi.rect().x() + f2_hi.rect().width()) * 1.5).round(),
      (f_row_hi.rect().width() * 1.5).round(),
    )
    assert_true(tree.remove_node(row))
  }
  assert_triple_clean(tree, rt, measurer)
}
