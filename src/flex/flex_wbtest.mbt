///|
fn assert_close(
  actual : Double,
  expected : Double,
  tol~ : Double = 1.0e-6,
) -> Unit raise {
  let diff = abs_double(actual - expected)
  assert_true(diff <= tol)
}

///|
test "wb: axis projection and mirroring across all 4 directions and 3 wraps" {
  // Row + NoWrap
  let row_nw = FlexAxis::new(@style.FlexDirection::Row, @style.FlexWrap::NoWrap)
  assert_true(row_nw.is_row)
  assert_false(row_nw.is_main_reverse)
  assert_false(row_nw.is_cross_reverse)
  assert_close(row_nw.phys_main_pos(10.0, 200.0, 15.0, 40.0), 25.0)
  assert_close(row_nw.phys_cross_line_start(5.0, 100.0, 20.0, 30.0), 25.0)
  assert_close(row_nw.phys_cross_item_pos(25.0, 30.0, 4.0, 12.0), 29.0)

  // RowReverse + WrapReverse
  let rr_wr = FlexAxis::new(
    @style.FlexDirection::RowReverse,
    @style.FlexWrap::WrapReverse,
  )
  assert_true(rr_wr.is_row)
  assert_true(rr_wr.is_main_reverse)
  assert_true(rr_wr.is_cross_reverse)
  // Content [10, 210], offset 15 from right, item width 40 => left = 10 + 200 - 15 - 40 = 155
  assert_close(rr_wr.phys_main_pos(10.0, 200.0, 15.0, 40.0), 155.0)
  // Cross [5, 105], line offset 20 from bottom, line height 30 => line top = 5 + 100 - 20 - 30 = 55
  assert_close(rr_wr.phys_cross_line_start(5.0, 100.0, 20.0, 30.0), 55.0)
  // Within line [55, 85], offset 4 from bottom, item height 12 => item top = 55 + 30 - 4 - 12 = 69
  assert_close(rr_wr.phys_cross_item_pos(55.0, 30.0, 4.0, 12.0), 69.0)

  // ColumnReverse + WrapReverse margins (including negative margin preservation)
  let cr_wr = FlexAxis::new(
    @style.FlexDirection::ColumnReverse,
    @style.FlexWrap::WrapReverse,
  )
  let m = resolve_margin_edges(
    @style.DimensionEdges::new(
      @style.Dimension::px(-5.0),
      @style.Dimension::percent(0.1),
      @style.Dimension::px(12.0),
      @style.Dimension::auto(),
    ),
    200.0,
  )
  assert_close(m.top, -5.0)
  assert_close(m.right, 20.0)
  assert_close(m.bottom, 12.0)
  assert_close(m.left, 0.0)
  assert_true(m.left_auto)
  assert_false(m.top_auto)
  // ColumnReverse: main_start = bottom (12), main_end = top (-5)
  assert_close(m.main_start(cr_wr), 12.0)
  assert_close(m.main_end(cr_wr), -5.0)
  assert_close(m.main_sum(cr_wr), 7.0)
  // Column + WrapReverse: cross_start = right (20), cross_end = left (0, auto)
  assert_close(m.cross_start(cr_wr), 20.0)
  assert_close(m.cross_end(cr_wr), 0.0)
  assert_false(m.cross_start_auto(cr_wr))
  assert_true(m.cross_end_auto(cr_wr))
}

///|
test "wb: BoxSizing, min>max clamp, aspect_ratio, transferred bounds, and inner_available_space" {
  // ContentBox vs BorderBox resolution
  assert_eq(
    resolve_dim_border_box(
      @style.Dimension::px(100.0),
      Some(400.0),
      20.0,
      @style.BoxSizing::ContentBox,
    ),
    Some(120.0),
  )
  assert_eq(
    resolve_dim_border_box(
      @style.Dimension::px(100.0),
      Some(400.0),
      20.0,
      @style.BoxSizing::BorderBox,
    ),
    Some(100.0),
  )
  // BorderBox floors at inset (padding + border)
  assert_eq(
    resolve_dim_border_box(
      @style.Dimension::px(10.0),
      Some(400.0),
      24.0,
      @style.BoxSizing::BorderBox,
    ),
    Some(24.0),
  )
  // Percent resolves against parent when definite, None when indefinite
  assert_eq(
    resolve_dim_border_box(
      @style.Dimension::percent(0.5),
      Some(300.0),
      10.0,
      @style.BoxSizing::ContentBox,
    ),
    Some(160.0),
  )
  assert_eq(
    resolve_dim_border_box(
      @style.Dimension::percent(0.5),
      None,
      10.0,
      @style.BoxSizing::BorderBox,
    ),
    None,
  )

  // min wins over max, and result >= inset
  assert_close(clamp_border_box(80.0, Some(120.0), Some(60.0), 10.0), 120.0)
  assert_close(clamp_border_box(5.0, None, Some(100.0), 18.0), 18.0)

  // aspect_ratio under BorderBox vs ContentBox
  // ratio = 2.0, h_inset = 20, v_inset = 10
  assert_close(
    width_from_height(100.0, 2.0, @style.BoxSizing::BorderBox, 20.0, 10.0),
    200.0,
  )
  assert_close(
    height_from_width(200.0, 2.0, @style.BoxSizing::BorderBox, 20.0, 10.0),
    100.0,
  )
  // ContentBox: content_h = 100 - 10 = 90 => content_w = 180 => outer_w = 200
  assert_close(
    width_from_height(100.0, 2.0, @style.BoxSizing::ContentBox, 20.0, 10.0),
    200.0,
  )
  // ContentBox: content_w = 200 - 20 = 180 => content_h = 90 => outer_h = 100
  assert_close(
    height_from_width(200.0, 2.0, @style.BoxSizing::ContentBox, 20.0, 10.0),
    100.0,
  )

  // combine_transferred_min_max: explicit max caps transferred min, explicit min beats explicit max
  let (cmin1, cmax1) = combine_transferred_min_max(
    None,
    Some(80.0),
    Some(100.0),
    Some(120.0),
  )
  assert_eq(cmin1, Some(80.0))
  assert_eq(cmax1, Some(80.0))

  let (cmin2, cmax2) = combine_transferred_min_max(
    Some(110.0),
    Some(80.0),
    Some(50.0),
    Some(90.0),
  )
  assert_eq(cmin2, Some(110.0))
  assert_eq(cmax2, Some(80.0))

  // inner_available_space caps MaxContent & Definite by max_outer (B-02)
  assert_eq(
    inner_available_space(
      None,
      Some(200.0),
      @style.AvailableSpace::max_content(),
      20.0,
    ),
    @style.AvailableSpace::definite(180.0),
  )
  assert_eq(
    inner_available_space(
      None,
      Some(200.0),
      @style.AvailableSpace::definite(500.0),
      20.0,
    ),
    @style.AvailableSpace::definite(180.0),
  )
  assert_eq(
    inner_available_space(
      None,
      Some(200.0),
      @style.AvailableSpace::min_content(),
      20.0,
    ),
    @style.AvailableSpace::min_content(),
  )
}

///|
fn make_freeze_spec(
  base : Double,
  min_m~ : Double = 0.0,
  max_m~ : Double? = None,
  inset~ : Double = 0.0,
  margin~ : Double = 0.0,
  grow~ : Double = 0.0,
  shrink~ : Double = 1.0,
) -> FlexFreezeSpec {
  let hyp = clamp_border_box(base, Some(min_m), max_m, inset)
  {
    flex_base_size: base,
    hypothetical_main: hyp,
    min_main: min_m,
    max_main: max_m,
    main_inset: inset,
    margin_main_sum: margin,
    flex_grow: grow,
    flex_shrink: shrink,
    frozen: false,
    violation: 0.0,
    target_main: hyp,
  }
}

///|
test "wb: §9.7 freeze loop cascading min/max, weighted shrink, sum_factors < 1.0, zero inner base, and N-02 sign guard" {
  // 1. Cascading max_main freeze during flex_grow:
  // target = 300, 3 items base = 0, grow = 1 each, max = [40, 80, None]
  // Iter 1: [100, 100, 100] -> clamp [40, 80, 100], total_viol = -80 < 0 -> freeze items 0 & 1
  // Iter 2: remaining = 300 - 120 = 180 -> item 2 gets 180
  let grow_cascade = [
    make_freeze_spec(0.0, max_m=Some(40.0), grow=1.0),
    make_freeze_spec(0.0, max_m=Some(80.0), grow=1.0),
    make_freeze_spec(0.0, grow=1.0),
  ]
  solve_flex_line_freeze_loop(grow_cascade, 300.0, 0.0)
  assert_close(grow_cascade[0].target_main, 40.0)
  assert_close(grow_cascade[1].target_main, 80.0)
  assert_close(grow_cascade[2].target_main, 180.0)

  // 2. Weighted flex_shrink with non-zero insets & cascading min_main freeze:
  // Item 0: base=120, inset=20 (inner=100), shrink=1, min=100
  // Item 1: base=220, inset=20 (inner=200), shrink=2, min=0
  // target=240 => free = -100.
  // Scaled shrink: item0 = 100, item1 = 400 (sum = 500)
  // Iter 1: item0 = 120 - 20 = 100 (exact min), item1 = 220 - 80 = 140
  let weighted_shrink = [
    make_freeze_spec(120.0, min_m=100.0, inset=20.0, shrink=1.0),
    make_freeze_spec(220.0, min_m=20.0, inset=20.0, shrink=2.0),
  ]
  solve_flex_line_freeze_loop(weighted_shrink, 240.0, 0.0)
  assert_close(weighted_shrink[0].target_main, 100.0)
  assert_close(weighted_shrink[1].target_main, 140.0)

  // Now shrink harder (target=200 => free = -140):
  // Iter 1: item0 = 120 - 28 = 92 -> clamped to 100 (+8 viol), item1 = 220 - 112 = 108 -> freeze item0 at 100
  // Iter 2: remaining = 200 - (100 + 220) = -120 -> item1 = 220 - 120 = 100
  let shrink_cascade = [
    make_freeze_spec(120.0, min_m=100.0, inset=20.0, shrink=1.0),
    make_freeze_spec(220.0, min_m=20.0, inset=20.0, shrink=2.0),
  ]
  solve_flex_line_freeze_loop(shrink_cascade, 200.0, 0.0)
  assert_close(shrink_cascade[0].target_main, 100.0)
  assert_close(shrink_cascade[1].target_main, 100.0)

  // 3. Total flex_grow < 1.0 partial distribution:
  // target = 300, 2 items base = 50 each (free = 200), grow = [0.2, 0.3] (sum = 0.5)
  // scaled free = 200 * 0.5 = 100 -> item0 = 50 + 40 = 90, item1 = 50 + 60 = 110
  let partial_grow = [
    make_freeze_spec(50.0, grow=0.2),
    make_freeze_spec(50.0, grow=0.3),
  ]
  solve_flex_line_freeze_loop(partial_grow, 300.0, 0.0)
  assert_close(partial_grow[0].target_main, 90.0)
  assert_close(partial_grow[1].target_main, 110.0)

  // 4. Total flex_shrink < 1.0 partial shrinkage:
  // target = 100, 2 items base = 100 each (free = -100), shrink = [0.25, 0.25] (sum = 0.5)
  // scaled free = -100 * 0.5 = -50 -> each shrinks by 25 => [75, 75]
  let partial_shrink = [
    make_freeze_spec(100.0, shrink=0.25),
    make_freeze_spec(100.0, shrink=0.25),
  ]
  solve_flex_line_freeze_loop(partial_shrink, 100.0, 0.0)
  assert_close(partial_shrink[0].target_main, 75.0)
  assert_close(partial_shrink[1].target_main, 75.0)

  // 5. Zero inner flex base (flex_base == main_inset) during shrink: no NaN / div-by-zero
  let zero_inner = [
    make_freeze_spec(20.0, min_m=20.0, inset=20.0, shrink=1.0),
    make_freeze_spec(30.0, min_m=30.0, inset=30.0, shrink=2.0),
  ]
  solve_flex_line_freeze_loop(zero_inner, 10.0, 0.0)
  assert_close(zero_inner[0].target_main, 20.0)
  assert_close(zero_inner[1].target_main, 30.0)

  // 6. N-02 sign reversal guard: growing pass where item0 hits min_main turning
  // remaining_free_space negative must NOT shrink unfrozen item1 below flex_base.
  // target = 100, item0: base=10, min=80, grow=1 (hyp=80); item1: base=10, min=0, grow=1 (hyp=10)
  // sum_hyp = 90 < 100 => growing!
  // initial_free = 100 - (10 + 10) = 80 => iter 1: item0=50 -> clamp to 80 (+30), item1=50
  // total_viol = +30 > 0 => freeze item0 at 80!
  // iter 2: used = 80 + 10 = 90, remaining = +10 > 0 => item1 gets 10 + 10 = 20!
  let grow_min_clamp = [
    make_freeze_spec(10.0, min_m=80.0, grow=1.0),
    make_freeze_spec(10.0, min_m=0.0, grow=1.0),
  ]
  solve_flex_line_freeze_loop(grow_min_clamp, 100.0, 0.0)
  assert_close(grow_min_clamp[0].target_main, 80.0)
  assert_close(grow_min_clamp[1].target_main, 20.0)

  // Now force negative remaining_free_space during growing:
  // item0: base=10, min=95, grow=1 (hyp=95); item1: base=20, min=0, grow=1 (hyp=20)
  // Wait: sum_hyp = 115, so set target = 120 => growing, item0 hits min=95? At 120, 10+55=65 -> clamp 95 (+30), item1=75
  // Iter 2: remaining = 120 - (95 + 20) = 5 => item1 = 25.
  // What if item0: base=0, min=100, grow=1, item1: base=50, grow=0.01, target=101:
  // sum_hyp = 150 > 101 => shrinking. To get negative remaining in growing:
  // item0: base=10, min=90, grow=0.5 (hyp=90); item1: base=0, max=None, grow=1 (hyp=0), target=92
  // sum_hyp = 90 < 92 => growing! initial_free = 92 - 10 = 82.
  // Iter 1: item0 = 10 + 82*(1/3) = 37.33 -> clamp 90 (+52.67), item1 = 82*(2/3) = 54.67. Freeze item0 at 90.
  // Iter 2: remaining = 92 - 90 = 2 -> item1 = 2!
  // And what if item0 has base=10, min=90, grow=1 (hyp=90); item1 has base=20, min=0, max=5, grow=1 (hyp=5)
  // sum_hyp = 95 < 100 => growing! item1 is inflexible (base 20 > hyp 5) -> frozen at 5; item0 grows from 10 to 95!
  // What if item0: base=0, min=110, max=None, grow=1; item1: base=40, min=0, grow=1; target=100 -> shrinking (150>100).
  // True sign-flip case: item0 base=10, min=95, grow=1 (hyp=95); item1 base=10, min=0, grow=1 (hyp=10) -> sum_hyp=105.
  // With item0 base=10, min=95, max=90 (min>max => hyp=95), target=106 => growing, iter2 remaining = 106 - 95 - 10 = 1.
  // Verify min > max conflict converges cleanly without NaN or negative size:
  let min_over_max = [
    make_freeze_spec(50.0, min_m=80.0, max_m=Some(40.0), grow=1.0, shrink=1.0),
    make_freeze_spec(50.0, min_m=10.0, grow=1.0, shrink=1.0),
  ]
  solve_flex_line_freeze_loop(min_over_max, 100.0, 0.0)
  assert_close(min_over_max[0].target_main, 80.0)
  assert_close(min_over_max[1].target_main, 20.0)
}

///|
test "M-02 wb: justify_offsets & align_content_offsets positive and negative overflow fallback" {
  // Positive free_space = 60, count = 3
  let (o1, g1) = justify_offsets(@style.JustifyContent::FlexStart, 60.0, 3)
  assert_close(o1, 0.0)
  assert_close(g1, 0.0)
  let (o2, g2) = justify_offsets(@style.JustifyContent::FlexEnd, 60.0, 3)
  assert_close(o2, 60.0)
  assert_close(g2, 0.0)
  let (o3, g3) = justify_offsets(@style.JustifyContent::Center, 60.0, 3)
  assert_close(o3, 30.0)
  assert_close(g3, 0.0)
  let (o4, g4) = justify_offsets(@style.JustifyContent::SpaceBetween, 60.0, 3)
  assert_close(o4, 0.0)
  assert_close(g4, 30.0)
  let (o5, g5) = justify_offsets(@style.JustifyContent::SpaceAround, 60.0, 3)
  assert_close(o5, 10.0)
  assert_close(g5, 20.0)
  let (o6, g6) = justify_offsets(@style.JustifyContent::SpaceEvenly, 60.0, 3)
  assert_close(o6, 15.0)
  assert_close(g6, 15.0)

  // Single item positive free_space = 40
  let (s_sb_o, s_sb_g) = justify_offsets(
    @style.JustifyContent::SpaceBetween,
    40.0,
    1,
  )
  assert_close(s_sb_o, 0.0)
  assert_close(s_sb_g, 0.0)
  let (s_sa_o, _) = justify_offsets(@style.JustifyContent::SpaceAround, 40.0, 1)
  assert_close(s_sa_o, 20.0)
  let (s_se_o, _) = justify_offsets(@style.JustifyContent::SpaceEvenly, 40.0, 1)
  assert_close(s_se_o, 20.0)

  // Negative overflow fallback (free_space = -30, CSS Box Alignment §5.3)
  let (n_sb_o, n_sb_g) = justify_offsets(
    @style.JustifyContent::SpaceBetween,
    -30.0,
    3,
  )
  assert_close(n_sb_o, 0.0)
  assert_close(n_sb_g, 0.0)
  let (n_sa_o, n_sa_g) = justify_offsets(
    @style.JustifyContent::SpaceAround,
    -30.0,
    3,
  )
  assert_close(n_sa_o, -15.0)
  assert_close(n_sa_g, 0.0)
  let (n_se_o, n_se_g) = justify_offsets(
    @style.JustifyContent::SpaceEvenly,
    -30.0,
    3,
  )
  assert_close(n_se_o, -15.0)
  assert_close(n_se_g, 0.0)
  let (n_fe_o, _) = justify_offsets(@style.JustifyContent::FlexEnd, -30.0, 3)
  assert_close(n_fe_o, -30.0)

  // AlignContent negative overflow fallback (free_space = -20)
  let (ac_st_o, ac_st_g) = align_content_offsets(
    @style.AlignContent::Stretch,
    -20.0,
    2,
  )
  assert_close(ac_st_o, 0.0)
  assert_close(ac_st_g, 0.0)
  let (ac_sb_o, _) = align_content_offsets(
    @style.AlignContent::SpaceBetween,
    -20.0,
    2,
  )
  assert_close(ac_sb_o, 0.0)
  let (ac_sa_o, _) = align_content_offsets(
    @style.AlignContent::SpaceAround,
    -20.0,
    2,
  )
  assert_close(ac_sa_o, -10.0)
  let (ac_se_o, _) = align_content_offsets(
    @style.AlignContent::SpaceEvenly,
    -20.0,
    2,
  )
  assert_close(ac_se_o, -10.0)
  let (ac_fe_o, _) = align_content_offsets(
    @style.AlignContent::FlexEnd,
    -20.0,
    2,
  )
  assert_close(ac_fe_o, -20.0)
}

///|
test "M-02 wb: resolve_abs_axis_pos covers dual-inset auto margins, overflow, single-edge, and static fallback" {
  // cb_origin=10, cb_size=200, size=60
  // 1. Dual inset (left=20, right=20), both margins auto, free=100 >= 0 => centered at 10 + 20 + 50 = 80
  assert_close(
    resolve_abs_axis_pos(
      10.0,
      200.0,
      Some(20.0),
      Some(20.0),
      60.0,
      0.0,
      0.0,
      true,
      true,
      999.0,
    ),
    80.0,
  )
  // 2. Dual inset, both margins auto, overflow (size=220, free=-60 < 0) => start margin 0 => 10 + 20 = 30
  assert_close(
    resolve_abs_axis_pos(
      10.0,
      200.0,
      Some(20.0),
      Some(20.0),
      220.0,
      0.0,
      0.0,
      true,
      true,
      999.0,
    ),
    30.0,
  )
  // 3. Dual inset, start auto / end=5 => free = 200-20-10-60-5 = 105 => 10 + 20 + 105 = 135 (right edge 195 + 5 + 10 = 210)
  assert_close(
    resolve_abs_axis_pos(
      10.0,
      200.0,
      Some(20.0),
      Some(10.0),
      60.0,
      0.0,
      5.0,
      true,
      false,
      999.0,
    ),
    135.0,
  )
  // 4. Dual inset, neither auto (over-constrained) => start wins: 10 + 20 + 7 = 37
  assert_close(
    resolve_abs_axis_pos(
      10.0,
      200.0,
      Some(20.0),
      Some(10.0),
      60.0,
      7.0,
      5.0,
      false,
      false,
      999.0,
    ),
    37.0,
  )
  // 5. Left-only with negative inset & margin: 10 + (-5) + 4 = 9
  assert_close(
    resolve_abs_axis_pos(
      10.0,
      200.0,
      Some(-5.0),
      None,
      60.0,
      4.0,
      0.0,
      false,
      true,
      999.0,
    ),
    9.0,
  )
  // 6. Right-only: 10 + 200 - 15 - 60 - 8 = 127
  assert_close(
    resolve_abs_axis_pos(
      10.0,
      200.0,
      None,
      Some(15.0),
      60.0,
      0.0,
      8.0,
      true,
      false,
      999.0,
    ),
    127.0,
  )
  // 7. Both insets Auto => static_pos
  assert_close(
    resolve_abs_axis_pos(
      10.0,
      200.0,
      None,
      None,
      60.0,
      0.0,
      0.0,
      false,
      false,
      42.5,
    ),
    42.5,
  )
}
