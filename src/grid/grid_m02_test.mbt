///|
test "M-02 E2E: indefinite fr back-derivation clamped by min/max width and height re-solves tracks" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // Case A: min_width=300 clamps back-derived 90px up to 300px -> [1fr, 2fr] becomes [100, 200]
  let root_min = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_min_width(@style.Dimension::px(300.0))
      .with_grid_template_columns([
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(2.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(40.0)]),
  )
  let a0 = tree.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(30.0)),
  )
  let a1 = tree.create_node()
  assert_true(tree.set_children(root_min, [a0, a1]))
  ignore(
    tree.compute_incremental(
      root_min,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(root_min), 0.0, 0.0, 300.0, 40.0)
  assert_rect_near(tree.committed_frame(a0), 0.0, 0.0, 30.0, 40.0)
  assert_rect_near(tree.committed_frame(a1), 100.0, 0.0, 200.0, 40.0)

  // Case B: max_width=240 clamps back-derived 300px down to 240px -> col0 freezes at 100, col1 gets 140
  let root_max = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_max_width(@style.Dimension::px(240.0))
      .with_grid_template_columns([
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(2.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(40.0)]),
  )
  let b0 = tree.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(100.0)),
  )
  let b1 = tree.create_node()
  assert_true(tree.set_children(root_max, [b0, b1]))
  ignore(
    tree.compute_incremental(
      root_max,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(root_max), 0.0, 0.0, 240.0, 40.0)
  assert_rect_near(tree.committed_frame(b0), 0.0, 0.0, 100.0, 40.0)
  assert_rect_near(tree.committed_frame(b1), 100.0, 0.0, 140.0, 40.0)

  // Case C: max_width=500 with small 40px content under MaxContent must NOT inflate to 500px
  let root_no_inflate = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_max_width(@style.Dimension::px(500.0))
      .with_grid_template_columns([
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(1.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(30.0)]),
  )
  let c0 = tree.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(40.0)),
  )
  let c1 = tree.create_node()
  assert_true(tree.set_children(root_no_inflate, [c0, c1]))
  ignore(
    tree.compute_incremental(
      root_no_inflate,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(root_no_inflate), 0.0, 0.0, 80.0, 30.0)
  assert_rect_near(tree.committed_frame(c1), 40.0, 0.0, 40.0, 30.0)

  // Case D: Row axis min_height=200 stretches Auto rows under AlignContent::Stretch and re-solves fr rows
  let root_row_min = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_min_height(@style.Dimension::px(200.0))
      .with_align_content(@style.AlignContent::Stretch)
      .with_grid_template_columns([@style.GridTrackSize::px(100.0)])
      .with_grid_template_rows([
        @style.GridTrackSize::auto(),
        @style.GridTrackSize::auto(),
      ]),
  )
  let r0 = tree.create_node(
    style=@style.BoxStyle::default().with_height(@style.Dimension::px(30.0)),
  )
  let r1 = tree.create_node(
    style=@style.BoxStyle::default().with_height(@style.Dimension::px(30.0)),
  )
  assert_true(tree.set_children(root_row_min, [r0, r1]))
  ignore(
    tree.compute_incremental(
      root_row_min,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(500.0),
      solver,
      measurer,
    ),
  )
  // Two Auto rows of 30px stretched to min_height=200 -> 100px each
  assert_rect_near(tree.committed_frame(root_row_min), 0.0, 0.0, 100.0, 200.0)
  assert_rect_near(tree.committed_frame(r0), 0.0, 0.0, 100.0, 30.0)
  assert_rect_near(tree.committed_frame(r1), 0.0, 100.0, 100.0, 30.0)

  // Case E: Row axis max_height=150 clamps back-derived [1fr, 2fr] rows (180 -> 150 -> [60, 90])
  let root_row_max = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_max_height(@style.Dimension::px(150.0))
      .with_grid_template_columns([@style.GridTrackSize::px(100.0)])
      .with_grid_template_rows([
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(2.0),
      ]),
  )
  let rm0 = tree.create_node(
    style=@style.BoxStyle::default().with_height(@style.Dimension::px(60.0)),
  )
  let rm1 = tree.create_node()
  assert_true(tree.set_children(root_row_max, [rm0, rm1]))
  ignore(
    tree.compute_incremental(
      root_row_max,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(root_row_max), 0.0, 0.0, 100.0, 150.0)
  assert_rect_near(tree.committed_frame(rm0), 0.0, 0.0, 100.0, 60.0)
  assert_rect_near(tree.committed_frame(rm1), 0.0, 60.0, 100.0, 90.0)

  assert_true(tree.remove_node(root_min))
  assert_true(tree.remove_node(root_max))
  assert_true(tree.remove_node(root_no_inflate))
  assert_true(tree.remove_node(root_row_min))
  assert_true(tree.remove_node(root_row_max))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E: spanning items across multiple fr tracks distribute min contribution by fr ratio (W3C §11.5 Step 4)" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // [1fr, 2fr] with span-2 150px item under MinContent -> [50, 100]
  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_template_columns([
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(2.0),
      ])
      .with_grid_template_rows([
        @style.GridTrackSize::px(20.0),
        @style.GridTrackSize::px(20.0),
      ]),
  )
  let span_item = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(150.0))
      .with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(1),
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::span(2),
        ),
      ),
  )
  let probe0 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(2),
        @style.GridLine::index(1),
      ),
    ),
  )
  let probe1 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(2),
        @style.GridLine::index(2),
      ),
    ),
  )
  assert_true(tree.set_children(root, [span_item, probe0, probe1]))
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::min_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(root), 0.0, 0.0, 150.0, 40.0)
  assert_rect_near(tree.committed_frame(probe0), 0.0, 20.0, 50.0, 20.0)
  assert_rect_near(tree.committed_frame(probe1), 50.0, 20.0, 100.0, 20.0)

  // [50px, 1fr, 3fr] with gap=10 and span-3 270px item in constrained 200px container:
  // fixed=50, gaps=20 -> extra=200 split 1:3 -> [50, 50, 150] (base_size prevents collapse)
  let root2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_width(@style.Dimension::px(200.0))
      .with_column_gap(@style.LengthPercentage::px(10.0))
      .with_grid_template_columns([
        @style.GridTrackSize::px(50.0),
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(3.0),
      ])
      .with_grid_template_rows([
        @style.GridTrackSize::px(20.0),
        @style.GridTrackSize::px(20.0),
      ]),
  )
  let span3 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(270.0))
      .with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(1),
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::span(3),
        ),
      ),
  )
  let q0 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(2),
        @style.GridLine::index(1),
      ),
    ),
  )
  let q1 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(2),
        @style.GridLine::index(2),
      ),
    ),
  )
  let q2 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(2),
        @style.GridLine::index(3),
      ),
    ),
  )
  assert_true(tree.set_children(root2, [span3, q0, q1, q2]))
  ignore(
    tree.compute_incremental(
      root2,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(q0), 0.0, 20.0, 50.0, 20.0)
  assert_rect_near(tree.committed_frame(q1), 60.0, 20.0, 50.0, 20.0)
  assert_rect_near(tree.committed_frame(q2), 120.0, 20.0, 150.0, 20.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.remove_node(root2))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E: mixed track types (Px, Percent, Fr, MinMax, Auto, MinContent, MaxContent, Repeat) and indefinite Percent/gap re-resolve" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::new(
    font_size=16.0,
    line_height=@text.LineHeight::px(20.0),
  )

  // Definite 600px container with all 8 track sizing variants + percent gap (5% = 30px? use 1% = 6px)
  // 8 columns (7 gaps * 6px = 42px):
  // col0: Px(40) = 40
  // col1: Percent(0.1) = 60
  // col2: MinContent ("aa bbbb" -> longest word "bbbb" = 4*8 = 32)
  // col3: MaxContent ("aa bbbb" -> 7*8 = 56)
  // col4: Auto (item width 50 -> 50)
  // col5: MinMax(Px(20), Px(70)) -> maximized to 70
  // col6..7: Repeat(2, [Fr(1.0)]) -> remaining = 600 - 42 - (40+60+32+56+50+70) = 250 -> 125 each!
  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(600.0), @style.Dimension::px(100.0))
      .with_column_gap(@style.LengthPercentage::percent(0.01))
      .with_grid_template_columns([
        @style.GridTrackSize::px(40.0),
        @style.GridTrackSize::percent(0.1),
        @style.GridTrackSize::min_content(),
        @style.GridTrackSize::max_content(),
        @style.GridTrackSize::auto(),
        @style.GridTrackSize::minmax(
          @style.GridMinTrack::px(20.0),
          @style.GridMaxTrack::px(70.0),
        ),
        @style.GridTrackSize::repeat(2, [@style.GridTrackSize::fr(1.0)]),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(40.0)]),
  )
  let c0 = tree.create_node()
  let c1 = tree.create_node()
  let c2 = tree.create_text_node("aa bbbb", text_style=ts)
  let c3 = tree.create_text_node("aa bbbb", text_style=ts)
  let c4 = tree.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(50.0)),
  )
  let c5 = tree.create_node()
  let c6 = tree.create_node()
  let c7 = tree.create_node()
  assert_true(tree.set_children(root, [c0, c1, c2, c3, c4, c5, c6, c7]))
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(600.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(c0), 0.0, 0.0, 40.0, 40.0)
  assert_rect_near(tree.committed_frame(c1), 46.0, 0.0, 60.0, 40.0)
  assert_rect_near(tree.committed_frame(c2), 112.0, 0.0, 32.0, 40.0)
  assert_rect_near(tree.committed_frame(c3), 150.0, 0.0, 56.0, 40.0)
  assert_rect_near(tree.committed_frame(c4), 212.0, 0.0, 50.0, 40.0)
  assert_rect_near(tree.committed_frame(c5), 268.0, 0.0, 70.0, 40.0)
  assert_rect_near(tree.committed_frame(c6), 344.0, 0.0, 125.0, 40.0)
  assert_rect_near(tree.committed_frame(c7), 475.0, 0.0, 125.0, 40.0)

  // Indefinite width container with Percent column track + Percent column_gap: single bounded re-resolve
  // Pass 1 (indefinite): Percent(0.25) falls back to Auto (item=40), Px(160)=160, gap=0 -> raw=200
  // Pass 2 (bounded re-resolve against 200): Percent(0.25)=50, Px(160)=160, gap=10%(200)=20 -> total=230
  let indef = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_column_gap(@style.LengthPercentage::percent(0.1))
      .with_grid_template_columns([
        @style.GridTrackSize::percent(0.25),
        @style.GridTrackSize::px(160.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(30.0)]),
  )
  let p0 = tree.create_node(
    style=@style.BoxStyle::default().with_width(@style.Dimension::px(40.0)),
  )
  let p1 = tree.create_node()
  assert_true(tree.set_children(indef, [p0, p1]))
  ignore(
    tree.compute_incremental(
      indef,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(indef), 0.0, 0.0, 230.0, 30.0)
  assert_rect_near(tree.committed_frame(p0), 0.0, 0.0, 40.0, 30.0)
  assert_rect_near(tree.committed_frame(p1), 70.0, 0.0, 160.0, 30.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.remove_node(indef))
  ignore(tree.release_retired_shaped_texts(measurer))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E: spanning 2, 3, and 4 intrinsic tracks ascending with finite growth_limit and overflow distinction" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // 4 columns with gap=10:
  // col0: minmax(auto, 40px), col1: minmax(auto, 60px), col2: auto, col3: auto
  // row0: span=1 at col1 width 60px -> fills col1 up to its 60px finite limit
  // row1: span=2 over [0,1] width 110px (gap=10 -> base_sum=70, extra=40; col1 capped at 60, col0 takes 40)
  // row2: span=3 over [1,2,3] width 220px (2 gaps=20 -> base_sum=80, extra=140; col1 fixed max=60, col2 & col3 split +70 each)
  // row3: span=4 over [0,1,2,3] width 360px (3 gaps=30 -> base_sum=270, extra=90; col0 & col1 fixed max, col2 & col3 split +45 each)
  // Final tracks: col0=40, col1=60, col2=115, col3=115 -> total = 40+60+115+115 + 30 = 360!
  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_column_gap(@style.LengthPercentage::px(10.0))
      .with_grid_template_columns([
        @style.GridTrackSize::minmax(
          @style.GridMinTrack::auto(),
          @style.GridMaxTrack::px(40.0),
        ),
        @style.GridTrackSize::minmax(
          @style.GridMinTrack::auto(),
          @style.GridMaxTrack::px(60.0),
        ),
        @style.GridTrackSize::auto(),
        @style.GridTrackSize::auto(),
      ])
      .with_grid_template_rows([
        @style.GridTrackSize::px(20.0),
        @style.GridTrackSize::px(20.0),
        @style.GridTrackSize::px(20.0),
        @style.GridTrackSize::px(20.0),
        @style.GridTrackSize::px(20.0),
      ]),
  )
  let s1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(60.0))
      .with_grid_placement(
        @style.GridPlacement::row_col(
          @style.GridLine::index(1),
          @style.GridLine::index(2),
        ),
      ),
  )
  let s2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(110.0))
      .with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(2),
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::span(2),
        ),
      ),
  )
  let s3 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(220.0))
      .with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(3),
          column_start=@style.GridLine::index(2),
          column_end=@style.GridLine::span(3),
        ),
      ),
  )
  let s4 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(360.0))
      .with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(4),
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::span(4),
        ),
      ),
  )
  let p0 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(5),
        @style.GridLine::index(1),
      ),
    ),
  )
  let p1 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(5),
        @style.GridLine::index(2),
      ),
    ),
  )
  let p2 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(5),
        @style.GridLine::index(3),
      ),
    ),
  )
  let p3 = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(5),
        @style.GridLine::index(4),
      ),
    ),
  )
  // Deliberately supply span items in descending DOM order (s4, s3, s2, s1)
  // to verify W3C §11.5 processes span=1, 2, 3, 4 in ascending order!
  assert_true(tree.set_children(root, [s4, s3, s2, s1, p0, p1, p2, p3]))
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::max_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(root), 0.0, 0.0, 360.0, 100.0)
  assert_rect_near(tree.committed_frame(p0), 0.0, 80.0, 40.0, 20.0)
  assert_rect_near(tree.committed_frame(p1), 50.0, 80.0, 60.0, 20.0)
  assert_rect_near(tree.committed_frame(p2), 120.0, 80.0, 115.0, 20.0)
  assert_rect_near(tree.committed_frame(p3), 245.0, 80.0, 115.0, 20.0)

  // CSS Grid §6.6 overflow distinction:
  // overflow=Hidden on Auto track -> min_contrib=0 (under MinContent collapses to 0)
  // overflow=Hidden on MinContent track -> min_content_contrib still protects width (80px)
  let ov_grid = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_template_columns([
        @style.GridTrackSize::auto(),
        @style.GridTrackSize::min_content(),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(20.0)]),
  )
  let hidden_in_auto = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(80.0))
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden)),
  )
  let hidden_in_minc = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(80.0))
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Scroll)),
  )
  assert_true(tree.set_children(ov_grid, [hidden_in_auto, hidden_in_minc]))
  ignore(
    tree.compute_incremental(
      ov_grid,
      @style.AvailableSpace::min_content(),
      @style.AvailableSpace::max_content(),
      solver,
      measurer,
    ),
  )
  // Under MinContent: Auto track takes min_contrib=0, MinContent track takes min_content_contrib=80
  assert_rect_near(tree.committed_frame(ov_grid), 0.0, 0.0, 80.0, 20.0)
  assert_rect_near(tree.committed_frame(hidden_in_minc), 0.0, 0.0, 80.0, 20.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.remove_node(ov_grid))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E: all 6 JustifyContent and all 7 AlignContent track distribution modes plus single-track and negative-free-space edge cases" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // Container 200x200, 2 tracks of 40px each (total 80px, free=120px)
  let check_justify = fn(
    mode : @style.JustifyContent,
    exp_x0 : Double,
    exp_x1 : Double,
  ) -> Unit raise {
    let g = tree.create_node(
      style=@style.BoxStyle::default()
        .with_display(@style.Display::Grid)
        .with_size(@style.Dimension::px(200.0), @style.Dimension::px(40.0))
        .with_justify_content(mode)
        .with_grid_template_columns([
          @style.GridTrackSize::px(40.0),
          @style.GridTrackSize::px(40.0),
        ])
        .with_grid_template_rows([@style.GridTrackSize::px(40.0)]),
    )
    let a = tree.create_node()
    let b = tree.create_node()
    assert_true(tree.set_children(g, [a, b]))
    ignore(
      tree.compute_incremental(
        g,
        @style.AvailableSpace::definite(200.0),
        @style.AvailableSpace::definite(40.0),
        solver,
        measurer,
      ),
    )
    assert_rect_near(tree.committed_frame(a), exp_x0, 0.0, 40.0, 40.0)
    assert_rect_near(tree.committed_frame(b), exp_x1, 0.0, 40.0, 40.0)
    assert_true(tree.remove_node(g))
  }

  check_justify(@style.JustifyContent::FlexStart, 0.0, 40.0)
  check_justify(@style.JustifyContent::FlexEnd, 120.0, 160.0)
  check_justify(@style.JustifyContent::Center, 60.0, 100.0)
  check_justify(@style.JustifyContent::SpaceBetween, 0.0, 160.0)
  check_justify(@style.JustifyContent::SpaceAround, 30.0, 130.0)
  check_justify(@style.JustifyContent::SpaceEvenly, 40.0, 120.0)

  let check_align_content = fn(
    mode : @style.AlignContent,
    exp_y0 : Double,
    exp_h0 : Double,
    exp_y1 : Double,
    exp_h1 : Double,
  ) -> Unit raise {
    let g = tree.create_node(
      style=@style.BoxStyle::default()
        .with_display(@style.Display::Grid)
        .with_size(@style.Dimension::px(40.0), @style.Dimension::px(200.0))
        .with_align_content(mode)
        .with_grid_template_columns([@style.GridTrackSize::px(40.0)])
        .with_grid_template_rows([
          @style.GridTrackSize::auto(),
          @style.GridTrackSize::auto(),
        ]),
    )
    let a = tree.create_node(
      style=@style.BoxStyle::default().with_min_height(
        @style.Dimension::px(40.0),
      ),
    )
    let b = tree.create_node(
      style=@style.BoxStyle::default().with_min_height(
        @style.Dimension::px(40.0),
      ),
    )
    assert_true(tree.set_children(g, [a, b]))
    ignore(
      tree.compute_incremental(
        g,
        @style.AvailableSpace::definite(40.0),
        @style.AvailableSpace::definite(200.0),
        solver,
        measurer,
      ),
    )
    assert_rect_near(tree.committed_frame(a), 0.0, exp_y0, 40.0, exp_h0)
    assert_rect_near(tree.committed_frame(b), 0.0, exp_y1, 40.0, exp_h1)
    assert_true(tree.remove_node(g))
  }

  // Stretch expands Auto rows to 100px each; others keep 40px and distribute 120px free space
  check_align_content(@style.AlignContent::Stretch, 0.0, 100.0, 100.0, 100.0)
  check_align_content(@style.AlignContent::FlexStart, 0.0, 40.0, 40.0, 40.0)
  check_align_content(@style.AlignContent::FlexEnd, 120.0, 40.0, 160.0, 40.0)
  check_align_content(@style.AlignContent::Center, 60.0, 40.0, 100.0, 40.0)
  check_align_content(@style.AlignContent::SpaceBetween, 0.0, 40.0, 160.0, 40.0)
  check_align_content(@style.AlignContent::SpaceAround, 30.0, 40.0, 130.0, 40.0)
  check_align_content(@style.AlignContent::SpaceEvenly, 40.0, 40.0, 120.0, 40.0)

  // Single-track SpaceBetween (falls back to 0) vs SpaceAround/SpaceEvenly (centered at 80)
  let single = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(200.0), @style.Dimension::px(200.0))
      .with_justify_content(@style.JustifyContent::SpaceEvenly)
      .with_align_content(@style.AlignContent::SpaceBetween)
      .with_grid_template_columns([@style.GridTrackSize::px(40.0)])
      .with_grid_template_rows([@style.GridTrackSize::px(40.0)]),
  )
  let sc = tree.create_node()
  assert_true(tree.set_children(single, [sc]))
  ignore(
    tree.compute_incremental(
      single,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(200.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(sc), 80.0, 0.0, 40.0, 40.0)

  // Negative free space (tracks total 140px in 100px container): extra_gap clamped >= 0, no overlap
  let neg = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(40.0))
      .with_justify_content(@style.JustifyContent::SpaceBetween)
      .with_grid_template_columns([
        @style.GridTrackSize::px(70.0),
        @style.GridTrackSize::px(70.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(40.0)]),
  )
  let n0 = tree.create_node()
  let n1 = tree.create_node()
  assert_true(tree.set_children(neg, [n0, n1]))
  ignore(
    tree.compute_incremental(
      neg,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(40.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(n0), 0.0, 0.0, 70.0, 40.0)
  assert_rect_near(tree.committed_frame(n1), 70.0, 0.0, 70.0, 40.0)

  assert_true(tree.remove_node(single))
  assert_true(tree.remove_node(neg))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E (R-03): multiline wrapping text expands Auto row height and hits MeasureCache across passes" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::new(
    font_size=16.0,
    line_height=@text.LineHeight::px(20.0),
  )

  // "one two three four five six": each ASCII char = 8px
  // Under 100px width:
  //   Line 1: "one two" (7*8 = 56px; + " three" = 104 > 100 -> wrap)
  //   Line 2: "three four" (10*8 = 80px; + " five" = 120 > 100 -> wrap)
  //   Line 3: "five six" (8*8 = 64px)
  // Total height = 3 * 20 = 60px!
  let text_str = "one two three four five six"

  // Scenario 1: Fixed [100px] column + [Auto] row -> strictly 1 measure call total!
  // (0 in col pass, 1 in row pass with MaxContent height, 0 in PerformLayout -> MeasureCache hit!)
  let g1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_template_columns([@style.GridTrackSize::px(100.0)])
      .with_grid_template_rows([@style.GridTrackSize::auto()]),
  )
  let t1 = tree.create_text_node(text_str, text_style=ts)
  assert_true(tree.set_children(g1, [t1]))
  let r1 = tree.compute_incremental(
    g1,
    @style.AvailableSpace::definite(400.0),
    @style.AvailableSpace::definite(400.0),
    solver,
    measurer,
  )
  assert_rect_near(tree.committed_frame(g1), 0.0, 0.0, 100.0, 60.0)
  assert_rect_near(tree.committed_frame(t1), 0.0, 0.0, 100.0, 60.0)
  assert_eq(measurer.measure_calls(), 1)
  assert_eq(r1.stats.text_measure_calls, 1)

  // Static rerun -> 0 additional measures
  ignore(
    tree.compute_incremental(
      g1,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(400.0),
      solver,
      measurer,
    ),
  )
  assert_eq(measurer.measure_calls(), 1)

  // Scenario 2: Definite 100px container with [1fr] column + [Auto] row:
  // Col pass only needs MinContent (1 call), Row pass measures Definite(100) (1 call),
  // PerformLayout hits MeasureCache (0 calls) -> strictly 2 calls for t2!
  let calls_before_g2 = measurer.measure_calls()
  let g2 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_width(@style.Dimension::px(100.0))
      .with_grid_template_columns([@style.GridTrackSize::fr(1.0)])
      .with_grid_template_rows([@style.GridTrackSize::auto()]),
  )
  let t2 = tree.create_text_node(text_str, text_style=ts)
  assert_true(tree.set_children(g2, [t2]))
  ignore(
    tree.compute_incremental(
      g2,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(400.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(g2), 0.0, 0.0, 100.0, 60.0)
  assert_rect_near(tree.committed_frame(t2), 0.0, 0.0, 100.0, 60.0)
  assert_eq(measurer.measure_calls() - calls_before_g2, 2)

  assert_true(tree.remove_node(g1))
  assert_true(tree.remove_node(g2))
  ignore(tree.release_retired_shaped_texts(measurer))
  assert_eq(measurer.active_shaped_count(), 0)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E (R-04): Baseline group row expansion, alignment, container first_baseline propagation, fallback, and empty grid" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // font_size=16, line_height=20 -> first_baseline=14
  let ts_small = @text.TextStyle::new(
    font_size=16.0,
    line_height=@text.LineHeight::px(20.0),
  )
  // font_size=32, line_height=40 -> first_baseline=28
  let ts_large = @text.TextStyle::new(
    font_size=32.0,
    line_height=@text.LineHeight::px(40.0),
  )

  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::px(5.0),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      )
      .with_align_items(@style.AlignItems::Baseline)
      .with_grid_template_columns([
        @style.GridTrackSize::px(100.0),
        @style.GridTrackSize::px(100.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::auto()]),
  )
  // Item A: margin_top=20, height=40, first_baseline=28 -> ascent = 48, descent = 12
  let item_a = tree.create_text_node(
    "A",
    text_style=ts_large,
    style=@style.BoxStyle::default().with_margin(
      @style.DimensionEdges::new(
        @style.Dimension::px(20.0),
        @style.Dimension::zero(),
        @style.Dimension::zero(),
        @style.Dimension::zero(),
      ),
    ),
  )
  // Item B: padding_bottom=30, height=50, first_baseline=14, mb=10 -> ascent = 14, descent = 46
  let item_b = tree.create_text_node(
    "B",
    text_style=ts_small,
    style=@style.BoxStyle::default()
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::px(30.0),
          @style.LengthPercentage::zero(),
        ),
      )
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::zero(),
          @style.Dimension::zero(),
          @style.Dimension::px(10.0),
          @style.Dimension::zero(),
        ),
      ),
  )
  assert_true(tree.set_children(root, [item_a, item_b]))

  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(400.0),
      solver,
      measurer,
    ),
  )

  // row height = 48 + 46 = 94; root height = pad_top(5) + 94 = 99
  // root first_baseline = row_y(5) + row_max_ascent(48) = 53
  let rf = tree.committed_frame(root).unwrap()
  assert_near(rf.rect().height(), 99.0)
  assert_near(rf.first_baseline().unwrap(), 53.0)
  // Both items have baselines at y = 53.0:
  // item_a: y = 5 + 48 - 28 = 25, baseline = 25 + 28 = 53
  // item_b: y = 5 + 48 - 14 = 39, baseline = 39 + 14 = 53
  assert_rect_near(tree.committed_frame(item_a), 0.0, 25.0, 100.0, 40.0)
  assert_rect_near(tree.committed_frame(item_b), 100.0, 39.0, 100.0, 50.0)

  // Fallback first_baseline when no item is Baseline-aligned: ordered by (row_start, col_start)
  let fb_grid = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_align_items(@style.AlignItems::FlexStart)
      .with_grid_template_columns([
        @style.GridTrackSize::px(80.0),
        @style.GridTrackSize::px(80.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(50.0)]),
  )
  // Put col2 item first in DOM, col1 item second -> fallback must pick (row 0, col 0)!
  let second_col = tree.create_node(
    style=@style.BoxStyle::default()
      .with_height(@style.Dimension::px(40.0))
      .with_grid_placement(
        @style.GridPlacement::row_col(
          @style.GridLine::index(1),
          @style.GridLine::index(2),
        ),
      ),
  )
  let first_col = tree.create_text_node(
    "Hi",
    text_style=ts_small,
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(1),
        @style.GridLine::index(1),
      ),
    ),
  )
  assert_true(tree.set_children(fb_grid, [second_col, first_col]))
  ignore(
    tree.compute_incremental(
      fb_grid,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  assert_near(
    tree.committed_frame(fb_grid).unwrap().first_baseline().unwrap(),
    14.0,
  )

  // Empty grid -> first_baseline == None
  let empty = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(50.0), @style.Dimension::px(50.0)),
  )
  ignore(
    tree.compute_incremental(
      empty,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_true(tree.committed_frame(empty).unwrap().first_baseline() is None)

  assert_true(tree.remove_node(root))
  assert_true(tree.remove_node(fb_grid))
  assert_true(tree.remove_node(empty))
  ignore(tree.release_retired_shaped_texts(measurer))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E (R-04): 5 block alignments, margin:auto precedence, BoxSizing, aspect_ratio, and overflow content_size" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // 1. All 5 align_self modes + margin:auto precedence
  let g = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_grid_template_columns([
        @style.GridTrackSize::repeat(6, [@style.GridTrackSize::px(100.0)]),
      ])
      .with_grid_template_rows([@style.GridTrackSize::px(100.0)]),
  )
  let i_stretch = tree.create_node(
    style=@style.BoxStyle::default().with_align_self(@style.AlignSelf::Stretch),
  )
  let i_start = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(30.0))
      .with_align_self(@style.AlignSelf::FlexStart),
  )
  let i_end = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(30.0))
      .with_align_self(@style.AlignSelf::FlexEnd),
  )
  let i_center = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(30.0))
      .with_align_self(@style.AlignSelf::Center),
  )
  // Both horizontal and vertical margin: auto overrides AlignSelf::FlexEnd -> centered at (+30, +35)
  let i_mauto_center = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(30.0))
      .with_align_self(@style.AlignSelf::FlexEnd)
      .with_margin(@style.DimensionEdges::auto()),
  )
  // Single-side margin_left: auto, margin_top: auto -> pushed to bottom-right (+60, +70)
  let i_mauto_push = tree.create_node(
    style=@style.BoxStyle::default()
      .with_size(@style.Dimension::px(40.0), @style.Dimension::px(30.0))
      .with_align_self(@style.AlignSelf::FlexStart)
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::auto(),
          @style.Dimension::zero(),
          @style.Dimension::zero(),
          @style.Dimension::auto(),
        ),
      ),
  )
  assert_true(
    tree.set_children(g, [
      i_stretch, i_start, i_end, i_center, i_mauto_center, i_mauto_push,
    ]),
  )
  ignore(
    tree.compute_incremental(
      g,
      @style.AvailableSpace::definite(600.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(i_stretch), 0.0, 0.0, 100.0, 100.0)
  assert_rect_near(tree.committed_frame(i_start), 100.0, 0.0, 40.0, 30.0)
  assert_rect_near(tree.committed_frame(i_end), 200.0, 70.0, 40.0, 30.0)
  assert_rect_near(tree.committed_frame(i_center), 300.0, 35.0, 40.0, 30.0)
  assert_rect_near(
    tree.committed_frame(i_mauto_center),
    430.0,
    35.0,
    40.0,
    30.0,
  )
  assert_rect_near(tree.committed_frame(i_mauto_push), 560.0, 70.0, 40.0, 30.0)

  // 2. Dual-Auto + aspect_ratio + ContentBox vs BorderBox + max_width clamped aspect_ratio
  let ar_grid = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_align_items(@style.AlignItems::Stretch)
      .with_grid_template_columns([@style.GridTrackSize::px(200.0)])
      .with_grid_template_rows([
        @style.GridTrackSize::auto(),
        @style.GridTrackSize::px(300.0),
        @style.GridTrackSize::px(120.0),
      ]),
  )
  // Row 0 (Auto): dual-Auto + aspect_ratio=2.0 -> 200x100, row expands to 100
  let ar_auto_row = tree.create_node(
    style=@style.BoxStyle::default().with_aspect_ratio(Some(2.0)),
  )
  // Row 1 (300px, Stretch): dual-Auto + aspect_ratio=2.0 -> stays 200x100 (NOT stretched to 300!)
  let ar_tall_row = tree.create_node(
    style=@style.BoxStyle::default().with_aspect_ratio(Some(2.0)),
  )
  // Row 2 (120px): width=200px clamped by max_width=100px + aspect_ratio=2.0 -> 100x50!
  let ar_clamped = tree.create_node(
    style=@style.BoxStyle::default()
      .with_width(@style.Dimension::px(200.0))
      .with_max_width(@style.Dimension::px(100.0))
      .with_aspect_ratio(Some(2.0)),
  )
  assert_true(
    tree.set_children(ar_grid, [ar_auto_row, ar_tall_row, ar_clamped]),
  )
  ignore(
    tree.compute_incremental(
      ar_grid,
      @style.AvailableSpace::definite(400.0),
      @style.AvailableSpace::definite(600.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(ar_grid), 0.0, 0.0, 200.0, 520.0)
  assert_rect_near(tree.committed_frame(ar_auto_row), 0.0, 0.0, 200.0, 100.0)
  assert_rect_near(tree.committed_frame(ar_tall_row), 0.0, 100.0, 200.0, 100.0)
  assert_rect_near(tree.committed_frame(ar_clamped), 0.0, 400.0, 100.0, 50.0)

  // 3. Overflow content_size propagation (Overflow::Visible vs Overflow::Hidden)
  let ov = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(100.0))
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_grid_template_columns([@style.GridTrackSize::px(50.0)])
      .with_grid_template_rows([@style.GridTrackSize::px(50.0)]),
  )
  let big_child = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(50.0), @style.Dimension::px(50.0))
      .with_grid_template_columns([@style.GridTrackSize::px(50.0)])
      .with_grid_template_rows([@style.GridTrackSize::px(50.0)]),
  )
  let grand_overflow = tree.create_node(
    style=@style.BoxStyle::default().with_size(
      @style.Dimension::px(240.0),
      @style.Dimension::px(180.0),
    ),
  )
  assert_true(tree.set_children(big_child, [grand_overflow]))
  assert_true(tree.set_children(ov, [big_child]))
  ignore(
    tree.compute_incremental(
      ov,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  let ov_cs = tree.committed_frame(ov).unwrap().content_size()
  assert_near(ov_cs.width(), 240.0)
  assert_near(ov_cs.height(), 180.0)

  // Clip big_child with Overflow::Hidden -> outer content_size shrinks to 50x50
  assert_true(
    tree.set_style(
      big_child,
      @style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(50.0), @style.Dimension::px(50.0))
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden))
      .with_grid_template_columns([@style.GridTrackSize::px(50.0)])
      .with_grid_template_rows([@style.GridTrackSize::px(50.0)]),
    ),
  )
  ignore(
    tree.compute_incremental(
      ov,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  let ov_cs_clipped = tree.committed_frame(ov).unwrap().content_size()
  assert_near(ov_cs_clipped.width(), 50.0)
  assert_near(ov_cs_clipped.height(), 50.0)

  assert_true(tree.remove_node(g))
  assert_true(tree.remove_node(ar_grid))
  assert_true(tree.remove_node(ov))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E (R-04): Position::Absolute grid-line containing blocks with gap, negative lines, Auto/OOB padding-box fallback, inset, margin:auto, aspect_ratio, and content_size" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()

  // Container: 324x224, border=2, padding=10 -> padding box [2..322] x [2..222] (320x220)
  // content box origin = (12, 12), inner = 300x200
  // cols: [80px, 100px, 80px], col_gap = 20px -> total = 300px:
  //   col 0: [12, 92], col 1: [112, 212], col 2: [232, 312]
  // rows: [60px, 80px], row_gap = 20px -> total = 160px (FlexStart):
  //   row 0: [12, 72], row 1: [92, 172]
  let root = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(324.0), @style.Dimension::px(224.0))
      .with_border(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(2.0)),
      )
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_gap(
        @style.LengthPercentage::px(20.0),
        @style.LengthPercentage::px(20.0),
      )
      .with_align_content(@style.AlignContent::FlexStart)
      .with_grid_template_columns([
        @style.GridTrackSize::px(80.0),
        @style.GridTrackSize::px(100.0),
        @style.GridTrackSize::px(80.0),
      ])
      .with_grid_template_rows([
        @style.GridTrackSize::px(60.0),
        @style.GridTrackSize::px(80.0),
      ]),
  )

  // 1. Anchored to col 2..3 ([112..212], excludes both 20px gaps!) & row 1..2 ([12..72]),
  //    dual inset (left=10, right=10, top=5, bottom=5) -> stretched to [122, 17, 80, 50]
  let abs_gap = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_grid_placement(
        @style.GridPlacement::new(
          column_start=@style.GridLine::index(2),
          column_end=@style.GridLine::index(3),
          row_start=@style.GridLine::index(1),
          row_end=@style.GridLine::index(2),
        ),
      )
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::px(5.0),
          @style.Dimension::px(10.0),
          @style.Dimension::px(5.0),
          @style.Dimension::px(10.0),
        ),
      ),
  )

  // 2. Spanning col 2..-1 ([112..312], width=200 including internal 20px gap!) & row 2..span 1 ([92..172]),
  //    width=60, height=40, inset=0 all sides, margin:auto -> centered at (112+70=182, 92+20=112)
  let abs_span_neg = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(60.0), @style.Dimension::px(40.0))
      .with_margin(@style.DimensionEdges::auto())
      .with_grid_placement(
        @style.GridPlacement::new(
          column_start=@style.GridLine::index(2),
          column_end=@style.GridLine::index(-1),
          row_start=@style.GridLine::index(2),
          row_end=@style.GridLine::span(1),
        ),
      )
      .with_inset(@style.DimensionEdges::zero()),
  )

  // 3. Auto / out-of-bounds lines fall back to container PADDING box [2..322] x [2..222]
  //    (NOT content box [12..312]!) -> inset=(0,0,0,0) fills 320x220 at (2, 2)
  let abs_pad_box = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_grid_placement(
        @style.GridPlacement::new(
          column_start=@style.GridLine::auto(),
          column_end=@style.GridLine::index(99),
          row_start=@style.GridLine::index(-99),
          row_end=@style.GridLine::auto(),
        ),
      )
      .with_inset(@style.DimensionEdges::zero()),
  )

  // 4. Dual horizontal inset + aspect_ratio=2.0 + single top inset on col 1..2 ([12..92], cb_w=80):
  //    left=10, right=10 -> w=60, derived h=30 at (22, 12+10=22)
  let abs_ar = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_aspect_ratio(Some(2.0))
      .with_grid_placement(
        @style.GridPlacement::new(
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::index(2),
          row_start=@style.GridLine::index(1),
          row_end=@style.GridLine::index(2),
        ),
      )
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::px(10.0),
          @style.Dimension::px(10.0),
          @style.Dimension::auto(),
          @style.Dimension::px(10.0),
        ),
      ),
  )

  // 5. Overflowing absolute child contributes to container content_size
  let abs_overflow = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(50.0))
      .with_inset(
        @style.DimensionEdges::new(
          @style.Dimension::px(260.0),
          @style.Dimension::auto(),
          @style.Dimension::auto(),
          @style.Dimension::px(350.0),
        ),
      ),
  )

  assert_true(
    tree.set_children(root, [
      abs_gap, abs_span_neg, abs_pad_box, abs_ar, abs_overflow,
    ]),
  )
  ignore(
    tree.compute_incremental(
      root,
      @style.AvailableSpace::definite(324.0),
      @style.AvailableSpace::definite(224.0),
      solver,
      measurer,
    ),
  )

  assert_rect_near(tree.committed_frame(abs_gap), 122.0, 17.0, 80.0, 50.0)
  assert_rect_near(tree.committed_frame(abs_span_neg), 182.0, 112.0, 60.0, 40.0)
  assert_rect_near(tree.committed_frame(abs_pad_box), 2.0, 2.0, 320.0, 220.0)
  assert_rect_near(tree.committed_frame(abs_ar), 22.0, 22.0, 60.0, 30.0)
  // abs_overflow: x = 2 + 350 = 352, right = 452 -> content_w = 452 - 12 = 440
  //               y = 2 + 260 = 262, bottom = 312 -> content_h = 312 - 12 = 300
  let cs = tree.committed_frame(root).unwrap().content_size()
  assert_near(cs.width(), 440.0)
  assert_near(cs.height(), 300.0)

  assert_true(tree.remove_node(root))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E (R-03, R-04): 1,101-node LayoutTree embedded Grid + RelayoutBoundary O(|Delta|) + 1.5x HiDPI seamless alignment + triple-zero diagnostics" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts = @text.TextStyle::new(
    font_size=14.0,
    line_height=@text.LineHeight::px(18.0),
  )

  let mut root = @geom.LayoutNodeId::invalid()
  let cards : Array[@geom.LayoutNodeId] = []
  let text_leaves : Array[@geom.LayoutNodeId] = []
  let text_atoms : Array[@delta.Atom[String]] = []
  let styled_leaves : Array[@geom.LayoutNodeId] = []
  let style_atoms : Array[@delta.Atom[@style.BoxStyle]] = []

  rt.with_scope(scope, () => {
    root = tree.create_node(
      style=@style.BoxStyle::default()
        .with_display(@style.Display::Grid)
        .with_width(@style.Dimension::px(1000.0))
        .with_grid_template_columns([
          @style.GridTrackSize::repeat(4, [@style.GridTrackSize::px(250.0)]),
        ])
        .with_grid_auto_rows([@style.GridTrackSize::px(100.0)]),
    )
    // 100 RelayoutBoundary Grid cards * (1 card + 10 children) + 1 root = 1,101 nodes
    for c = 0; c < 100; c = c + 1 {
      let card = tree.create_node(
        style=@style.BoxStyle::default()
          .with_display(@style.Display::Grid)
          .with_size(@style.Dimension::px(240.0), @style.Dimension::px(90.0))
          .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden))
          .with_grid_template_columns([
            @style.GridTrackSize::fr(1.0),
            @style.GridTrackSize::fr(1.0),
          ])
          .with_grid_auto_rows([@style.GridTrackSize::auto()]),
        user_tag=(1000 + c).to_uint64(),
      )
      assert_true(tree.append_child(root, card))
      cards.push(card)

      let t_atom = @delta.Atom::new(rt, "Card \{c} initial text")
      text_atoms.push(t_atom)
      let t_node = tree.create_text_node(
        "Card \{c} initial text",
        text_style=ts,
      )
      assert_true(tree.bind_text(t_node, () => (t_atom.get(), ts)))
      assert_true(tree.append_child(card, t_node))
      text_leaves.push(t_node)

      let init_style = @style.BoxStyle::default().with_size(
        @style.Dimension::px(40.0),
        @style.Dimension::px(16.0),
      )
      let s_atom = @delta.Atom::new(rt, init_style)
      style_atoms.push(s_atom)
      let s_node = tree.create_node(style=init_style)
      assert_true(tree.bind_style(s_node, () => s_atom.get()))
      assert_true(tree.append_child(card, s_node))
      styled_leaves.push(s_node)

      for k = 0; k < 8; k = k + 1 {
        let filler = tree.create_node(
          style=@style.BoxStyle::default().with_size(
            @style.Dimension::px(20.0),
            @style.Dimension::px(10.0),
          ),
        )
        assert_true(tree.append_child(card, filler))
      }
    }
  })

  assert_eq(tree.node_count(), 1101)
  let aw = @style.AvailableSpace::definite(1000.0)
  let ah = @style.AvailableSpace::max_content()

  // Initial cold layout:
  // 1,101 PerformLayout visits + 100 col MinContent + 100 row ComputeSize probes = 1,301 visits;
  // each of the 100 text leaves caches 2 ShapedTextIds (MinContent slot + Definite(120) adopted slot) = 200 active.
  let r0 = tree.compute_incremental(root, aw, ah, solver, measurer)
  assert_eq(r0.stats.visited_nodes, 1301)
  assert_eq(r0.stats.emitted_upserts, 1101)
  assert_eq(measurer.active_shaped_count(), 200)
  assert_true(tree.is_relayout_boundary(cards[42]))
  assert_true(tree.is_relayout_boundary(cards[77]))

  // Static no-op rerun -> strictly 0 visited, 0 patches, 0 measures
  let r_static = tree.compute_incremental(root, aw, ah, solver, measurer)
  assert_eq(r_static.stats.visited_nodes, 0)
  assert_eq(r_static.stats.text_measure_calls, 0)
  assert_eq(r_static.patches.length(), 0)

  // Local text edit inside RelayoutBoundary card #42 -> strictly O(|Delta|), visited < 20!
  let old_shaped_42 = tree
    .committed_frame(text_leaves[42])
    .unwrap()
    .shaped_text_id()
  text_atoms[42].set("Card 42 updated longer multiline text inside grid cell")
  let r_text = tree.compute_incremental(root, aw, ah, solver, measurer)
  assert_true(r_text.stats.visited_nodes > 0)
  assert_true(r_text.stats.visited_nodes < 20)
  assert_true(r_text.stats.emitted_upserts < 20)
  assert_eq(r_text.stats.text_measure_calls, 2)
  let new_shaped_42 = tree
    .committed_frame(text_leaves[42])
    .unwrap()
    .shaped_text_id()
  assert_not_eq(new_shaped_42, old_shaped_42)
  assert_false(measurer.is_active(old_shaped_42))
  assert_true(measurer.is_active(new_shaped_42))
  assert_eq(measurer.active_shaped_count(), 200)

  // Local style edit inside RelayoutBoundary card #77 -> strictly O(|Delta|), visited < 20, 0 text measures!
  style_atoms[77].set(
    @style.BoxStyle::default().with_size(
      @style.Dimension::px(88.0),
      @style.Dimension::px(22.0),
    ),
  )
  let r_style = tree.compute_incremental(root, aw, ah, solver, measurer)
  assert_true(r_style.stats.visited_nodes > 0)
  assert_true(r_style.stats.visited_nodes < 20)
  assert_eq(r_style.stats.text_measure_calls, 0)
  assert_near(
    tree.committed_frame(styled_leaves[77]).unwrap().rect().width(),
    88.0,
  )

  // 1.5x HiDPI seamless pixel-grid alignment on fractional 1fr columns (100 / 3 = 33.333...)
  let tree2 = @tree.LayoutTree::new(rt)
  let hidpi = tree2.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(100.0), @style.Dimension::px(30.0))
      .with_grid_template_columns([
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(1.0),
        @style.GridTrackSize::fr(1.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::fr(1.0)]),
  )
  let h0 = tree2.create_node()
  let h1 = tree2.create_node()
  let h2 = tree2.create_node()
  assert_true(tree2.set_children(hidpi, [h0, h1, h2]))
  ignore(
    tree2.compute_incremental(
      hidpi,
      @style.AvailableSpace::definite(100.0),
      @style.AvailableSpace::definite(30.0),
      solver,
      measurer,
      scale_factor=1.5,
    ),
  )
  let f0 = tree2.committed_frame(h0).unwrap().rect()
  let f1 = tree2.committed_frame(h1).unwrap().rect()
  let f2 = tree2.committed_frame(h2).unwrap().rect()
  // Adjacent cells touch seamlessly with zero hairline cracks and span exact [0, 100]
  assert_near(f0.x(), 0.0)
  assert_near(f0.x() + f0.width(), f1.x())
  assert_near(f1.x() + f1.width(), f2.x())
  assert_near(f2.x() + f2.width(), 100.0)
  // Every snapped edge is an exact multiple of 1 / 1.5 physical pixels
  assert_near((f1.x() * 1.5).round(), f1.x() * 1.5)
  assert_near((f2.x() * 1.5).round(), f2.x() * 1.5)

  // Clean up both trees + dispose scope + drain retirements -> strict triple-zero!
  assert_true(tree2.remove_node(hidpi))
  assert_true(tree2.diagnostics().is_clean())
  scope.dispose()
  assert_eq(tree.release_retired_shaped_texts(measurer), 200)
  assert_eq(measurer.active_shaped_count(), 0)
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "M-02 E2E (self-check adversarial): abspos with SpaceBetween extra_gap + negative implicit shift, nested Grid baseline propagation, and reverse aspect_ratio" {
  let rt = @delta.Runtime::new()
  let tree = @tree.LayoutTree::new(rt)
  let solver = @grid.GridSolver::new()
  let measurer = @text.VirtualTextMeasurer::new()
  let ts_small = @text.TextStyle::new(
    font_size=16.0,
    line_height=@text.LineHeight::px(20.0),
  )
  let ts_large = @text.TextStyle::new(
    font_size=32.0,
    line_height=@text.LineHeight::px(40.0),
  )

  // 1. Abspos with negative implicit track (-4 -> col_neg_implicit=1) + SpaceBetween extra_gap
  // 3 cols of 50px in 300px container, col_gap=10 -> total tracks+gaps=170, free=130 -> extra_gap=65 -> step=75
  // track 0 (neg -1): [0, 50], track 1 (explicit 0, line 1): [125, 175], track 2 (explicit 1, line 2): [250, 300]
  let g1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_size(@style.Dimension::px(300.0), @style.Dimension::px(60.0))
      .with_column_gap(@style.LengthPercentage::px(10.0))
      .with_justify_content(@style.JustifyContent::SpaceBetween)
      .with_grid_template_columns([
        @style.GridTrackSize::px(50.0),
        @style.GridTrackSize::px(50.0),
      ])
      .with_grid_auto_columns([@style.GridTrackSize::px(50.0)])
      .with_grid_template_rows([@style.GridTrackSize::px(60.0)]),
  )
  let neg_flow = tree.create_node(
    style=@style.BoxStyle::default().with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(1),
        @style.GridLine::index(-4),
      ),
    ),
  )
  let abs_col1 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_grid_placement(
        @style.GridPlacement::new(
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::index(2),
          row_start=@style.GridLine::index(1),
          row_end=@style.GridLine::index(2),
        ),
      )
      .with_inset(@style.DimensionEdges::zero()),
  )
  let abs_exp_span = tree.create_node(
    style=@style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_grid_placement(
        @style.GridPlacement::new(
          column_start=@style.GridLine::index(1),
          column_end=@style.GridLine::index(-1),
          row_start=@style.GridLine::index(1),
          row_end=@style.GridLine::index(2),
        ),
      )
      .with_inset(@style.DimensionEdges::zero()),
  )
  assert_true(tree.set_children(g1, [neg_flow, abs_col1, abs_exp_span]))
  ignore(
    tree.compute_incremental(
      g1,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(60.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(neg_flow), 0.0, 0.0, 50.0, 60.0)
  assert_rect_near(tree.committed_frame(abs_col1), 125.0, 0.0, 50.0, 60.0)
  assert_rect_near(tree.committed_frame(abs_exp_span), 125.0, 0.0, 175.0, 60.0)

  // 2. Nested Grid with explicit height=60 propagating its inner text first_baseline (6+14=20)
  //    up into an outer Baseline-aligned Auto row!
  let outer = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_align_items(@style.AlignItems::Baseline)
      .with_grid_template_columns([
        @style.GridTrackSize::px(100.0),
        @style.GridTrackSize::px(100.0),
      ])
      .with_grid_template_rows([@style.GridTrackSize::auto()]),
  )
  // Col 0: large text (h=40, baseline=28), mt=10 -> ascent=38, descent=12
  let big_txt = tree.create_text_node(
    "H",
    text_style=ts_large,
    style=@style.BoxStyle::default().with_margin(
      @style.DimensionEdges::new(
        @style.Dimension::px(10.0),
        @style.Dimension::zero(),
        @style.Dimension::zero(),
        @style.Dimension::zero(),
      ),
    ),
  )
  // Col 1: nested Grid with explicit height=60, padding_top=6, inner small text (baseline=14)
  // -> inner first_baseline = 6 + 14 = 20, ascent = 20, descent = 60 - 20 = 40
  let inner = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_height(@style.Dimension::px(60.0))
      .with_padding(
        @style.LengthPercentageEdges::new(
          @style.LengthPercentage::px(6.0),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
          @style.LengthPercentage::zero(),
        ),
      )
      .with_grid_template_columns([@style.GridTrackSize::px(100.0)])
      .with_grid_template_rows([@style.GridTrackSize::auto()]),
  )
  let inner_txt = tree.create_text_node("x", text_style=ts_small)
  assert_true(tree.set_children(inner, [inner_txt]))
  assert_true(tree.set_children(outer, [big_txt, inner]))
  ignore(
    tree.compute_incremental(
      outer,
      @style.AvailableSpace::definite(300.0),
      @style.AvailableSpace::definite(300.0),
      solver,
      measurer,
    ),
  )
  // row_max_ascent = 38, row_max_descent = 40 -> outer row height = 78, outer first_baseline = 38
  let of = tree.committed_frame(outer).unwrap()
  assert_near(of.rect().height(), 78.0)
  assert_near(of.first_baseline().unwrap(), 38.0)
  assert_rect_near(tree.committed_frame(big_txt), 0.0, 10.0, 100.0, 40.0)
  assert_rect_near(tree.committed_frame(inner), 100.0, 18.0, 100.0, 60.0)

  // 3. Reverse aspect_ratio: dual-Auto + horizontal margin:auto + AlignItems::Stretch + ContentBox
  // Cell 200x100, padding=10 all around (h_inset=20, v_inset=20), aspect_ratio=1.5
  // Block height stretches to 100 -> content_h=80 -> content_w=120 -> outer_w=140, centered at x=30
  let g3 = tree.create_node(
    style=@style.BoxStyle::default()
      .with_display(@style.Display::Grid)
      .with_align_items(@style.AlignItems::Stretch)
      .with_grid_template_columns([@style.GridTrackSize::px(200.0)])
      .with_grid_template_rows([@style.GridTrackSize::px(100.0)]),
  )
  let rev_ar = tree.create_node(
    style=@style.BoxStyle::default()
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_padding(
        @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(10.0)),
      )
      .with_margin(
        @style.DimensionEdges::new(
          @style.Dimension::zero(),
          @style.Dimension::auto(),
          @style.Dimension::zero(),
          @style.Dimension::auto(),
        ),
      )
      .with_aspect_ratio(Some(1.5)),
  )
  assert_true(tree.set_children(g3, [rev_ar]))
  ignore(
    tree.compute_incremental(
      g3,
      @style.AvailableSpace::definite(200.0),
      @style.AvailableSpace::definite(100.0),
      solver,
      measurer,
    ),
  )
  assert_rect_near(tree.committed_frame(rev_ar), 30.0, 0.0, 140.0, 100.0)

  assert_true(tree.remove_node(g1))
  assert_true(tree.remove_node(outer))
  assert_true(tree.remove_node(g3))
  ignore(tree.release_retired_shaped_texts(measurer))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}
