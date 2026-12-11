///|
fn make_test_node_id(idx : UInt64) -> @geom.LayoutNodeId {
  @geom.LayoutNodeId::from_u64(idx + 1UL)
}

///|
fn assert_no_overlaps(placed : PlacedGrid) -> Unit raise {
  let n = placed.in_flow_items.length()
  for i = 0; i < n; i = i + 1 {
    let a = placed.in_flow_items[i]
    assert_true(a.col_start >= 0 && a.col_start < a.col_end)
    assert_true(a.col_end <= placed.col_tracks.length())
    assert_true(a.row_start >= 0 && a.row_start < a.row_end)
    assert_true(a.row_end <= placed.row_tracks.length())
    for j = i + 1; j < n; j = j + 1 {
      let b = placed.in_flow_items[j]
      let col_overlap = a.col_start < b.col_end && b.col_start < a.col_end
      let row_overlap = a.row_start < b.row_end && b.row_start < a.row_end
      assert_false(col_overlap && row_overlap)
    }
  }
}

///|
fn item_rect_tuple(item : GridItem) -> (Int, Int, Int, Int) {
  (item.row_start, item.row_end, item.col_start, item.col_end)
}

///|
fn find_placed_by_id(
  placed : PlacedGrid,
  id : @geom.LayoutNodeId,
) -> GridItem raise {
  for item in placed.in_flow_items {
    if item.node_id == id {
      return item
    }
  }
  fail("item not found in placed.in_flow_items")
}

///|
test "W3C §8.3 Origin-Zero line resolution and all 9 GridLine pair cases" {
  // Explicit count E = 2 -> explicit lines 0, 1, 2
  assert_eq(resolve_origin_zero_line(1, 2), 0)
  assert_eq(resolve_origin_zero_line(2, 2), 1)
  assert_eq(resolve_origin_zero_line(3, 2), 2)
  assert_eq(resolve_origin_zero_line(5, 2), 4)
  assert_eq(resolve_origin_zero_line(-1, 2), 2)
  assert_eq(resolve_origin_zero_line(-2, 2), 1)
  assert_eq(resolve_origin_zero_line(-3, 2), 0)
  assert_eq(resolve_origin_zero_line(-4, 2), -1)
  assert_eq(resolve_origin_zero_line(-5, 2), -2)

  // Empty explicit template E = 0 -> explicit line 0
  assert_eq(resolve_origin_zero_line(1, 0), 0)
  assert_eq(resolve_origin_zero_line(-1, 0), 0)
  assert_eq(resolve_origin_zero_line(-5, 0), -4)

  // 1. (Index, Index): normal, reversed swap, equal -> span 1
  assert_true(
    resolve_axis_placement(
      @style.GridLine::index(1),
      @style.GridLine::index(3),
      2,
    )
    is AxisPlacement::Definite(0, 2),
  )
  assert_true(
    resolve_axis_placement(
      @style.GridLine::index(4),
      @style.GridLine::index(2),
      2,
    )
    is AxisPlacement::Definite(1, 3),
  )
  assert_true(
    resolve_axis_placement(
      @style.GridLine::index(2),
      @style.GridLine::index(2),
      2,
    )
    is AxisPlacement::Definite(1, 2),
  )
  // Negative index pair (-5 / -3 with E=2 -> -2 / 0)
  assert_true(
    resolve_axis_placement(
      @style.GridLine::index(-5),
      @style.GridLine::index(-3),
      2,
    )
    is AxisPlacement::Definite(-2, 0),
  )

  // 2 & 3. (Index, Span) & (Span, Index)
  assert_true(
    resolve_axis_placement(
      @style.GridLine::index(-5),
      @style.GridLine::span(2),
      2,
    )
    is AxisPlacement::Definite(-2, 0),
  )
  assert_true(
    resolve_axis_placement(
      @style.GridLine::span(3),
      @style.GridLine::index(-1),
      2,
    )
    is AxisPlacement::Definite(-1, 2),
  )

  // 4 & 5. (Index, Auto) & (Auto, Index)
  assert_true(
    resolve_axis_placement(
      @style.GridLine::index(2),
      @style.GridLine::auto(),
      2,
    )
    is AxisPlacement::Definite(1, 2),
  )
  assert_true(
    resolve_axis_placement(
      @style.GridLine::auto(),
      @style.GridLine::index(-1),
      2,
    )
    is AxisPlacement::Definite(1, 2),
  )
  assert_true(
    resolve_axis_placement(
      @style.GridLine::auto(),
      @style.GridLine::index(1),
      2,
    )
    is AxisPlacement::Definite(-1, 0),
  )

  // 6, 7, 8, 9. Auto & Span combinations
  assert_true(
    resolve_axis_placement(
      @style.GridLine::span(3),
      @style.GridLine::auto(),
      2,
    )
    is AxisPlacement::Auto(3),
  )
  assert_true(
    resolve_axis_placement(
      @style.GridLine::auto(),
      @style.GridLine::span(4),
      2,
    )
    is AxisPlacement::Auto(4),
  )
  // Dual span: ignore end span per W3C §8.3
  assert_true(
    resolve_axis_placement(
      @style.GridLine::span(2),
      @style.GridLine::span(5),
      2,
    )
    is AxisPlacement::Auto(2),
  )
  assert_true(
    resolve_axis_placement(
      @style.GridLine::auto(),
      @style.GridLine::auto(),
      2,
    )
    is AxisPlacement::Auto(1),
  )
}

///|
test "OccupancyGrid signed dynamic growth across negative and positive extremes" {
  let occ = OccupancyGrid::new(0, 0, 0, 0)
  assert_false(occ.is_occupied(0, 0))
  assert_false(occ.is_occupied(-5, -5))

  occ.mark_range(-5, -3, -6, -4)
  assert_true(occ.is_occupied(-5, -6))
  assert_true(occ.is_occupied(-4, -5))
  assert_false(occ.is_occupied(-3, -6))
  assert_false(occ.is_occupied(-5, -4))

  occ.mark_range(10, 12, 15, 17)
  assert_true(occ.is_occupied(-5, -6))
  assert_true(occ.is_occupied(10, 15))
  assert_true(occ.is_occupied(11, 16))
  assert_false(occ.is_occupied(0, 0))

  // Expand further negative after non-empty positive growth
  occ.mark_range(-12, -10, -14, -12)
  assert_true(occ.is_occupied(-12, -14))
  assert_true(occ.is_occupied(-11, -13))
  assert_true(occ.is_occupied(-5, -6))
  assert_true(occ.is_occupied(11, 16))
  assert_true(occ.is_range_free(-9, 10, -3, 15))
  assert_false(occ.is_range_free(-6, -4, -7, -5))
}

///|
test "REQ-02: nested Repeat expansion, empty auto fallback, and cyclic negative/positive implicit tracks" {
  let explicit = @style.GridTrackSize::expand_tracks([
    @style.GridTrackSize::repeat(2, [
      @style.GridTrackSize::px(50.0),
      @style.GridTrackSize::repeat(2, [@style.GridTrackSize::fr(1.0)]),
    ]),
  ])
  assert_eq(explicit.length(), 6)
  assert_eq(explicit[0], @style.GridTrackSize::px(50.0))
  assert_eq(explicit[1], @style.GridTrackSize::fr(1.0))
  assert_eq(explicit[2], @style.GridTrackSize::fr(1.0))
  assert_eq(explicit[3], @style.GridTrackSize::px(50.0))

  // Cyclic auto tracks [10px, 20px, 30px] around E=2 explicit [100px, 200px]
  // neg_count = 4 (signed s = -4, -3, -2, -1), total = 9 (s = -4..4)
  let tracks = build_normalized_tracks(
    [@style.GridTrackSize::px(100.0), @style.GridTrackSize::px(200.0)],
    [
      @style.GridTrackSize::px(10.0),
      @style.GridTrackSize::px(20.0),
      @style.GridTrackSize::px(30.0),
    ],
    4,
    9,
  )
  assert_eq(tracks.length(), 9)
  // s = -4 -> (-4 mod 3) = 2 -> 30px
  assert_eq(tracks[0].min_fn, @style.GridMinTrack::px(30.0))
  // s = -3 -> 0 -> 10px
  assert_eq(tracks[1].min_fn, @style.GridMinTrack::px(10.0))
  // s = -2 -> 1 -> 20px
  assert_eq(tracks[2].min_fn, @style.GridMinTrack::px(20.0))
  // s = -1 -> 2 -> 30px
  assert_eq(tracks[3].min_fn, @style.GridMinTrack::px(30.0))
  // s = 0, 1 -> explicit 100px, 200px
  assert_eq(tracks[4].min_fn, @style.GridMinTrack::px(100.0))
  assert_eq(tracks[5].min_fn, @style.GridMinTrack::px(200.0))
  // s = 2, 3, 4 -> positive implicit 10px, 20px, 30px
  assert_eq(tracks[6].min_fn, @style.GridMinTrack::px(10.0))
  assert_eq(tracks[7].min_fn, @style.GridMinTrack::px(20.0))
  assert_eq(tracks[8].min_fn, @style.GridMinTrack::px(30.0))

  // Empty auto template falls back to Auto
  let fallback = build_normalized_tracks([], [], 1, 2)
  assert_eq(fallback.length(), 2)
  assert_eq(fallback[0].min_fn, @style.GridMinTrack::auto())
  assert_eq(fallback[0].max_fn, @style.GridMaxTrack::auto())
  assert_eq(fallback[1].min_fn, @style.GridMinTrack::auto())
  assert_eq(fallback[1].max_fn, @style.GridMaxTrack::auto())
}

///|
test "REQ-03: Display::None filtering, Position::Absolute separation, and stable order sorting" {
  let container = @style.BoxStyle::default()
    .with_display(@style.Display::Grid)
    .with_grid_template_columns([
      @style.GridTrackSize::px(50.0),
      @style.GridTrackSize::px(50.0),
    ])
  let id_hidden = make_test_node_id(0UL)
  let id_abs = make_test_node_id(1UL)
  let id_a = make_test_node_id(2UL) // order 2
  let id_b = make_test_node_id(3UL) // order 0 (first DOM)
  let id_c = make_test_node_id(4UL) // order -1
  let id_d = make_test_node_id(5UL) // order 0 (second DOM)

  let placed = place_raw_items(container, [
    (id_hidden, @style.BoxStyle::default().with_display(@style.Display::None)),
    (
      id_abs,
      @style.BoxStyle::default()
      .with_position(@style.Position::Absolute)
      .with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(-5),
          column_start=@style.GridLine::index(10),
        ),
      ),
    ),
    (id_a, @style.BoxStyle::default().with_order(2)),
    (id_b, @style.BoxStyle::default().with_order(0)),
    (id_c, @style.BoxStyle::default().with_order(-1)),
    (id_d, @style.BoxStyle::default().with_order(0)),
  ])

  // Absolute item must NOT expand implicit grid!
  assert_eq(placed.col_tracks.length(), 2)
  assert_eq(placed.row_tracks.length(), 2)
  assert_eq(placed.col_neg_implicit, 0)
  assert_eq(placed.row_neg_implicit, 0)
  assert_eq(placed.abs_items.length(), 1)
  assert_eq(placed.abs_items[0].node_id, id_abs)
  assert_eq(placed.in_flow_items.length(), 4)

  // Stable order sequence: c(-1), b(0, dom 3), d(0, dom 5), a(2)
  assert_eq(placed.in_flow_items[0].node_id, id_c)
  assert_eq(placed.in_flow_items[1].node_id, id_b)
  assert_eq(placed.in_flow_items[2].node_id, id_d)
  assert_eq(placed.in_flow_items[3].node_id, id_a)

  assert_eq(item_rect_tuple(placed.in_flow_items[0]), (0, 1, 0, 1))
  assert_eq(item_rect_tuple(placed.in_flow_items[1]), (0, 1, 1, 2))
  assert_eq(item_rect_tuple(placed.in_flow_items[2]), (1, 2, 0, 1))
  assert_eq(item_rect_tuple(placed.in_flow_items[3]), (1, 2, 1, 2))
  assert_no_overlaps(placed)
}

///|
test "REQ-03 & R-02: W3C §8.5 Row vs RowDense multi-hole backfill and Step 2 row-locked cursors" {
  // 3 explicit columns.
  // Item 0: fixed at row 1, col 2 (occupies (0,1))
  // Item 1: row 1 locked, auto col, span 1 -> Step 2 puts at (0,0)
  // Item 2: auto row/col, col span 2 -> doesn't fit at (0,2), goes to (1,0..2)
  // Item 3: auto row/col, 1x1 -> Row (sparse) goes to (1,2); RowDense backfills hole at (0,2)!
  // Item 4: auto row/col, col span 2 -> Row goes to (2,0..2); RowDense goes to (1,2)? No, (1,2) only 1 col -> (2,0..2)
  // Item 5: auto row/col, 1x1 -> Row goes to (2,2); RowDense backfills hole at (1,2)!
  let base_style = @style.BoxStyle::default()
    .with_display(@style.Display::Grid)
    .with_grid_template_columns([
      @style.GridTrackSize::px(40.0),
      @style.GridTrackSize::px(40.0),
      @style.GridTrackSize::px(40.0),
    ])
  let ids = [
    make_test_node_id(0UL),
    make_test_node_id(1UL),
    make_test_node_id(2UL),
    make_test_node_id(3UL),
    make_test_node_id(4UL),
    make_test_node_id(5UL),
  ]
  let children = [
    (
      ids[0],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::row_col(
          @style.GridLine::index(1),
          @style.GridLine::index(2),
        ),
      ),
    ),
    (
      ids[1],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(row_start=@style.GridLine::index(1)),
      ),
    ),
    (
      ids[2],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(column_start=@style.GridLine::span(2)),
      ),
    ),
    (ids[3], @style.BoxStyle::default()),
    (
      ids[4],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(column_start=@style.GridLine::span(2)),
      ),
    ),
    (ids[5], @style.BoxStyle::default()),
  ]

  let sparse = place_raw_items(
    base_style.with_grid_auto_flow(@style.GridAutoFlow::Row),
    children,
  )
  assert_no_overlaps(sparse)
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[0])), (0, 1, 1, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[1])), (0, 1, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[2])), (1, 2, 0, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[3])), (1, 2, 2, 3))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[4])), (2, 3, 0, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[5])), (2, 3, 2, 3))

  let dense = place_raw_items(
    base_style.with_grid_auto_flow(@style.GridAutoFlow::RowDense),
    children,
  )
  assert_no_overlaps(dense)
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[0])), (0, 1, 1, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[1])), (0, 1, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[2])), (1, 2, 0, 2))
  // Backfilled hole in row 0, col 2!
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[3])), (0, 1, 2, 3))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[4])), (2, 3, 0, 2))
  // Backfilled hole in row 1, col 2!
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[5])), (1, 2, 2, 3))
}

///|
test "REQ-03 & R-02: W3C §8.5 Column vs ColumnDense multi-hole backfill" {
  // 3 explicit rows.
  // Item 0: fixed at col 1, row 2 -> (row 1, col 0)
  // Item 1: col 1 locked, auto row -> Step 2 puts at (row 0, col 0)
  // Item 2: auto col/row, row span 2 -> doesn't fit at (row 2, col 0), goes to (row 0..2, col 1)
  // Item 3: auto 1x1 -> Column puts at (row 2, col 1); ColumnDense backfills (row 2, col 0)!
  // Item 4: auto row span 2 -> goes to (row 0..2, col 2)
  // Item 5: auto 1x1 -> Column puts at (row 2, col 2); ColumnDense backfills (row 2, col 1)!
  let base_style = @style.BoxStyle::default()
    .with_display(@style.Display::Grid)
    .with_grid_template_rows([
      @style.GridTrackSize::px(30.0),
      @style.GridTrackSize::px(30.0),
      @style.GridTrackSize::px(30.0),
    ])
  let ids = [
    make_test_node_id(10UL),
    make_test_node_id(11UL),
    make_test_node_id(12UL),
    make_test_node_id(13UL),
    make_test_node_id(14UL),
    make_test_node_id(15UL),
  ]
  let children = [
    (
      ids[0],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::row_col(
          @style.GridLine::index(2),
          @style.GridLine::index(1),
        ),
      ),
    ),
    (
      ids[1],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(column_start=@style.GridLine::index(1)),
      ),
    ),
    (
      ids[2],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(row_start=@style.GridLine::span(2)),
      ),
    ),
    (ids[3], @style.BoxStyle::default()),
    (
      ids[4],
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(row_start=@style.GridLine::span(2)),
      ),
    ),
    (ids[5], @style.BoxStyle::default()),
  ]

  let sparse = place_raw_items(
    base_style.with_grid_auto_flow(@style.GridAutoFlow::Column),
    children,
  )
  assert_no_overlaps(sparse)
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[0])), (1, 2, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[1])), (0, 1, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[2])), (0, 2, 1, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[3])), (2, 3, 1, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[4])), (0, 2, 2, 3))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, ids[5])), (2, 3, 2, 3))

  let dense = place_raw_items(
    base_style.with_grid_auto_flow(@style.GridAutoFlow::ColumnDense),
    children,
  )
  assert_no_overlaps(dense)
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[0])), (1, 2, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[1])), (0, 1, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[2])), (0, 2, 1, 2))
  // Backfilled (row 2, col 0)!
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[3])), (2, 3, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[4])), (0, 2, 2, 3))
  // Backfilled (row 2, col 1)!
  assert_eq(item_rect_tuple(find_placed_by_id(dense, ids[5])), (2, 3, 1, 2))
}

///|
test "R-02 extreme boundaries: negative index -5, unplaced secondary-definite widening, span > explicit_cols, empty template" {
  // Case 1: Negative index -5 on explicit 2x2 grid + unplaced secondary-definite item at col -5
  // Explicit 2 cols -> line -5 maps to 2 + 1 - 5 = -2 -> col [-2, -1)
  // Step 3 MUST absorb unplaced item_neg_col (row: Auto, col: -5) into min_s = -2 before Step 4!
  let style_neg = @style.BoxStyle::default()
    .with_display(@style.Display::Grid)
    .with_grid_template_columns([
      @style.GridTrackSize::px(100.0),
      @style.GridTrackSize::px(100.0),
    ])
    .with_grid_template_rows([
      @style.GridTrackSize::px(50.0),
      @style.GridTrackSize::px(50.0),
    ])
    .with_grid_auto_columns([
      @style.GridTrackSize::px(25.0),
      @style.GridTrackSize::px(35.0),
    ])
    .with_grid_auto_rows([@style.GridTrackSize::px(20.0)])

  let id_fixed_neg = make_test_node_id(20UL) // row -5 (signed -2), col 1 (signed 0)
  let id_sec_neg = make_test_node_id(21UL) // row Auto, col -5 (signed -2)
  let id_auto = make_test_node_id(22UL) // row Auto, col Auto -> starts at cursor (min_p=-2, min_s=-2)

  let placed_neg = place_raw_items(style_neg, [
    (
      id_fixed_neg,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::row_col(
          @style.GridLine::index(-5),
          @style.GridLine::index(1),
        ),
      ),
    ),
    (
      id_sec_neg,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(column_start=@style.GridLine::index(-5)),
      ),
    ),
    (id_auto, @style.BoxStyle::default()),
  ])
  assert_no_overlaps(placed_neg)
  assert_eq(placed_neg.col_neg_implicit, 2)
  assert_eq(placed_neg.row_neg_implicit, 2)
  assert_eq(placed_neg.col_tracks.length(), 4) // s = -2, -1, 0, 1
  assert_eq(placed_neg.row_tracks.length(), 4) // s = -2, -1, 0, 1

  // Step 4 starts cursor at (min_p=-2, min_s=-2):
  // id_sec_neg (col=-2, row=Auto) lands at signed (row=-2, col=-2) -> normalized (0, 1, 0, 1)
  // id_auto (row=Auto, col=Auto) scans from (-2, -2) -> (-2, -1) is free! -> normalized (0, 1, 1, 2)
  // id_fixed_neg was at signed (row=-2, col=0) -> normalized (0, 1, 2, 3)
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_neg, id_sec_neg)),
    (0, 1, 0, 1),
  )
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_neg, id_auto)),
    (0, 1, 1, 2),
  )
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_neg, id_fixed_neg)),
    (0, 1, 2, 3),
  )
  // Cyclic negative auto columns: s=-2 -> auto[0]=25px, s=-1 -> auto[1]=35px
  assert_eq(placed_neg.col_tracks[0].min_fn, @style.GridMinTrack::px(25.0))
  assert_eq(placed_neg.col_tracks[1].min_fn, @style.GridMinTrack::px(35.0))
  assert_eq(placed_neg.col_tracks[2].min_fn, @style.GridMinTrack::px(100.0))
  assert_eq(placed_neg.col_tracks[3].min_fn, @style.GridMinTrack::px(100.0))

  // Case 2: span > explicit_cols (explicit 2 cols, auto item spans 4 cols)
  let style_span = @style.BoxStyle::default()
    .with_display(@style.Display::Grid)
    .with_grid_template_columns([
      @style.GridTrackSize::px(50.0),
      @style.GridTrackSize::px(50.0),
    ])
  let id_wide = make_test_node_id(30UL)
  let id_small = make_test_node_id(31UL)
  let placed_span = place_raw_items(style_span, [
    (
      id_wide,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(column_start=@style.GridLine::span(4)),
      ),
    ),
    (id_small, @style.BoxStyle::default()),
  ])
  assert_no_overlaps(placed_span)
  assert_eq(placed_span.col_tracks.length(), 4)
  assert_eq(placed_span.row_tracks.length(), 2)
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_span, id_wide)),
    (0, 1, 0, 4),
  )
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_span, id_small)),
    (1, 2, 0, 1),
  )

  // Case 3: Empty explicit template with auto items (Row and Column flows)
  let style_empty_row = @style.BoxStyle::default().with_display(
    @style.Display::Grid,
  )
  let id_e0 = make_test_node_id(40UL)
  let id_e1 = make_test_node_id(41UL)
  let placed_empty_row = place_raw_items(style_empty_row, [
    (id_e0, @style.BoxStyle::default()),
    (id_e1, @style.BoxStyle::default()),
  ])
  assert_no_overlaps(placed_empty_row)
  assert_eq(placed_empty_row.col_tracks.length(), 1)
  assert_eq(placed_empty_row.row_tracks.length(), 2)
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_empty_row, id_e0)),
    (0, 1, 0, 1),
  )
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_empty_row, id_e1)),
    (1, 2, 0, 1),
  )

  let placed_empty_col = place_raw_items(
    style_empty_row.with_grid_auto_flow(@style.GridAutoFlow::Column),
    [(id_e0, @style.BoxStyle::default()), (id_e1, @style.BoxStyle::default())],
  )
  assert_no_overlaps(placed_empty_col)
  assert_eq(placed_empty_col.col_tracks.length(), 2)
  assert_eq(placed_empty_col.row_tracks.length(), 1)
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_empty_col, id_e0)),
    (0, 1, 0, 1),
  )
  assert_eq(
    item_rect_tuple(find_placed_by_id(placed_empty_col, id_e1)),
    (0, 1, 1, 2),
  )

  // Case 4: Empty grid (0 children, empty explicit template) -> 0 tracks
  let placed_zero = place_raw_items(style_empty_row, [])
  assert_eq(placed_zero.col_tracks.length(), 0)
  assert_eq(placed_zero.row_tracks.length(), 0)
}

///|
test "REQ-03: Step 2 sparse cursor advances past previous Step 2 item on same row, while dense backfills" {
  // 4 explicit cols.
  // Item 0 (Step 1): row 1, col 3 -> occupies (0, 2)
  // Item 1 (Step 2): row 1, span 2 -> fits at (0, 0..2), sparse cursor for row 0 becomes 2
  // Wait: put Item 0 at (0, 1), Item 1 at row 1 span 2 -> skips (0,0) because span 2 doesn't fit before (0,1), lands at (0, 2..4)!
  // Now Item 2 (Step 2): row 1, span 1:
  //   Sparse: cursor for row 0 is 4 -> lands at (0, 4..5)!
  //   Dense: starts from 0 -> backfills hole (0, 0..1)!
  let style_base = @style.BoxStyle::default()
    .with_display(@style.Display::Grid)
    .with_grid_template_columns([
      @style.GridTrackSize::px(20.0),
      @style.GridTrackSize::px(20.0),
      @style.GridTrackSize::px(20.0),
      @style.GridTrackSize::px(20.0),
    ])
  let id0 = make_test_node_id(50UL)
  let id1 = make_test_node_id(51UL)
  let id2 = make_test_node_id(52UL)
  let children = [
    (
      id0,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::row_col(
          @style.GridLine::index(1),
          @style.GridLine::index(2),
        ),
      ),
    ),
    (
      id1,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(
          row_start=@style.GridLine::index(1),
          column_start=@style.GridLine::span(2),
        ),
      ),
    ),
    (
      id2,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(row_start=@style.GridLine::index(1)),
      ),
    ),
  ]

  let sparse = place_raw_items(
    style_base.with_grid_auto_flow(@style.GridAutoFlow::Row),
    children,
  )
  assert_no_overlaps(sparse)
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, id0)), (0, 1, 1, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, id1)), (0, 1, 2, 4))
  assert_eq(item_rect_tuple(find_placed_by_id(sparse, id2)), (0, 1, 4, 5))

  let dense = place_raw_items(
    style_base.with_grid_auto_flow(@style.GridAutoFlow::RowDense),
    children,
  )
  assert_no_overlaps(dense)
  assert_eq(item_rect_tuple(find_placed_by_id(dense, id0)), (0, 1, 1, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, id1)), (0, 1, 2, 4))
  assert_eq(item_rect_tuple(find_placed_by_id(dense, id2)), (0, 1, 0, 1))
}

///|
test "REQ-03 & R-02: Column flow negative row -5 unplaced secondary widening and Step 4 sparse cursor wrap" {
  // Explicit 2 rows, 2 cols; Column flow (primary = col, secondary = row)
  // Item 0: row -5 (signed -2), col Auto -> unplaced secondary-definite widens min_s to -2
  // Item 1: row 1 (signed 0), col Auto -> ss=0 >= cursor_s(-2), stays in col 0 at row 0
  // Item 2: row -5 (signed -2), col Auto -> ss=-2 < cursor_s(0), wraps to col 1 at row -2
  // Item 3: row Auto, col Auto -> cursor at (col=1, row=-2), (1,-2) occupied -> lands at (col=1, row=-1)
  let style_col = @style.BoxStyle::default()
    .with_display(@style.Display::Grid)
    .with_grid_auto_flow(@style.GridAutoFlow::Column)
    .with_grid_template_rows([
      @style.GridTrackSize::px(30.0),
      @style.GridTrackSize::px(30.0),
    ])
    .with_grid_template_columns([
      @style.GridTrackSize::px(40.0),
      @style.GridTrackSize::px(40.0),
    ])
  let id0 = make_test_node_id(60UL)
  let id1 = make_test_node_id(61UL)
  let id2 = make_test_node_id(62UL)
  let id3 = make_test_node_id(63UL)

  let placed = place_raw_items(style_col, [
    (
      id0,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(row_start=@style.GridLine::index(-5)),
      ),
    ),
    (
      id1,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(row_start=@style.GridLine::index(1)),
      ),
    ),
    (
      id2,
      @style.BoxStyle::default().with_grid_placement(
        @style.GridPlacement::new(row_start=@style.GridLine::index(-5)),
      ),
    ),
    (id3, @style.BoxStyle::default()),
  ])
  assert_no_overlaps(placed)
  assert_eq(placed.row_neg_implicit, 2)
  assert_eq(placed.col_neg_implicit, 0)
  assert_eq(placed.row_tracks.length(), 4)
  assert_eq(placed.col_tracks.length(), 2)
  // Normalized rows shifted by +2: signed -2 -> 0, signed -1 -> 1, signed 0 -> 2
  assert_eq(item_rect_tuple(find_placed_by_id(placed, id0)), (0, 1, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(placed, id1)), (2, 3, 0, 1))
  assert_eq(item_rect_tuple(find_placed_by_id(placed, id2)), (0, 1, 1, 2))
  assert_eq(item_rect_tuple(find_placed_by_id(placed, id3)), (1, 2, 1, 2))
}
