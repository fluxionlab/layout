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
fn max3(a : Double, b : Double, c : Double) -> Double {
  let ab = if a >= b { a } else { b }
  if ab >= c {
    ab
  } else {
    c
  }
}

///|
fn snap_ref(v : Double) -> Double {
  let r = v.round()
  if r == 0.0 {
    0.0
  } else {
    r
  }
}

///|
test "REQ-01: LayoutNodeId invalid, 64-bit roundtrip, and bit patterns" {
  let inv = @geom.LayoutNodeId::invalid()
  assert_eq(inv.index(), -1)
  assert_eq(inv.generation(), 0)
  assert_false(inv.is_valid())
  assert_eq(@geom.LayoutNodeId::from_u64(inv.to_u64()), inv)

  // Zero bit pattern is invalid.
  let zero_id = @geom.LayoutNodeId::from_u64(0UL)
  assert_eq(zero_id.index(), 0)
  assert_eq(zero_id.generation(), 0)
  assert_false(zero_id.is_valid())
  assert_eq(zero_id.to_u64(), 0UL)

  // All-ones bit pattern has negative index and negative generation -> invalid.
  let all_ones = @geom.LayoutNodeId::from_u64(0xFFFF_FFFF_FFFF_FFFFUL)
  assert_eq(all_ones.index(), -1)
  assert_eq(all_ones.generation(), -1)
  assert_false(all_ones.is_valid())
  assert_eq(all_ones.to_u64(), 0xFFFF_FFFF_FFFF_FFFFUL)

  // Negative index with positive generation -> invalid.
  let neg_idx_raw = (1UL << 32) | 0xFFFF_FFFFUL
  let neg_idx = @geom.LayoutNodeId::from_u64(neg_idx_raw)
  assert_eq(neg_idx.index(), -1)
  assert_eq(neg_idx.generation(), 1)
  assert_false(neg_idx.is_valid())
  assert_eq(neg_idx.to_u64(), neg_idx_raw)

  // Int32 extreme values: max positive (2147483647) and min negative (-2147483648).
  let max_valid_raw = (0x7FFF_FFFFUL << 32) | 0x7FFF_FFFFUL
  let max_valid = @geom.LayoutNodeId::from_u64(max_valid_raw)
  assert_eq(max_valid.index(), 2147483647)
  assert_eq(max_valid.generation(), 2147483647)
  assert_true(max_valid.is_valid())
  assert_eq(max_valid.to_u64(), max_valid_raw)
  assert_eq(max_valid, max_valid)
  assert_eq(hash_of(max_valid), hash_of(@geom.LayoutNodeId::from_u64(max_valid_raw)))

  let min_neg_raw = (0x8000_0000UL << 32) | 0x8000_0000UL
  let min_neg = @geom.LayoutNodeId::from_u64(min_neg_raw)
  assert_eq(min_neg.index(), -2147483648)
  assert_eq(min_neg.generation(), -2147483648)
  assert_false(min_neg.is_valid())
  assert_eq(min_neg.to_u64(), min_neg_raw)

  // Zero index with generation 1 is valid.
  let valid_zero_slot = @geom.LayoutNodeId::from_u64(1UL << 32)
  assert_eq(valid_zero_slot.index(), 0)
  assert_eq(valid_zero_slot.generation(), 1)
  assert_true(valid_zero_slot.is_valid())
  assert_eq(valid_zero_slot.to_u64(), 1UL << 32)
}

///|
test "REQ-01: NodeIdAllocator slot lifecycle and ABA generation protection" {
  let alloc = @geom.NodeIdAllocator::new()
  assert_eq(alloc.live_count(), 0)
  assert_eq(alloc.slot_count(), 0)
  assert_false(alloc.is_alive(@geom.LayoutNodeId::invalid()))
  assert_false(alloc.free(@geom.LayoutNodeId::invalid()))

  let a = alloc.allocate()
  let b = alloc.allocate()
  let c = alloc.allocate()
  assert_true(a.is_valid())
  assert_true(b.is_valid())
  assert_true(c.is_valid())
  assert_eq(a.index(), 0)
  assert_eq(a.generation(), 1)
  assert_eq(b.index(), 1)
  assert_eq(b.generation(), 1)
  assert_eq(c.index(), 2)
  assert_eq(c.generation(), 1)
  assert_eq(alloc.live_count(), 3)
  assert_eq(alloc.slot_count(), 3)
  assert_true(alloc.is_alive(a))
  assert_true(alloc.is_alive(b))
  assert_true(alloc.is_alive(c))

  // Free b; stale b must immediately become dead, double-free fails.
  assert_true(alloc.free(b))
  assert_false(alloc.is_alive(b))
  assert_false(alloc.free(b))
  assert_eq(alloc.live_count(), 2)
  assert_eq(alloc.slot_count(), 3)

  // Reallocate reuses slot 1 with generation 2 (prevents ABA).
  let b2 = alloc.allocate()
  assert_eq(b2.index(), 1)
  assert_eq(b2.generation(), 2)
  assert_true(b2 != b)
  assert_true(alloc.is_alive(b2))
  assert_false(alloc.is_alive(b))
  assert_eq(alloc.live_count(), 3)
  assert_eq(alloc.slot_count(), 3)

  // Out-of-bounds forged u64 handle must be rejected.
  let forged = @geom.LayoutNodeId::from_u64((1UL << 32) | 99UL)
  assert_false(alloc.is_alive(forged))
  assert_false(alloc.free(forged))

  // Roundtrip live handle through u64 preserves liveness and equality.
  let rt_b2 = @geom.LayoutNodeId::from_u64(b2.to_u64())
  assert_eq(rt_b2, b2)
  assert_true(alloc.is_alive(rt_b2))
  assert_true(alloc.free(rt_b2))
  assert_false(alloc.is_alive(b2))
  assert_eq(alloc.live_count(), 2)
}

///|
test "REQ-01: ShapedTextId none sentinel and full 64-bit roundtrip" {
  let none = @geom.ShapedTextId::none()
  assert_true(none.is_none())
  assert_eq(none.to_u64(), 0UL)
  assert_eq(@geom.ShapedTextId::from_u64(0UL), none)

  let samples : Array[UInt64] = [
    1UL,
    42UL,
    0x0000_0001_0000_0000UL,
    0x1234_5678_9ABC_DEF0UL,
    0xDEAD_BEEF_CAFE_BABEUL,
    0xFFFF_FFFF_FFFF_FFFFUL,
  ]
  for raw in samples {
    let id = @geom.ShapedTextId::from_u64(raw)
    assert_false(id.is_none())
    assert_eq(id.to_u64(), raw)
    assert_eq(id, @geom.ShapedTextId::from_u64(raw))
    assert_eq(hash_of(id), hash_of(@geom.ShapedTextId::from_u64(raw)))
  }
}

///|
test "REQ-02/REQ-03: ShapedTextId 31-bit pool index contract boundaries" {
  // Sentinel none (0UL) is locus-compatible but has no pool index.
  let none = @geom.ShapedTextId::none()
  assert_eq(@geom.ShapedTextId::from_pool_index(0), none)
  assert_eq(none.to_pool_index(), None)
  assert_true(none.is_locus_compatible())

  // Negative pool indices collapse to none().
  let neg_cases : Array[Int] = [-1, -42, -2147483648]
  for idx in neg_cases {
    let id = @geom.ShapedTextId::from_pool_index(idx)
    assert_eq(id, none)
    assert_true(id.is_none())
    assert_eq(id.to_u64(), 0UL)
    assert_eq(id.to_pool_index(), None)
    assert_true(id.is_locus_compatible())
  }

  // Positive 31-bit range 1..=2147483647 round-trips losslessly.
  let valid_cases : Array[Int] = [1, 42, 65535, 1000000, 2147483647]
  for idx in valid_cases {
    let id = @geom.ShapedTextId::from_pool_index(idx)
    assert_false(id.is_none())
    assert_eq(id.to_u64(), idx.to_uint64())
    assert_eq(id, @geom.ShapedTextId::from_u64(idx.to_uint64()))
    assert_eq(id.to_pool_index(), Some(idx))
    assert_true(id.is_locus_compatible())
  }

  // Raw 64-bit handles exceeding 2147483647UL remain lossless in u64,
  // but return None from to_pool_index() and false from is_locus_compatible().
  let non_locus_cases : Array[UInt64] = [
    2147483648UL,
    0x0000_0000_FFFF_FFFFUL,
    0x0000_0001_0000_0000UL,
    0xDEAD_BEEF_CAFE_BABEUL,
    0xFFFF_FFFF_FFFF_FFFFUL,
  ]
  for raw in non_locus_cases {
    let id = @geom.ShapedTextId::from_u64(raw)
    assert_false(id.is_none())
    assert_eq(id.to_u64(), raw)
    assert_eq(id.to_pool_index(), None)
    assert_false(id.is_locus_compatible())
  }
}

///|
test "REQ-02: sanitization functions and -0.0 / NaN / Inf elimination" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  assert_true(is_positive_zero(@geom.sanitize_finite(nan)))
  assert_true(is_positive_zero(@geom.sanitize_finite(pos_inf)))
  assert_true(is_positive_zero(@geom.sanitize_finite(neg_inf)))
  assert_true(is_positive_zero(@geom.sanitize_finite(neg_zero)))
  assert_eq(@geom.sanitize_finite(-12.5), -12.5)
  assert_eq(@geom.sanitize_finite(1.0e7 + 0.125), 1.0e7 + 0.125)

  assert_true(is_positive_zero(@geom.sanitize_non_negative(nan)))
  assert_true(is_positive_zero(@geom.sanitize_non_negative(pos_inf)))
  assert_true(is_positive_zero(@geom.sanitize_non_negative(neg_inf)))
  assert_true(is_positive_zero(@geom.sanitize_non_negative(neg_zero)))
  assert_true(is_positive_zero(@geom.sanitize_non_negative(-0.001)))
  assert_eq(@geom.sanitize_non_negative(42.25), 42.25)

  assert_eq(@geom.try_finite(nan), None)
  assert_eq(@geom.try_finite(pos_inf), None)
  assert_eq(@geom.try_finite(neg_inf), None)
  match @geom.try_finite(neg_zero) {
    Some(v) => assert_true(is_positive_zero(v))
    None => fail("expected Some(0.0) for -0.0")
  }
  assert_eq(@geom.try_finite(-7.5), Some(-7.5))

  assert_eq(@geom.try_positive_finite(nan), None)
  assert_eq(@geom.try_positive_finite(pos_inf), None)
  assert_eq(@geom.try_positive_finite(neg_inf), None)
  assert_eq(@geom.try_positive_finite(0.0), None)
  assert_eq(@geom.try_positive_finite(neg_zero), None)
  assert_eq(@geom.try_positive_finite(-1.0), None)
  assert_eq(@geom.try_positive_finite(0.0001), Some(0.0001))
}

///|
test "REQ-02: Point, Size, Edges sanitization and Eq/Hash reflexivity" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0

  // Point
  let p_bad = @geom.Point::new(nan, pos_inf)
  assert_eq(p_bad, @geom.Point::zero())
  assert_eq(p_bad, p_bad)
  let p_neg_zero = @geom.Point::new(-0.0, -0.0)
  assert_true(is_positive_zero(p_neg_zero.x()))
  assert_true(is_positive_zero(p_neg_zero.y()))
  assert_eq(p_neg_zero, @geom.Point::zero())
  assert_eq(hash_of(p_neg_zero), hash_of(@geom.Point::zero()))
  assert_eq(@geom.Point::try_new(nan, 1.0), None)
  assert_eq(@geom.Point::try_new(1.0, neg_inf), None)
  assert_eq(@geom.Point::try_new(3.0, -4.0), Some(@geom.Point::new(3.0, -4.0)))
  let p_tr = @geom.Point::new(10.0, 20.0).translate(nan, -5.0)
  assert_eq(p_tr, @geom.Point::new(10.0, 15.0))

  // Size
  let s_bad = @geom.Size::new(nan, -10.0)
  assert_eq(s_bad, @geom.Size::zero())
  assert_eq(s_bad, s_bad)
  assert_true(s_bad.is_empty())
  assert_true(@geom.Size::new(10.0, 0.0).is_empty())
  assert_true(@geom.Size::new(0.0, 10.0).is_empty())
  assert_false(@geom.Size::new(10.0, 20.0).is_empty())
  assert_eq(@geom.Size::try_new(-1.0, 5.0), None)
  assert_eq(@geom.Size::try_new(5.0, pos_inf), None)
  assert_eq(@geom.Size::try_new(5.0, 6.0), Some(@geom.Size::new(5.0, 6.0)))

  // Edges
  let e_bad = @geom.Edges::new(nan, pos_inf, neg_inf, -0.0)
  assert_eq(e_bad, @geom.Edges::zero())
  assert_eq(e_bad, e_bad)
  assert_eq(@geom.Edges::try_new(1.0, nan, 3.0, 4.0), None)
  let e_neg = @geom.Edges::new(-2.0, 4.0, -6.0, 8.0)
  assert_eq(e_neg.horizontal_sum(), 12.0)
  assert_eq(e_neg.vertical_sum(), -8.0)
  assert_eq(e_neg.sum_size(), @geom.Size::new(12.0, 0.0))
  let e_nn = @geom.Edges::non_negative(-2.0, 4.0, nan, 8.0)
  assert_eq(e_nn, @geom.Edges::new(0.0, 4.0, 0.0, 8.0))
  assert_eq(@geom.Edges::uniform(5.0), @geom.Edges::new(5.0, 5.0, 5.0, 5.0))
  assert_eq(@geom.Edges::xy(10.0, 4.0), @geom.Edges::new(4.0, 10.0, 4.0, 10.0))

  // Overflow protection in Edges sums.
  let e_huge = @geom.Edges::new(1.0e308, 1.0e308, 1.0e308, 1.0e308)
  assert_eq(e_huge.horizontal_sum(), 0.0)
  assert_eq(e_huge.vertical_sum(), 0.0)
}

///|
test "REQ-02: Rect empty union identity, contains, inset, and NaN reflexivity" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0

  // Sanitization & reflexivity
  let r_bad = @geom.Rect::new(nan, pos_inf, -5.0, neg_inf)
  assert_eq(r_bad, @geom.Rect::empty())
  assert_eq(r_bad, r_bad)
  assert_true(r_bad.is_empty())
  assert_eq(@geom.Rect::try_new(0.0, 0.0, -1.0, 5.0), None)
  assert_eq(@geom.Rect::try_new(nan, 0.0, 1.0, 5.0), None)
  assert_eq(
    @geom.Rect::try_new(-10.0, -20.0, 30.0, 40.0),
    Some(@geom.Rect::new(-10.0, -20.0, 30.0, 40.0)),
  )

  // Empty rectangles at arbitrary coordinates act as strict left & right union identities.
  let empties : Array[@geom.Rect] = [
    @geom.Rect::empty(),
    @geom.Rect::new(500.0, 500.0, 0.0, 0.0),
    @geom.Rect::new(-500.0, -500.0, 0.0, 100.0),
    @geom.Rect::new(100.0, -200.0, 80.0, 0.0),
    @geom.Rect::new(10.0, 20.0, -30.0, 40.0),
  ]
  let targets : Array[@geom.Rect] = [
    @geom.Rect::new(100.0, 200.0, 50.0, 60.0),
    @geom.Rect::new(-300.0, -400.0, 40.0, 20.0),
    @geom.Rect::new(1.0e7, -1.0e7, 12.5, 34.25),
  ]
  for e in empties {
    assert_true(e.is_empty())
    assert_false(e.contains(e.origin()))
    assert_false(e.contains(@geom.Point::zero()))
    assert_eq(e.union(@geom.Rect::empty()), @geom.Rect::empty())
    for t in targets {
      assert_eq(e.union(t), t)
      assert_eq(t.union(e), t)
    }
  }

  // Non-empty union
  let r1 = @geom.Rect::new(-50.0, -40.0, 20.0, 10.0)
  let r2 = @geom.Rect::new(-20.0, -60.0, 15.0, 50.0)
  let u = r1.union(r2)
  assert_eq(u, @geom.Rect::new(-50.0, -60.0, 45.0, 50.0))
  assert_eq(r2.union(r1), u)

  // Half-open contains
  let r = @geom.Rect::new(10.0, 20.0, 30.0, 40.0)
  assert_true(r.contains(@geom.Point::new(10.0, 20.0)))
  assert_true(r.contains(@geom.Point::new(25.0, 35.0)))
  assert_true(r.contains(@geom.Point::new(39.9999, 59.9999)))
  assert_false(r.contains(@geom.Point::new(40.0, 20.0)))
  assert_false(r.contains(@geom.Point::new(10.0, 60.0)))
  assert_false(r.contains(@geom.Point::new(40.0, 60.0)))
  assert_false(r.contains(@geom.Point::new(9.9999, 20.0)))
  assert_false(r.contains(@geom.Point::new(10.0, 19.9999)))

  // Inset clamping
  let inset_ok = r.inset(@geom.Edges::new(5.0, 4.0, 6.0, 3.0))
  assert_eq(inset_ok, @geom.Rect::new(13.0, 25.0, 23.0, 29.0))
  let inset_clamped = r.inset(@geom.Edges::new(25.0, 20.0, 25.0, 20.0))
  assert_eq(inset_clamped, @geom.Rect::new(30.0, 45.0, 0.0, 0.0))
  assert_true(inset_clamped.is_empty())
  let inset_huge = r.inset(@geom.Edges::new(1.0e308, 1.0e308, 1.0e308, 1.0e308))
  assert_eq(inset_huge.width(), 0.0)
  assert_eq(inset_huge.height(), 0.0)
  assert_eq(inset_huge, inset_huge)
}

///|
test "REQ-03: LayoutFrame and LayoutPatch contract, sanitization, and boxes" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let alloc = @geom.NodeIdAllocator::new()
  let nid = alloc.allocate()
  let sid = @geom.ShapedTextId::from_u64(0xCAFE_BABE_1234_5678UL)

  let empty = @geom.LayoutFrame::empty()
  assert_eq(empty.rect(), @geom.Rect::empty())
  assert_eq(empty.content_size(), @geom.Size::zero())
  assert_eq(empty.padding(), @geom.Edges::zero())
  assert_eq(empty.border(), @geom.Edges::zero())
  assert_eq(empty.first_baseline(), None)
  assert_true(empty.shaped_text_id().is_none())

  let rect = @geom.Rect::new(10.0, 20.0, 200.0, 100.0)
  let padding = @geom.Edges::non_negative(4.0, 6.0, 8.0, 10.0)
  let border = @geom.Edges::non_negative(1.0, 2.0, 3.0, 4.0)
  let frame = @geom.LayoutFrame::new(
    rect~,
    content_size=@geom.Size::new(320.0, 480.0),
    padding~,
    border~,
    first_baseline=Some(18.5),
    shaped_text_id=sid,
  )
  assert_eq(frame.rect(), rect)
  assert_eq(frame.content_size(), @geom.Size::new(320.0, 480.0))
  assert_eq(frame.padding(), padding)
  assert_eq(frame.border(), border)
  assert_eq(frame.first_baseline(), Some(18.5))
  assert_eq(frame.shaped_text_id(), sid)
  assert_eq(frame.padding_box(), @geom.Rect::new(14.0, 21.0, 194.0, 96.0))
  assert_eq(frame.content_box(), @geom.Rect::new(24.0, 25.0, 178.0, 84.0))

  // Non-finite baseline sanitized to None; -0.0 normalized to +0.0.
  let f_nan = frame.with_first_baseline(Some(nan))
  assert_eq(f_nan.first_baseline(), None)
  assert_eq(f_nan, f_nan)
  let f_inf = @geom.LayoutFrame::new(rect~, first_baseline=Some(pos_inf))
  assert_eq(f_inf.first_baseline(), None)
  let f_nz = frame.with_first_baseline(Some(-0.0))
  match f_nz.first_baseline() {
    Some(b) => assert_true(is_positive_zero(b))
    None => fail("expected Some(0.0) for -0.0 baseline")
  }
  assert_eq(f_nz, frame.with_first_baseline(Some(0.0)))
  assert_eq(hash_of(f_nz), hash_of(frame.with_first_baseline(Some(0.0))))

  // LayoutPatch Remove & Upsert with user_tag ABA separation.
  let p_rem1 = @geom.LayoutPatch::Remove(
    node_id=nid,
    user_tag=0x0000_0000_0000_0001UL,
  )
  let p_rem2 = @geom.LayoutPatch::Remove(
    node_id=nid,
    user_tag=0xDEAD_BEEF_CAFE_BABEUL,
  )
  let p_ups = @geom.LayoutPatch::Upsert(
    node_id=nid,
    user_tag=0xDEAD_BEEF_CAFE_BABEUL,
    frame~,
  )
  assert_true(p_rem1.is_remove())
  assert_false(p_rem1.is_upsert())
  assert_eq(p_rem1.node_id(), nid)
  assert_eq(p_rem1.user_tag(), 1UL)
  assert_true(p_rem1 != p_rem2)
  assert_true(p_ups.is_upsert())
  assert_false(p_ups.is_remove())
  assert_eq(p_ups.node_id(), nid)
  assert_eq(p_ups.user_tag(), 0xDEAD_BEEF_CAFE_BABEUL)
  assert_eq(p_ups, p_ups)
  assert_eq(hash_of(p_ups), hash_of(@geom.LayoutPatch::Upsert(node_id=nid, user_tag=0xDEAD_BEEF_CAFE_BABEUL, frame~)))
}

///|
test "R-02: cross-backend Double::round consistency on negative half-values and extremes" {
  // MoonBit core Double::round uses round-half-up (towards +Infinity) across
  // native, js, and wasm-gc; verify exact deterministic values on all targets.
  assert_eq((0.5 : Double).round(), 1.0)
  assert_eq((1.5 : Double).round(), 2.0)
  assert_eq((2.5 : Double).round(), 3.0)
  assert_eq((-0.5 : Double).round(), 0.0)
  assert_eq((-1.5 : Double).round(), -1.0)
  assert_eq((-2.5 : Double).round(), -2.0)
  assert_eq((1.0e7 + 0.125).round(), 1.0e7)
  assert_eq((1.0e7 + 0.5).round(), 1.0e7 + 1.0)
  assert_eq((-1.0e7 - 0.5).round(), -1.0e7)

  // Verify round_rect_to_pixel_grid normalizes -0.0 from (-0.5).round() to +0.0.
  let snapped_neg_half = @geom.round_rect_to_pixel_grid(
    @geom.Point::zero(),
    @geom.Rect::new(-0.5, -0.5, 1.0, 1.0),
    1.0,
  )
  assert_true(is_positive_zero(snapped_neg_half.x()))
  assert_true(is_positive_zero(snapped_neg_half.y()))
  assert_eq(snapped_neg_half, @geom.Rect::new(0.0, 0.0, 1.0, 1.0))
}

///|
test "REQ-04: pixel grid edge cases, non-positive scale, multi-level nesting, and D-10 frame alignment" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let origin = @geom.Point::new(10.3, 20.7)
  let r = @geom.Rect::new(1.25, 2.75, 33.333333333333336, 17.666666666666668)

  // Non-positive / non-finite scale factors return rect/frame unchanged.
  let bad_scales : Array[Double] = [0.0, -0.0, -1.5, nan, pos_inf, -pos_inf]
  let frame = @geom.LayoutFrame::new(
    rect=r,
    content_size=@geom.Size::new(123.45, 67.89),
    padding=@geom.Edges::non_negative(1.3, 2.7, 3.1, 4.9),
    border=@geom.Edges::non_negative(0.5, 0.5, 0.5, 0.5),
    first_baseline=Some(14.37),
    shaped_text_id=@geom.ShapedTextId::from_u64(77UL),
  )
  for s in bad_scales {
    assert_eq(@geom.round_rect_to_pixel_grid(origin, r, s), r)
    assert_eq(@geom.round_layout_frame_to_pixel_grid(origin, frame, s), frame)
  }

  // Overflow protection on huge finite coords.
  let huge_rect = @geom.Rect::new(1.0e308, 1.0e308, 10.0, 10.0)
  let huge_snapped = @geom.round_rect_to_pixel_grid(@geom.Point::zero(), huge_rect, 2.0)
  assert_eq(huge_snapped, huge_rect)
  assert_eq(huge_snapped, huge_snapped)

  // D-10: round_layout_frame_to_pixel_grid aligns ONLY rect and preserves all other fields verbatim.
  let aligned_frame = @geom.round_layout_frame_to_pixel_grid(origin, frame, 1.5)
  assert_eq(
    aligned_frame.rect(),
    @geom.round_rect_to_pixel_grid(origin, frame.rect(), 1.5),
  )
  assert_eq(aligned_frame.content_size(), frame.content_size())
  assert_eq(aligned_frame.padding(), frame.padding())
  assert_eq(aligned_frame.border(), frame.border())
  assert_eq(aligned_frame.first_baseline(), frame.first_baseline())
  assert_eq(aligned_frame.shaped_text_id(), frame.shaped_text_id())

  // Multi-level nesting via round_rect_with_origin passes unrounded cumulative origin.
  let scale = 1.5
  let lvl1_in = @geom.Rect::new(10.333333333333334, 5.333333333333333, 100.0, 80.0)
  let (lvl1_out, o1) = @geom.round_rect_with_origin(@geom.Point::zero(), lvl1_in, scale)
  assert_eq(o1, @geom.Point::new(10.333333333333334, 5.333333333333333))
  let lvl2_in = @geom.Rect::new(0.3333333333333333, 0.3333333333333333, 50.0, 40.0)
  let (lvl2_out, o2) = @geom.round_rect_with_origin(o1, lvl2_in, scale)
  let lvl3_in = @geom.Rect::new(0.3333333333333333, 0.3333333333333333, 20.0, 10.0)
  let (lvl3_out, _) = @geom.round_rect_with_origin(o2, lvl3_in, scale)
  // Cumulative unrounded x = 10.333... + 0.333... + 0.333... = 11.0 -> 16.5px -> 17px
  let total_abs_x_px = snap_ref(
    (lvl1_out.x() + lvl2_out.x() + lvl3_out.x()) * scale,
  )
  let expected_abs_x_px = snap_ref((o2.x() + lvl3_in.x()) * scale)
  assert_eq(total_abs_x_px, expected_abs_x_px)

  // Explicit B-01 regression case: ox=0.1, x_i=3.7199999999999998, w_i=8.68, x_{i+1}=x_i+w_i.
  let b01_origin = @geom.Point::new(0.1, 0.1)
  let x0 = 3.7199999999999998
  let w0 = 8.68
  let x1 = x0 + w0
  let s0 = @geom.round_rect_to_pixel_grid(
    b01_origin,
    @geom.Rect::new(x0, x0, w0, w0),
    1.0,
  )
  let s1 = @geom.round_rect_to_pixel_grid(
    b01_origin,
    @geom.Rect::new(x1, x1, 5.0, 5.0),
    1.0,
  )
  assert_eq(s0.x() + s0.width(), s1.x())
  assert_eq(s0.y() + s0.height(), s1.y())
}

///|
test "REQ-04: >= 200 fractional-split sibling groups per scale factor have zero gaps on both axes" {
  let dbl_eps = 2.220446049250313e-16
  let scales : Array[Double] = [1.0, 1.25, 1.5, 2.0, 3.0]
  let origins : Array[@geom.Point] = [
    @geom.Point::zero(),
    @geom.Point::new(0.1, 0.2),
    @geom.Point::new(13.37, 27.63),
    @geom.Point::new(-100.3, -45.75),
    @geom.Point::new(1.0e7 + 0.125, -1.0e7 - 0.375),
  ]

  let mut total_pairs_checked = 0
  for scale in scales {
    let mut pairs_for_scale = 0
    // 5 origins * 50 groups = 250 groups per scale (>= 200), each group split into 3..7 siblings.
    for oi = 0; oi < origins.length(); oi = oi + 1 {
      let origin = origins[oi]
      let snapped_ox = snap_ref(origin.x() * scale) / scale
      let snapped_oy = snap_ref(origin.y() * scale) / scale
      for g = 0; g < 50; g = g + 1 {
        let count = 3 + g % 5
        let total_span = 17.0 + (g * 13 + oi * 7).to_double() * 0.37123
        let start_x = ((g % 11) - 5).to_double() * 1.13
        let start_y = ((g % 9) - 4).to_double() * 0.87

        // Build exact contiguous sibling rects along both X and Y.
        let h_snapped : Array[@geom.Rect] = []
        let v_snapped : Array[@geom.Rect] = []
        let mut cur_x = start_x
        let mut cur_y = start_y
        for i = 0; i < count; i = i + 1 {
          // Non-uniform fractional split widths/heights (including thirds/sevenths).
          let weight = (i + 1).to_double() / (count * (count + 1) / 2).to_double()
          let w = total_span * weight + (if i % 2 == 0 { 1.0 / 3.0 } else { 1.0 / 7.0 })
          let h = total_span * weight + (if i % 2 == 0 { 1.0 / 6.0 } else { 1.0 / 9.0 })
          h_snapped.push(
            @geom.round_rect_to_pixel_grid(
              origin,
              @geom.Rect::new(cur_x, start_y, w, 12.345),
              scale,
            ),
          )
          v_snapped.push(
            @geom.round_rect_to_pixel_grid(
              origin,
              @geom.Rect::new(start_x, cur_y, 12.345, h),
              scale,
            ),
          )
          cur_x = cur_x + w
          cur_y = cur_y + h
        }

        // Verify adjacent horizontal & vertical sibling closure.
        for i = 0; i < count - 1; i = i + 1 {
          let a = h_snapped[i]
          let b = h_snapped[i + 1]
          let right_a = a.x() + a.width()
          let left_b = b.x()
          // 1. Relative physical pixel zero gap
          assert_eq(snap_ref(right_a * scale), snap_ref(left_b * scale))
          // 2. Absolute physical pixel zero gap
          assert_eq(
            snap_ref((snapped_ox + right_a) * scale),
            snap_ref((snapped_ox + left_b) * scale),
          )
          // 3. Relative ULP logical closure (exact 0.0 for power-of-2 scales 1.0 and 2.0)
          let diff_x = (right_a - left_b).abs()
          let tol_x = 4.0 * dbl_eps * max3(a.x().abs(), left_b.abs(), 1.0)
          assert_true(diff_x <= tol_x)
          if scale == 1.0 || scale == 2.0 {
            assert_eq(right_a, left_b)
          }

          let va = v_snapped[i]
          let vb = v_snapped[i + 1]
          let bottom_a = va.y() + va.height()
          let top_b = vb.y()
          assert_eq(snap_ref(bottom_a * scale), snap_ref(top_b * scale))
          assert_eq(
            snap_ref((snapped_oy + bottom_a) * scale),
            snap_ref((snapped_oy + top_b) * scale),
          )
          let diff_y = (bottom_a - top_b).abs()
          let tol_y = 4.0 * dbl_eps * max3(va.y().abs(), top_b.abs(), 1.0)
          assert_true(diff_y <= tol_y)
          if scale == 1.0 || scale == 2.0 {
            assert_eq(bottom_a, top_b)
          }

          pairs_for_scale = pairs_for_scale + 1
          total_pairs_checked = total_pairs_checked + 1
        }
      }
    }
    assert_true(pairs_for_scale >= 200)
  }
  assert_true(total_pairs_checked >= 1000)
}

///|
test "REQ-04 negative control: naive independent round(width) produces physical pixel gaps" {
  let scales : Array[Double] = [1.25, 1.5, 2.0, 3.0]
  for scale in scales {
    let mut naive_gaps = 0
    for g = 0; g < 50; g = g + 1 {
      let mut cur_x = 0.0
      let w = (10.0 + g.to_double() * 0.37) / 3.0
      for i = 0; i < 4; i = i + 1 {
        let next_x = cur_x + w
        let naive_left_a = snap_ref(cur_x * scale) / scale
        let naive_w_a = snap_ref(w * scale) / scale
        let naive_left_b = snap_ref(next_x * scale) / scale
        if snap_ref((naive_left_a + naive_w_a) * scale) !=
          snap_ref(naive_left_b * scale) {
          naive_gaps = naive_gaps + 1
        }
        cur_x = next_x
      }
    }
    // Confirm naive independent width rounding genuinely fails our physical gap invariant.
    assert_true(naive_gaps > 0)
  }
}

///|
test "adversarial: sub-pixel siblings, subnormal scale, allocator bulk reuse, and Debug derive" {
  // Sub-pixel siblings (widths smaller than 1 physical pixel) remain gap-free.
  let origin = @geom.Point::new(5.13, -7.89)
  let scale = 1.5
  let mut cur = 0.0
  let snapped : Array[@geom.Rect] = []
  for i = 0; i < 30; i = i + 1 {
    let w = 0.07 + (i % 3).to_double() * 0.03
    snapped.push(
      @geom.round_rect_to_pixel_grid(
        origin,
        @geom.Rect::new(cur, 0.0, w, 10.0),
        scale,
      ),
    )
    cur = cur + w
  }
  for i = 0; i < snapped.length() - 1; i = i + 1 {
    let a = snapped[i]
    let b = snapped[i + 1]
    assert_eq(snap_ref((a.x() + a.width()) * scale), snap_ref(b.x() * scale))
  }

  // Subnormal positive scale_factor must not produce NaN or Inf.
  let subnormal_rect = @geom.round_rect_to_pixel_grid(
    @geom.Point::new(1.0e308, 0.0),
    @geom.Rect::new(1.0, 2.0, 3.0, 4.0),
    1.0e-320,
  )
  assert_eq(subnormal_rect, subnormal_rect)

  // Bulk 500-slot allocate/free/reallocate verifying O(1) liveness and generation bump.
  let alloc = @geom.NodeIdAllocator::new()
  let first_wave : Array[@geom.LayoutNodeId] = []
  for _i = 0; _i < 500; _i = _i + 1 {
    first_wave.push(alloc.allocate())
  }
  assert_eq(alloc.live_count(), 500)
  assert_eq(alloc.slot_count(), 500)
  for id in first_wave {
    assert_true(alloc.free(id))
  }
  assert_eq(alloc.live_count(), 0)
  for id in first_wave {
    assert_false(alloc.is_alive(id))
  }
  for _i = 0; _i < 500; _i = _i + 1 {
    let reused = alloc.allocate()
    assert_eq(reused.generation(), 2)
    assert_true(alloc.is_alive(reused))
  }
  assert_eq(alloc.live_count(), 500)
  assert_eq(alloc.slot_count(), 500)

  // Exercise Debug representation on every public type without extra imports.
  let sample_id = alloc.allocate()
  let sample_patch = @geom.LayoutPatch::Upsert(
    node_id=sample_id,
    user_tag=99UL,
    frame=@geom.LayoutFrame::empty(),
  )
  assert_debug_repr(sample_id)
  assert_debug_repr(@geom.ShapedTextId::none())
  assert_debug_repr(@geom.Point::zero())
  assert_debug_repr(@geom.Size::zero())
  assert_debug_repr(@geom.Edges::zero())
  assert_debug_repr(@geom.Rect::empty())
  assert_debug_repr(@geom.LayoutFrame::empty())
  assert_debug_repr(sample_patch)
}

///|
test "REQ-06 regression: nested parent-child right/bottom closure across half-pixel ULP cliff at 1.5x and 3.0x" {
  // When a parent rect `(rx, rw)` is evaluated via right-associated `ox + (rx + rw)`
  // while its child's origin is `(ox + rx)` so the last child's right edge evaluates
  // `((ox + rx) + rw)`, 1-ULP IEEE-754 non-associativity around an exact `.5`
  // half-pixel boundary (common whenever 1/3 fractions are scaled by 1.5x or 3.0x)
  // must NOT create a 1px gap between the parent's right/bottom edge and its last child.
  let cases : Array[(Double, Int32)] = [
    (1.5, 117),
    (1.5, 333),
    (1.5, 821),
    (1.5, 845),
    (3.0, 111),
    (3.0, 815),
    (3.0, 851),
  ]
  for c in cases {
    let (sf, vw_i) = c
    let g_w = (vw_i - 37).to_double()
    let g11_w = g_w * 0.5
    let ox = 37.0 + g_w * 0.25
    let w = g11_w / 3.0
    let (parent_snapped, child_origin) = @geom.round_rect_with_origin(
      @geom.Point::new(ox, ox),
      @geom.Rect::new(w, w, w, w),
      sf,
    )
    let t0 = w * 0.25
    let t1 = w * 0.5
    let t2 = w * 0.25
    let last_child = @geom.round_rect_to_pixel_grid(
      child_origin,
      @geom.Rect::new(t0 + t1, t0 + t1, t2, t2),
      sf,
    )
    assert_eq(
      ((last_child.x() + last_child.width()) * sf).round(),
      (parent_snapped.width() * sf).round(),
    )
    assert_eq(
      ((last_child.y() + last_child.height()) * sf).round(),
      (parent_snapped.height() * sf).round(),
    )
  }
}
