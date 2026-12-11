///|
fn[T : Debug] assert_debug_repr(value : T) -> Unit raise {
  let repr = Debug::to_repr(value)
  assert_true(repr.to_string().length() > 0)
}

///|
fn[T : Hash] hash_of(value : T) -> Int {
  let hasher = Hasher()
  value.hash_combine(hasher)
  hasher.finalize()
}

///|
fn is_positive_zero(v : Double) -> Bool {
  v == 0.0 && v.reinterpret_as_uint64() == 0UL
}

///|
fn assert_no_repeat(tracks : Array[@style.GridTrackSize]) -> Unit raise {
  for i = 0; i < tracks.length(); i = i + 1 {
    match tracks[i] {
      @style.GridTrackSize::Repeat(_, _) =>
        fail("expected flat track list without Repeat")
      _ => ()
    }
  }
}

///|
test "REQ-05: AvailableSpace construction, sanitization, and helpers" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  // Positive finite
  let d = @style.AvailableSpace::definite(120.5)
  assert_true(d.is_definite())
  assert_eq(d.into_option(), Some(120.5))
  assert_eq(d, d)
  assert_debug_repr(d)

  // +Inf maps to MaxContent
  assert_eq(
    @style.AvailableSpace::definite(pos_inf),
    @style.AvailableSpace::max_content(),
  )
  assert_false(@style.AvailableSpace::max_content().is_definite())
  assert_eq(@style.AvailableSpace::max_content().into_option(), None)

  // MinContent
  assert_false(@style.AvailableSpace::min_content().is_definite())
  assert_eq(@style.AvailableSpace::min_content().into_option(), None)
  assert_true(
    @style.AvailableSpace::min_content() != @style.AvailableSpace::max_content(),
  )

  // NaN, -Inf, negative, and -0.0 map to Definite(+0.0)
  let zero = @style.AvailableSpace::definite(0.0)
  for bad in [nan, neg_inf, -10.0, neg_zero] {
    let s = @style.AvailableSpace::definite(bad)
    assert_eq(s, zero)
    assert_eq(s, s)
    assert_eq(hash_of(s), hash_of(zero))
    match s {
      @style.AvailableSpace::Definite(v) => assert_true(is_positive_zero(v))
      _ => fail("expected Definite(0.0)")
    }
  }

  // try_definite
  assert_eq(
    @style.AvailableSpace::try_definite(0.0),
    Some(@style.AvailableSpace::definite(0.0)),
  )
  assert_eq(
    @style.AvailableSpace::try_definite(neg_zero),
    Some(@style.AvailableSpace::definite(0.0)),
  )
  assert_eq(
    @style.AvailableSpace::try_definite(50.0),
    Some(@style.AvailableSpace::definite(50.0)),
  )
  assert_eq(@style.AvailableSpace::try_definite(-0.001), None)
  assert_eq(@style.AvailableSpace::try_definite(nan), None)
  assert_eq(@style.AvailableSpace::try_definite(pos_inf), None)
  assert_eq(@style.AvailableSpace::try_definite(neg_inf), None)
}

///|
test "REQ-05: Dimension sanitization, negative support, proportion Percent, and resolve" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  // Auto & zero (read-only enum supports pattern matching externally)
  let auto = @style.Dimension::auto()
  assert_true(auto.is_auto())
  assert_eq(auto.resolve(100.0), None)
  match auto {
    @style.Dimension::Auto => ()
    _ => fail("expected Dimension::Auto")
  }

  let zero = @style.Dimension::zero()
  assert_false(zero.is_auto())
  assert_eq(zero.resolve(100.0), Some(0.0))

  // Negative finite allowed for margin/inset
  let neg_px = @style.Dimension::px(-16.5)
  assert_eq(neg_px.resolve(200.0), Some(-16.5))
  let neg_pct = @style.Dimension::percent(-0.25)
  assert_eq(neg_pct.resolve(200.0), Some(-50.0))

  // Proportion convention: 0.5 == 50%, 1.0 == 100%
  assert_eq(@style.Dimension::percent(0.5).resolve(200.0), Some(100.0))
  assert_eq(@style.Dimension::percent(1.0).resolve(200.0), Some(200.0))

  // Non-finite and -0.0 sanitized to +0.0
  for bad in [nan, pos_inf, neg_inf, neg_zero] {
    let p = @style.Dimension::px(bad)
    assert_eq(p, zero)
    assert_eq(p, p)
    assert_eq(hash_of(p), hash_of(zero))
    match p {
      @style.Dimension::Px(v) => assert_true(is_positive_zero(v))
      _ => fail("expected Px(0.0)")
    }

    let pct = @style.Dimension::percent(bad)
    let zero_pct = @style.Dimension::percent(0.0)
    assert_eq(pct, zero_pct)
    assert_eq(pct, pct)
    assert_eq(hash_of(pct), hash_of(zero_pct))
    match pct {
      @style.Dimension::Percent(v) => assert_true(is_positive_zero(v))
      _ => fail("expected Percent(0.0)")
    }
  }

  // resolve with invalid or negative basis -> 0.0 (positive zero)
  for bad_basis in [nan, pos_inf, neg_inf, -100.0, -0.0, 0.0] {
    match @style.Dimension::percent(-0.5).resolve(bad_basis) {
      Some(v) => assert_true(is_positive_zero(v))
      None => fail("expected Some(0.0)")
    }
    match @style.Dimension::percent(0.5).resolve(bad_basis) {
      Some(v) => assert_true(is_positive_zero(v))
      None => fail("expected Some(0.0)")
    }
  }

  // resolve multiplication overflow sanitized to finite 0.0
  match @style.Dimension::percent(10.0).resolve(1.0e308) {
    Some(v) => assert_true(is_positive_zero(v))
    None => fail("expected Some(0.0) on overflow")
  }
  match @style.Dimension::percent(-10.0).resolve(1.0e308) {
    Some(v) => assert_true(is_positive_zero(v))
    None => fail("expected Some(0.0) on negative overflow")
  }

  // try_px / try_percent
  assert_eq(@style.Dimension::try_px(-8.0), Some(@style.Dimension::px(-8.0)))
  assert_eq(
    @style.Dimension::try_px(neg_zero),
    Some(@style.Dimension::zero()),
  )
  assert_eq(@style.Dimension::try_px(nan), None)
  assert_eq(@style.Dimension::try_px(pos_inf), None)
  assert_eq(
    @style.Dimension::try_percent(-0.5),
    Some(@style.Dimension::percent(-0.5)),
  )
  assert_eq(@style.Dimension::try_percent(neg_inf), None)
  assert_debug_repr(neg_pct)
}

///|
test "REQ-05: LengthPercentage non-negative sanitization and resolve" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  let zero_px = @style.LengthPercentage::zero()
  let zero_pct = @style.LengthPercentage::percent(0.0)
  assert_eq(@style.LengthPercentage::px(12.5).resolve(100.0), 12.5)
  assert_eq(@style.LengthPercentage::percent(0.25).resolve(200.0), 50.0)
  assert_eq(@style.LengthPercentage::percent(1.0).resolve(200.0), 200.0)

  // Negative, NaN, ±Inf, -0.0 clamp to +0.0
  for bad in [-10.0, -0.0001, nan, pos_inf, neg_inf, neg_zero] {
    let p = @style.LengthPercentage::px(bad)
    assert_eq(p, zero_px)
    assert_eq(p, p)
    assert_eq(hash_of(p), hash_of(zero_px))
    assert_true(is_positive_zero(p.resolve(100.0)))

    let pct = @style.LengthPercentage::percent(bad)
    assert_eq(pct, zero_pct)
    assert_eq(pct, pct)
    assert_eq(hash_of(pct), hash_of(zero_pct))
    assert_true(is_positive_zero(pct.resolve(100.0)))
  }

  // resolve with non-finite or negative basis -> +0.0
  for bad_basis in [nan, pos_inf, neg_inf, -50.0, neg_zero, 0.0] {
    assert_true(
      is_positive_zero(
        @style.LengthPercentage::percent(0.5).resolve(bad_basis),
      ),
    )
  }

  // resolve overflow sanitized to +0.0
  assert_true(
    is_positive_zero(@style.LengthPercentage::percent(10.0).resolve(1.0e308)),
  )

  // try_px / try_percent
  assert_eq(
    @style.LengthPercentage::try_px(0.0),
    Some(@style.LengthPercentage::zero()),
  )
  assert_eq(
    @style.LengthPercentage::try_px(neg_zero),
    Some(@style.LengthPercentage::zero()),
  )
  assert_eq(@style.LengthPercentage::try_px(-1.0), None)
  assert_eq(@style.LengthPercentage::try_px(nan), None)
  assert_eq(
    @style.LengthPercentage::try_percent(0.75),
    Some(@style.LengthPercentage::percent(0.75)),
  )
  assert_eq(@style.LengthPercentage::try_percent(-0.1), None)
  assert_eq(@style.LengthPercentage::try_percent(pos_inf), None)
  assert_debug_repr(zero_pct)
}

///|
test "REQ-05: DimensionEdges, LengthPercentageEdges, BoxSizing, Display, Position, Overflow" {
  let de_zero = @style.DimensionEdges::zero()
  assert_eq(de_zero.top, @style.Dimension::zero())
  assert_eq(de_zero.right, @style.Dimension::zero())
  assert_eq(de_zero.bottom, @style.Dimension::zero())
  assert_eq(de_zero.left, @style.Dimension::zero())

  let de_auto = @style.DimensionEdges::auto()
  assert_eq(de_auto.top, @style.Dimension::auto())
  assert_eq(de_auto.right, @style.Dimension::auto())
  assert_eq(de_auto.bottom, @style.Dimension::auto())
  assert_eq(de_auto.left, @style.Dimension::auto())

  let de_xy = @style.DimensionEdges::xy(
    @style.Dimension::px(12.0),
    @style.Dimension::px(4.0),
  )
  assert_eq(de_xy.top, @style.Dimension::px(4.0))
  assert_eq(de_xy.bottom, @style.Dimension::px(4.0))
  assert_eq(de_xy.left, @style.Dimension::px(12.0))
  assert_eq(de_xy.right, @style.Dimension::px(12.0))

  let de_uni = @style.DimensionEdges::uniform(@style.Dimension::percent(0.1))
  assert_eq(
    de_uni,
    @style.DimensionEdges::new(
      @style.Dimension::percent(0.1),
      @style.Dimension::percent(0.1),
      @style.Dimension::percent(0.1),
      @style.Dimension::percent(0.1),
    ),
  )

  let lpe_zero = @style.LengthPercentageEdges::zero()
  assert_eq(lpe_zero.top, @style.LengthPercentage::zero())
  let lpe_xy = @style.LengthPercentageEdges::xy(
    @style.LengthPercentage::px(8.0),
    @style.LengthPercentage::px(2.0),
  )
  assert_eq(lpe_xy.left, @style.LengthPercentage::px(8.0))
  assert_eq(lpe_xy.right, @style.LengthPercentage::px(8.0))
  assert_eq(lpe_xy.top, @style.LengthPercentage::px(2.0))
  assert_eq(lpe_xy.bottom, @style.LengthPercentage::px(2.0))
  assert_eq(
    @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(5.0)),
    @style.LengthPercentageEdges::new(
      @style.LengthPercentage::px(5.0),
      @style.LengthPercentage::px(5.0),
      @style.LengthPercentage::px(5.0),
      @style.LengthPercentage::px(5.0),
    ),
  )

  // Defaults & enum variants
  assert_eq(@style.BoxSizing::default(), @style.BoxSizing::BorderBox)
  assert_true(@style.BoxSizing::BorderBox != @style.BoxSizing::ContentBox)

  assert_eq(@style.Display::default(), @style.Display::Flex)
  let displays = [
    @style.Display::Flex,
    @style.Display::Grid,
    @style.Display::Block,
    @style.Display::None,
  ]
  for i = 0; i < displays.length(); i = i + 1 {
    assert_eq(displays[i], displays[i])
    assert_debug_repr(displays[i])
    for j = i + 1; j < displays.length(); j = j + 1 {
      assert_true(displays[i] != displays[j])
    }
  }

  assert_eq(@style.Position::default(), @style.Position::Relative)
  assert_true(@style.Position::Relative != @style.Position::Absolute)

  assert_eq(@style.Overflow::default(), @style.Overflow::Visible)
  let overflows = [
    @style.Overflow::Visible,
    @style.Overflow::Hidden,
    @style.Overflow::Scroll,
    @style.Overflow::Clip,
  ]
  for i = 0; i < overflows.length(); i = i + 1 {
    assert_eq(overflows[i], overflows[i])
    for j = i + 1; j < overflows.length(); j = j + 1 {
      assert_true(overflows[i] != overflows[j])
    }
  }

  let oa_vis = @style.OverflowAxes::visible()
  assert_eq(oa_vis, @style.OverflowAxes::default())
  assert_eq(oa_vis.x, @style.Overflow::Visible)
  assert_eq(oa_vis.y, @style.Overflow::Visible)
  let oa_both = @style.OverflowAxes::both(@style.Overflow::Clip)
  assert_eq(
    oa_both,
    @style.OverflowAxes::xy(@style.Overflow::Clip, @style.Overflow::Clip),
  )
  assert_eq(
    hash_of(oa_both),
    hash_of(
      @style.OverflowAxes::{
        x: @style.Overflow::Clip,
        y: @style.Overflow::Clip,
      },
    ),
  )
  assert_debug_repr(de_xy)
  assert_debug_repr(lpe_xy)
  assert_debug_repr(oa_both)
}

///|
test "REQ-06: Flexbox complete 6 enums, defaults, and helpers" {
  assert_eq(@style.FlexDirection::default(), @style.FlexDirection::Row)
  assert_true(@style.FlexDirection::Row.is_row())
  assert_false(@style.FlexDirection::Row.is_column())
  assert_false(@style.FlexDirection::Row.is_reverse())
  assert_true(@style.FlexDirection::RowReverse.is_row())
  assert_true(@style.FlexDirection::RowReverse.is_reverse())
  assert_true(@style.FlexDirection::Column.is_column())
  assert_false(@style.FlexDirection::Column.is_reverse())
  assert_true(@style.FlexDirection::ColumnReverse.is_column())
  assert_true(@style.FlexDirection::ColumnReverse.is_reverse())

  assert_eq(@style.FlexWrap::default(), @style.FlexWrap::NoWrap)
  let wraps = [
    @style.FlexWrap::NoWrap,
    @style.FlexWrap::Wrap,
    @style.FlexWrap::WrapReverse,
  ]
  for i = 0; i < wraps.length(); i = i + 1 {
    for j = i + 1; j < wraps.length(); j = j + 1 {
      assert_true(wraps[i] != wraps[j])
    }
  }

  assert_eq(@style.JustifyContent::default(), @style.JustifyContent::FlexStart)
  let justifies = [
    @style.JustifyContent::FlexStart,
    @style.JustifyContent::FlexEnd,
    @style.JustifyContent::Center,
    @style.JustifyContent::SpaceBetween,
    @style.JustifyContent::SpaceAround,
    @style.JustifyContent::SpaceEvenly,
  ]
  for i = 0; i < justifies.length(); i = i + 1 {
    assert_debug_repr(justifies[i])
    for j = i + 1; j < justifies.length(); j = j + 1 {
      assert_true(justifies[i] != justifies[j])
    }
  }

  assert_eq(@style.AlignItems::default(), @style.AlignItems::Stretch)
  let align_items = [
    @style.AlignItems::Stretch,
    @style.AlignItems::FlexStart,
    @style.AlignItems::FlexEnd,
    @style.AlignItems::Center,
    @style.AlignItems::Baseline,
  ]
  for i = 0; i < align_items.length(); i = i + 1 {
    assert_eq(@style.AlignSelf::Auto.resolve(align_items[i]), align_items[i])
    assert_eq(
      @style.AlignSelf::Stretch.resolve(align_items[i]),
      @style.AlignItems::Stretch,
    )
    assert_eq(
      @style.AlignSelf::FlexStart.resolve(align_items[i]),
      @style.AlignItems::FlexStart,
    )
    assert_eq(
      @style.AlignSelf::FlexEnd.resolve(align_items[i]),
      @style.AlignItems::FlexEnd,
    )
    assert_eq(
      @style.AlignSelf::Center.resolve(align_items[i]),
      @style.AlignItems::Center,
    )
    assert_eq(
      @style.AlignSelf::Baseline.resolve(align_items[i]),
      @style.AlignItems::Baseline,
    )
  }

  assert_eq(@style.AlignSelf::default(), @style.AlignSelf::Auto)
  assert_eq(@style.AlignContent::default(), @style.AlignContent::Stretch)
  let align_contents = [
    @style.AlignContent::Stretch,
    @style.AlignContent::FlexStart,
    @style.AlignContent::FlexEnd,
    @style.AlignContent::Center,
    @style.AlignContent::SpaceBetween,
    @style.AlignContent::SpaceAround,
    @style.AlignContent::SpaceEvenly,
  ]
  for i = 0; i < align_contents.length(); i = i + 1 {
    assert_debug_repr(align_contents[i])
    for j = i + 1; j < align_contents.length(); j = j + 1 {
      assert_true(align_contents[i] != align_contents[j])
    }
  }
}

///|
test "REQ-06: CSS Grid tracks, sanitization, Repeat expansion, GridAutoFlow, GridLine, GridPlacement" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  // GridMinTrack sanitization
  for bad in [-5.0, nan, pos_inf, neg_inf, neg_zero] {
    assert_eq(@style.GridMinTrack::px(bad), @style.GridMinTrack::px(0.0))
    assert_eq(
      @style.GridMinTrack::percent(bad),
      @style.GridMinTrack::percent(0.0),
    )
  }
  assert_eq(@style.GridMinTrack::try_px(-1.0), None)
  assert_eq(@style.GridMinTrack::try_px(nan), None)
  assert_eq(
    @style.GridMinTrack::try_px(24.0),
    Some(@style.GridMinTrack::px(24.0)),
  )
  assert_eq(
    @style.GridMinTrack::try_percent(0.5),
    Some(@style.GridMinTrack::percent(0.5)),
  )
  assert_eq(@style.GridMinTrack::try_percent(-0.2), None)
  assert_true(@style.GridMinTrack::auto() != @style.GridMinTrack::min_content())
  assert_true(
    @style.GridMinTrack::min_content() != @style.GridMinTrack::max_content(),
  )

  // GridMaxTrack sanitization
  for bad in [-5.0, nan, pos_inf, neg_inf, neg_zero] {
    assert_eq(@style.GridMaxTrack::px(bad), @style.GridMaxTrack::px(0.0))
    assert_eq(
      @style.GridMaxTrack::percent(bad),
      @style.GridMaxTrack::percent(0.0),
    )
    assert_eq(@style.GridMaxTrack::fr(bad), @style.GridMaxTrack::fr(0.0))
  }
  assert_eq(
    @style.GridMaxTrack::try_px(10.0),
    Some(@style.GridMaxTrack::px(10.0)),
  )
  assert_eq(
    @style.GridMaxTrack::try_percent(0.25),
    Some(@style.GridMaxTrack::percent(0.25)),
  )
  assert_eq(
    @style.GridMaxTrack::try_fr(1.5),
    Some(@style.GridMaxTrack::fr(1.5)),
  )
  assert_eq(@style.GridMaxTrack::try_fr(-0.5), None)
  assert_eq(@style.GridMaxTrack::try_fr(pos_inf), None)

  // GridTrackSize sanitization
  for bad in [-2.0, nan, pos_inf, neg_inf, neg_zero] {
    assert_eq(@style.GridTrackSize::px(bad), @style.GridTrackSize::px(0.0))
    assert_eq(
      @style.GridTrackSize::percent(bad),
      @style.GridTrackSize::percent(0.0),
    )
    assert_eq(@style.GridTrackSize::fr(bad), @style.GridTrackSize::fr(0.0))
  }
  assert_eq(
    @style.GridTrackSize::try_px(40.0),
    Some(@style.GridTrackSize::px(40.0)),
  )
  assert_eq(
    @style.GridTrackSize::try_percent(0.5),
    Some(@style.GridTrackSize::percent(0.5)),
  )
  assert_eq(
    @style.GridTrackSize::try_fr(2.0),
    Some(@style.GridTrackSize::fr(2.0)),
  )
  assert_eq(@style.GridTrackSize::try_px(nan), None)
  assert_eq(@style.GridTrackSize::try_percent(-0.1), None)
  assert_eq(@style.GridTrackSize::try_fr(neg_inf), None)

  // MinMax & Repeat expansion
  let mm = @style.GridTrackSize::minmax(
    @style.GridMinTrack::px(100.0),
    @style.GridMaxTrack::fr(1.0),
  )
  let rep_src = [@style.GridTrackSize::px(20.0), mm]
  let rep = @style.GridTrackSize::repeat(3, rep_src)
  // Mutating caller array must not affect constructed Repeat.
  rep_src.push(@style.GridTrackSize::auto())
  let expanded = @style.GridTrackSize::expand_tracks([
    @style.GridTrackSize::auto(),
    rep,
    @style.GridTrackSize::min_content(),
  ])
  assert_no_repeat(expanded)
  assert_eq(expanded.length(), 8)
  assert_eq(expanded[0], @style.GridTrackSize::auto())
  assert_eq(expanded[1], @style.GridTrackSize::px(20.0))
  assert_eq(expanded[2], mm)
  assert_eq(expanded[3], @style.GridTrackSize::px(20.0))
  assert_eq(expanded[4], mm)
  assert_eq(expanded[5], @style.GridTrackSize::px(20.0))
  assert_eq(expanded[6], mm)
  assert_eq(expanded[7], @style.GridTrackSize::min_content())

  // Zero, negative, empty inner, and nested Repeat expansion
  assert_eq(
    @style.GridTrackSize::expand_tracks([
      @style.GridTrackSize::repeat(0, [@style.GridTrackSize::auto()]),
      @style.GridTrackSize::repeat(-5, [@style.GridTrackSize::fr(1.0)]),
      @style.GridTrackSize::repeat(10, []),
      @style.GridTrackSize::repeat(1000000, [
        @style.GridTrackSize::repeat(0, [@style.GridTrackSize::auto()]),
      ]),
    ]),
    [],
  )

  let nested = @style.GridTrackSize::repeat(2, [
    @style.GridTrackSize::px(10.0),
    @style.GridTrackSize::repeat(3, [@style.GridTrackSize::fr(1.0)]),
  ])
  let nested_exp = @style.GridTrackSize::expand_tracks([nested])
  assert_no_repeat(nested_exp)
  assert_eq(nested_exp.length(), 8)
  assert_eq(nested_exp[0], @style.GridTrackSize::px(10.0))
  assert_eq(nested_exp[1], @style.GridTrackSize::fr(1.0))
  assert_eq(nested_exp[3], @style.GridTrackSize::fr(1.0))
  assert_eq(nested_exp[4], @style.GridTrackSize::px(10.0))
  assert_eq(nested_exp[7], @style.GridTrackSize::fr(1.0))

  // Deep nesting protection (exceeding max recursion depth terminates cleanly)
  let mut deep = @style.GridTrackSize::px(1.0)
  for _i = 0; _i < 24; _i = _i + 1 {
    deep = @style.GridTrackSize::repeat(1, [deep])
  }
  let deep_exp = @style.GridTrackSize::expand_tracks([deep])
  assert_no_repeat(deep_exp)
  assert_eq(deep_exp, [])

  // Recursive Eq, Hash, and Debug (Risk R-03)
  let nested_copy = @style.GridTrackSize::repeat(2, [
    @style.GridTrackSize::px(10.0),
    @style.GridTrackSize::repeat(3, [@style.GridTrackSize::fr(1.0)]),
  ])
  assert_eq(nested, nested_copy)
  assert_eq(hash_of(nested), hash_of(nested_copy))
  assert_debug_repr(nested)

  // GridAutoFlow
  assert_eq(@style.GridAutoFlow::default(), @style.GridAutoFlow::Row)
  let flows = [
    @style.GridAutoFlow::Row,
    @style.GridAutoFlow::Column,
    @style.GridAutoFlow::RowDense,
    @style.GridAutoFlow::ColumnDense,
  ]
  for i = 0; i < flows.length(); i = i + 1 {
    assert_debug_repr(flows[i])
    for j = i + 1; j < flows.length(); j = j + 1 {
      assert_true(flows[i] != flows[j])
    }
  }

  // GridLine normalization
  assert_true(@style.GridLine::auto().is_auto())
  assert_eq(@style.GridLine::index(0), @style.GridLine::auto())
  assert_eq(@style.GridLine::try_index(0), None)
  assert_eq(@style.GridLine::try_index(2), Some(@style.GridLine::index(2)))
  assert_eq(@style.GridLine::try_index(-1), Some(@style.GridLine::index(-1)))
  assert_false(@style.GridLine::index(-1).is_auto())
  assert_eq(@style.GridLine::span(0), @style.GridLine::span(1))
  assert_eq(@style.GridLine::span(-10), @style.GridLine::span(1))
  assert_eq(@style.GridLine::try_span(0), None)
  assert_eq(@style.GridLine::try_span(-3), None)
  assert_eq(@style.GridLine::try_span(4), Some(@style.GridLine::span(4)))

  // GridPlacement
  let gp = @style.GridPlacement::auto()
  assert_eq(gp, @style.GridPlacement::default())
  assert_eq(gp.row_start, @style.GridLine::auto())
  assert_eq(gp.row_end, @style.GridLine::auto())
  assert_eq(gp.column_start, @style.GridLine::auto())
  assert_eq(gp.column_end, @style.GridLine::auto())

  let gp2 = @style.GridPlacement::row_col(
    @style.GridLine::index(2),
    @style.GridLine::index(1),
  )
    .with_row_end(@style.GridLine::span(2))
    .with_column_end(@style.GridLine::index(-1))
  assert_eq(
    gp2,
    @style.GridPlacement::new(
      row_start=@style.GridLine::index(2),
      row_end=@style.GridLine::span(2),
      column_start=@style.GridLine::index(1),
      column_end=@style.GridLine::index(-1),
    ),
  )
  let gp3 = gp
    .with_row(@style.GridLine::index(1), @style.GridLine::span(3))
    .with_column(@style.GridLine::index(2), @style.GridLine::index(5))
    .with_row_start(@style.GridLine::index(2))
    .with_column_start(@style.GridLine::index(1))
  assert_eq(gp3.row_start, @style.GridLine::index(2))
  assert_eq(gp3.row_end, @style.GridLine::span(3))
  assert_eq(gp3.column_start, @style.GridLine::index(1))
  assert_eq(gp3.column_end, @style.GridLine::index(5))
  assert_debug_repr(gp2)
}

///|
test "REQ-07: BoxStyle::default() matches D-08 authoritative table across all 33 fields" {
  let s = @style.BoxStyle::default()
  assert_eq(s.display(), @style.Display::Flex)
  assert_eq(s.position(), @style.Position::Relative)
  assert_eq(s.box_sizing(), @style.BoxSizing::BorderBox)
  assert_eq(s.overflow(), @style.OverflowAxes::visible())
  assert_eq(s.width(), @style.Dimension::auto())
  assert_eq(s.height(), @style.Dimension::auto())
  assert_eq(s.min_width(), @style.Dimension::auto())
  assert_eq(s.min_height(), @style.Dimension::auto())
  assert_eq(s.max_width(), @style.Dimension::auto())
  assert_eq(s.max_height(), @style.Dimension::auto())
  assert_eq(s.aspect_ratio(), None)
  assert_eq(s.margin(), @style.DimensionEdges::zero())
  assert_eq(s.padding(), @style.LengthPercentageEdges::zero())
  assert_eq(s.border(), @style.LengthPercentageEdges::zero())
  assert_eq(s.inset(), @style.DimensionEdges::auto())
  assert_eq(s.row_gap(), @style.LengthPercentage::zero())
  assert_eq(s.column_gap(), @style.LengthPercentage::zero())
  assert_eq(s.order(), 0)
  assert_eq(s.flex_direction(), @style.FlexDirection::Row)
  assert_eq(s.flex_wrap(), @style.FlexWrap::NoWrap)
  assert_eq(s.justify_content(), @style.JustifyContent::FlexStart)
  assert_eq(s.align_items(), @style.AlignItems::Stretch)
  assert_eq(s.align_self(), @style.AlignSelf::Auto)
  assert_eq(s.align_content(), @style.AlignContent::Stretch)
  assert_eq(s.flex_grow(), 0.0)
  assert_eq(s.flex_shrink(), 1.0)
  assert_eq(s.flex_basis(), @style.Dimension::auto())
  assert_eq(s.grid_template_rows(), [])
  assert_eq(s.grid_template_columns(), [])
  assert_eq(s.grid_auto_rows(), [])
  assert_eq(s.grid_auto_columns(), [])
  assert_eq(s.grid_auto_flow(), @style.GridAutoFlow::Row)
  assert_eq(s.grid_placement(), @style.GridPlacement::auto())
  assert_eq(s, s)
  assert_debug_repr(s)
}

///|
test "REQ-07: BoxStyle functional modifiers, defensive immutability, and R-03 Eq/Hash/Debug" {
  let rows_in = [
    @style.GridTrackSize::px(48.0),
    @style.GridTrackSize::repeat(2, [
      @style.GridTrackSize::minmax(
        @style.GridMinTrack::min_content(),
        @style.GridMaxTrack::fr(1.0),
      ),
    ]),
  ]
  let cols_in = [@style.GridTrackSize::fr(1.0), @style.GridTrackSize::fr(2.0)]
  let auto_rows_in = [@style.GridTrackSize::auto()]
  let auto_cols_in = [@style.GridTrackSize::px(120.0)]

  let base = @style.BoxStyle::default()
  let styled = base
    .with_display(@style.Display::Grid)
    .with_position(@style.Position::Absolute)
    .with_box_sizing(@style.BoxSizing::ContentBox)
    .with_overflow_x(@style.Overflow::Hidden)
    .with_overflow_y(@style.Overflow::Scroll)
    .with_size(@style.Dimension::px(320.0), @style.Dimension::percent(0.5))
    .with_min_width(@style.Dimension::px(100.0))
    .with_min_height(@style.Dimension::px(50.0))
    .with_max_width(@style.Dimension::px(640.0))
    .with_max_height(@style.Dimension::px(480.0))
    .with_aspect_ratio(Some(16.0 / 9.0))
    .with_margin(@style.DimensionEdges::uniform(@style.Dimension::px(-4.0)))
    .with_padding(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(8.0)),
    )
    .with_border(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(1.0)),
    )
    .with_inset(
      @style.DimensionEdges::xy(
        @style.Dimension::px(10.0),
        @style.Dimension::auto(),
      ),
    )
    .with_gap(
      @style.LengthPercentage::px(12.0),
      @style.LengthPercentage::px(16.0),
    )
    .with_order(-2)
    .with_flex_direction(@style.FlexDirection::ColumnReverse)
    .with_flex_wrap(@style.FlexWrap::Wrap)
    .with_justify_content(@style.JustifyContent::SpaceBetween)
    .with_align_items(@style.AlignItems::Center)
    .with_align_self(@style.AlignSelf::FlexEnd)
    .with_align_content(@style.AlignContent::SpaceEvenly)
    .with_flex_grow(2.5)
    .with_flex_shrink(0.0)
    .with_flex_basis(@style.Dimension::px(80.0))
    .with_grid_template_rows(rows_in)
    .with_grid_template_columns(cols_in)
    .with_grid_auto_rows(auto_rows_in)
    .with_grid_auto_columns(auto_cols_in)
    .with_grid_auto_flow(@style.GridAutoFlow::ColumnDense)
    .with_grid_placement(
      @style.GridPlacement::row_col(
        @style.GridLine::index(1),
        @style.GridLine::span(2),
      ),
    )

  // Mutating input arrays, returned outer arrays, and nested Repeat inner arrays
  // must not alter BoxStyle.
  rows_in.push(@style.GridTrackSize::auto())
  cols_in.clear()
  auto_rows_in.clear()
  auto_cols_in.clear()
  let leaked_rows = styled.grid_template_rows()
  match leaked_rows[1] {
    @style.GridTrackSize::Repeat(_, inner) => inner.clear()
    _ => fail("expected Repeat at index 1")
  }
  leaked_rows.clear()
  assert_eq(styled.grid_template_rows().length(), 2)
  assert_eq(
    @style.GridTrackSize::expand_tracks(styled.grid_template_rows()).length(),
    3,
  )
  assert_eq(styled.grid_template_columns().length(), 2)
  assert_eq(styled.grid_auto_rows().length(), 1)
  assert_eq(styled.grid_auto_columns().length(), 1)

  // Base remains untouched.
  assert_eq(base, @style.BoxStyle::default())

  // Verify updated fields.
  assert_eq(styled.display(), @style.Display::Grid)
  assert_eq(styled.position(), @style.Position::Absolute)
  assert_eq(styled.box_sizing(), @style.BoxSizing::ContentBox)
  assert_eq(
    styled.overflow(),
    @style.OverflowAxes::xy(@style.Overflow::Hidden, @style.Overflow::Scroll),
  )
  assert_eq(styled.width(), @style.Dimension::px(320.0))
  assert_eq(styled.height(), @style.Dimension::percent(0.5))
  assert_eq(styled.min_width(), @style.Dimension::px(100.0))
  assert_eq(styled.min_height(), @style.Dimension::px(50.0))
  assert_eq(styled.max_width(), @style.Dimension::px(640.0))
  assert_eq(styled.max_height(), @style.Dimension::px(480.0))
  assert_eq(styled.aspect_ratio(), Some(16.0 / 9.0))
  assert_eq(styled.row_gap(), @style.LengthPercentage::px(12.0))
  assert_eq(styled.column_gap(), @style.LengthPercentage::px(16.0))
  assert_eq(styled.order(), -2)
  assert_eq(styled.flex_direction(), @style.FlexDirection::ColumnReverse)
  assert_eq(styled.flex_wrap(), @style.FlexWrap::Wrap)
  assert_eq(styled.justify_content(), @style.JustifyContent::SpaceBetween)
  assert_eq(styled.align_items(), @style.AlignItems::Center)
  assert_eq(styled.align_self(), @style.AlignSelf::FlexEnd)
  assert_eq(styled.align_content(), @style.AlignContent::SpaceEvenly)
  assert_eq(styled.flex_grow(), 2.5)
  assert_eq(styled.flex_shrink(), 0.0)
  assert_eq(styled.flex_basis(), @style.Dimension::px(80.0))
  assert_eq(styled.grid_auto_flow(), @style.GridAutoFlow::ColumnDense)

  // Re-constructing an identical BoxStyle yields equal Eq and identical Hash (Risk R-03).
  let styled_again = styled
    .with_row_gap(@style.LengthPercentage::px(12.0))
    .with_column_gap(@style.LengthPercentage::px(16.0))
  assert_eq(styled, styled_again)
  assert_eq(hash_of(styled), hash_of(styled_again))
  assert_true(styled != base)
  assert_debug_repr(styled)
}

///|
test "REQ-07: NaN, ±Inf, -0.0, and invalid input sanitization guarantees reflexive Eq and Hash consistency" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  // Invalid aspect_ratio inputs all normalize to None.
  let base = @style.BoxStyle::default().with_aspect_ratio(Some(2.0))
  assert_eq(base.aspect_ratio(), Some(2.0))
  for bad_ratio in [0.0, neg_zero, -1.0, nan, pos_inf, neg_inf] {
    let s = base.with_aspect_ratio(Some(bad_ratio))
    assert_eq(s.aspect_ratio(), None)
    assert_eq(s, s)
  }
  assert_eq(base.with_aspect_ratio(None).aspect_ratio(), None)

  // Inject NaN / ±Inf / negative / -0.0 into every float-bearing field of BoxStyle.
  let poisoned = @style.BoxStyle::default()
    .with_width(@style.Dimension::px(nan))
    .with_height(@style.Dimension::percent(pos_inf))
    .with_min_width(@style.Dimension::px(neg_inf))
    .with_min_height(@style.Dimension::px(neg_zero))
    .with_max_width(@style.Dimension::percent(nan))
    .with_max_height(@style.Dimension::percent(neg_zero))
    .with_aspect_ratio(Some(nan))
    .with_margin(
      @style.DimensionEdges::new(
        @style.Dimension::px(nan),
        @style.Dimension::px(pos_inf),
        @style.Dimension::percent(neg_inf),
        @style.Dimension::px(neg_zero),
      ),
    )
    .with_padding(
      @style.LengthPercentageEdges::new(
        @style.LengthPercentage::px(-10.0),
        @style.LengthPercentage::px(nan),
        @style.LengthPercentage::percent(pos_inf),
        @style.LengthPercentage::px(neg_zero),
      ),
    )
    .with_border(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(nan)),
    )
    .with_inset(
      @style.DimensionEdges::uniform(@style.Dimension::percent(nan)),
    )
    .with_row_gap(@style.LengthPercentage::px(-5.0))
    .with_column_gap(@style.LengthPercentage::percent(nan))
    .with_flex_grow(nan)
    .with_flex_shrink(-3.0)
    .with_flex_basis(@style.Dimension::px(pos_inf))
    .with_grid_template_rows([
      @style.GridTrackSize::px(nan),
      @style.GridTrackSize::percent(-1.0),
      @style.GridTrackSize::fr(pos_inf),
      @style.GridTrackSize::minmax(
        @style.GridMinTrack::px(nan),
        @style.GridMaxTrack::fr(neg_inf),
      ),
      @style.GridTrackSize::repeat(-2, [@style.GridTrackSize::px(neg_zero)]),
    ])
    .with_grid_placement(
      @style.GridPlacement::new(
        row_start=@style.GridLine::index(0),
        row_end=@style.GridLine::span(0),
        column_start=@style.GridLine::index(0),
        column_end=@style.GridLine::span(-4),
      ),
    )

  let clean_expected = @style.BoxStyle::default()
    .with_width(@style.Dimension::px(0.0))
    .with_height(@style.Dimension::percent(0.0))
    .with_min_width(@style.Dimension::px(0.0))
    .with_min_height(@style.Dimension::px(0.0))
    .with_max_width(@style.Dimension::percent(0.0))
    .with_max_height(@style.Dimension::percent(0.0))
    .with_aspect_ratio(None)
    .with_margin(
      @style.DimensionEdges::new(
        @style.Dimension::px(0.0),
        @style.Dimension::px(0.0),
        @style.Dimension::percent(0.0),
        @style.Dimension::px(0.0),
      ),
    )
    .with_padding(
      @style.LengthPercentageEdges::new(
        @style.LengthPercentage::px(0.0),
        @style.LengthPercentage::px(0.0),
        @style.LengthPercentage::percent(0.0),
        @style.LengthPercentage::px(0.0),
      ),
    )
    .with_border(
      @style.LengthPercentageEdges::uniform(@style.LengthPercentage::px(0.0)),
    )
    .with_inset(
      @style.DimensionEdges::uniform(@style.Dimension::percent(0.0)),
    )
    .with_row_gap(@style.LengthPercentage::px(0.0))
    .with_column_gap(@style.LengthPercentage::percent(0.0))
    .with_flex_grow(0.0)
    .with_flex_shrink(0.0)
    .with_flex_basis(@style.Dimension::px(0.0))
    .with_grid_template_rows([
      @style.GridTrackSize::px(0.0),
      @style.GridTrackSize::percent(0.0),
      @style.GridTrackSize::fr(0.0),
      @style.GridTrackSize::minmax(
        @style.GridMinTrack::px(0.0),
        @style.GridMaxTrack::fr(0.0),
      ),
      @style.GridTrackSize::repeat(0, [@style.GridTrackSize::px(0.0)]),
    ])
    .with_grid_placement(
      @style.GridPlacement::new(
        row_start=@style.GridLine::auto(),
        row_end=@style.GridLine::span(1),
        column_start=@style.GridLine::auto(),
        column_end=@style.GridLine::span(1),
      ),
    )

  assert_eq(poisoned, poisoned)
  assert_eq(poisoned, clean_expected)
  assert_eq(hash_of(poisoned), hash_of(clean_expected))
  assert_true(is_positive_zero(poisoned.flex_grow()))
  assert_true(is_positive_zero(poisoned.flex_shrink()))
  assert_debug_repr(poisoned)
}

///|
test "REQ-07: RelayoutBoundary candidate predicates complete truth table" {
  let valid_base = @style.BoxStyle::default()
    .with_width(@style.Dimension::px(200.0))
    .with_height(@style.Dimension::px(100.0))
    .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden))

  // Default style is not a boundary (width/height Auto, overflow Visible).
  assert_false(@style.BoxStyle::default().is_relayout_boundary_candidate())
  assert_true(valid_base.is_relayout_boundary_candidate())

  // Zero definite non-negative Px dimensions qualify.
  assert_true(
    valid_base
      .with_size(@style.Dimension::px(0.0), @style.Dimension::px(0.0))
      .is_relayout_boundary_candidate(),
  )

  // Display modes: Flex, Grid, Block qualify; None disqualifies.
  assert_true(
    valid_base
      .with_display(@style.Display::Flex)
      .is_relayout_boundary_candidate(),
  )
  assert_true(
    valid_base
      .with_display(@style.Display::Grid)
      .is_relayout_boundary_candidate(),
  )
  assert_true(
    valid_base
      .with_display(@style.Display::Block)
      .is_relayout_boundary_candidate(),
  )
  assert_false(
    valid_base
      .with_display(@style.Display::None)
      .is_relayout_boundary_candidate(),
  )

  // Width / height disqualifiers: Auto, Percent, negative Px.
  for bad_dim in [
    @style.Dimension::auto(),
    @style.Dimension::percent(1.0),
    @style.Dimension::percent(0.5),
    @style.Dimension::px(-1.0),
    @style.Dimension::px(-0.01),
  ] {
    assert_false(valid_base.with_width(bad_dim).is_relayout_boundary_candidate())
    assert_false(
      valid_base.with_height(bad_dim).is_relayout_boundary_candidate(),
    )
  }

  // Overflow 4x4 truth table: true iff x != Visible && y != Visible.
  let overflows = [
    @style.Overflow::Visible,
    @style.Overflow::Hidden,
    @style.Overflow::Scroll,
    @style.Overflow::Clip,
  ]
  for ox in overflows {
    for oy in overflows {
      let expected = ox != @style.Overflow::Visible &&
        oy != @style.Overflow::Visible
      assert_eq(
        valid_base
          .with_overflow(@style.OverflowAxes::xy(ox, oy))
          .is_relayout_boundary_candidate(),
        expected,
      )
    }
  }

  // AlignSelf (6) x parent AlignItems (5) full 30-cell truth table.
  let self_aligns = [
    @style.AlignSelf::Auto,
    @style.AlignSelf::Stretch,
    @style.AlignSelf::FlexStart,
    @style.AlignSelf::FlexEnd,
    @style.AlignSelf::Center,
    @style.AlignSelf::Baseline,
  ]
  let parent_aligns = [
    @style.AlignItems::Stretch,
    @style.AlignItems::FlexStart,
    @style.AlignItems::FlexEnd,
    @style.AlignItems::Center,
    @style.AlignItems::Baseline,
  ]
  for sa in self_aligns {
    let s = valid_base.with_align_self(sa)
    let expected_self = sa != @style.AlignSelf::Baseline
    assert_eq(s.is_relayout_boundary_candidate(), expected_self)
    for pa in parent_aligns {
      let expected_in_parent = expected_self &&
        !(sa == @style.AlignSelf::Auto && pa == @style.AlignItems::Baseline)
      assert_eq(
        s.is_relayout_boundary_candidate_in_parent(pa),
        expected_in_parent,
      )
    }
  }

  // Disqualified self never becomes qualified regardless of parent AlignItems.
  let non_candidate = valid_base.with_overflow_x(@style.Overflow::Visible)
  for pa in parent_aligns {
    assert_false(non_candidate.is_relayout_boundary_candidate_in_parent(pa))
  }
}
