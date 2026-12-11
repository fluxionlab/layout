///|
test "wb: wrap_tol scales cleanly and remains >= 1e-6 across 0..1e8" {
  assert_eq(wrap_tol(0.0), 1.0e-6)
  assert_eq(wrap_tol(100.0), 1.0e-6)
  assert_eq(wrap_tol(1.0e7), 1.0e-6)
  let t_huge = wrap_tol(1.0e8)
  assert_true(t_huge > 1.0e-6 && t_huge < 1.0e-5)
}

///|
test "wb: lone UTF-16 surrogates are scanned safely as single units without panic" {
  // Construct UTF-16LE bytes for: 'A' (0x0041), lone high surrogate (0xD83D),
  // 'B' (0x0042), lone low surrogate (0xDE00), valid pair 😀 (0xD83D, 0xDE00)
  let raw_bytes = Bytes::from_array([
    b'\x41', b'\x00', // 'A'
     b'\x3D', b'\xD8', // lone high surrogate
     b'\x42', b'\x00', // 'B'
     b'\x00', b'\xDE', // lone low surrogate
     b'\x3D', b'\xD8', // 😀 high
     b'\x00', b'\xDE', // 😀 low
  ])
  let s = raw_bytes.to_unchecked_string()
  assert_eq(s.length(), 6)
  let clusters = scan_utf16_clusters(s, 16.0)
  // Expect 5 clusters: [0..1], [1..2], [2..3], [3..4], [4..6]
  assert_eq(clusters.length(), 5)
  assert_eq(clusters[0].utf16_start, 0)
  assert_eq(clusters[0].utf16_end, 1)
  assert_eq(clusters[1].utf16_start, 1)
  assert_eq(clusters[1].utf16_end, 2)
  assert_eq(clusters[2].utf16_start, 2)
  assert_eq(clusters[2].utf16_end, 3)
  assert_eq(clusters[3].utf16_start, 3)
  assert_eq(clusters[3].utf16_end, 4)
  assert_eq(clusters[4].utf16_start, 4)
  assert_eq(clusters[4].utf16_end, 6)
  assert_eq(clusters[4].width, 16.0)

  // Measure and query the lone-surrogate string end-to-end via VirtualTextMeasurer
  let vm = VirtualTextMeasurer::new()
  let max_c = @style.AvailableSpace::max_content()
  let res = vm.measure(s, TextStyle::default(), max_c, max_c)
  // 4 narrow (32) + 1 Emoji (16) = 48
  assert_eq(res.size(), @geom.Size::new(48.0, 20.0))
  // Offset 5 is inside the valid trailing Emoji [4..6] -> snaps to 4 (x=32.0)
  assert_eq(
    vm.caret_rect(res.shaped_text_id(), 5),
    Some(@geom.Rect::new(32.0, 0.0, 1.0, 20.0)),
  )
  // Selection [4, 5) expands to full Emoji [4, 6) (x=32, w=16)
  assert_eq(vm.selection_rects(res.shaped_text_id(), 4, 5), [
    @geom.Rect::new(32.0, 0.0, 16.0, 20.0),
  ])
  vm.release(res.shaped_text_id())
  vm.assert_clean()
}

///|
fn assert_measure_cache_invariants(cache : MeasureCache) -> Unit raise {
  // 1. ShapedTextId::none() must never enter ref_counts or pending_set.
  let none_id = @geom.ShapedTextId::none()
  assert_false(cache.ref_counts.contains(none_id))
  assert_false(cache.pending_set.contains(none_id))

  // 2. Definite slots and pending_order memory bounds.
  assert_true(cache.definite_slots.length() <= cache.max_definite_slots)
  assert_true(
    cache.pending_order.length() <= cache.pending_set.length() * 2 + 16,
  )

  // 3. Recompute exact reference counts from all slots + adopted.
  let expected : Map[@geom.ShapedTextId, Int32] = Map([])
  let bump = fn(id : @geom.ShapedTextId) {
    if !id.is_none() {
      match expected.get(id) {
        Some(c) => expected.set(id, c + 1)
        None => expected.set(id, 1)
      }
    }
  }
  match cache.min_content {
    Some(e) => bump(e.result.shaped_text_id())
    None => ()
  }
  match cache.max_content {
    Some(e) => bump(e.result.shaped_text_id())
    None => ()
  }
  for e in cache.definite_slots {
    bump(e.result.shaped_text_id())
  }
  bump(cache.adopted)

  // Exact match between expected and cache.ref_counts.
  assert_eq(cache.ref_counts.length(), expected.length())
  for id, count in expected {
    assert_eq(cache.ref_counts.get(id), Some(count))
    // 4. Strict disjointness: keys(ref_counts) ∩ keys(pending_set) == ∅.
    assert_false(cache.pending_set.contains(id))
  }
  for id, _ in cache.pending_set {
    assert_false(cache.ref_counts.contains(id))
  }

  // 5. Diagnostic views match underlying structures.
  let slot_count : Int32 = (if cache.min_content is Some(_) { 1 } else { 0 }) +
    (if cache.max_content is Some(_) { 1 } else { 0 }) +
    cache.definite_slots.length()
  assert_eq(cache.cached_entry_count(), slot_count)
  assert_eq(cache.live_shaped_count(), cache.ref_counts.length())
  assert_eq(cache.pending_retirement_count(), cache.pending_set.length())
}

///|
test "wb: cache_tol <= wrap_tol and rejects >= 0.001px across 0..1e8" {
  let scales = [0.0, 100.0, 1.0e5, 1.0e6, 2.0e6, 1.0e7, 1.0e8]
  for scale in scales {
    let ct = cache_tol(scale, scale)
    let wt = wrap_tol(scale)
    assert_true(ct <= wt)
    assert_true(ct >= 1.0e-7)
    if scale >= 1.0 {
      assert_false(scale <= scale - 0.001 + cache_tol(scale, scale - 0.001))
    }
  }
  assert_eq(cache_tol(100.0, 100.0), 1.0e-7)
  assert_eq(cache_tol(1.0e7, 1.0e7), 1.0e-7)
  let huge = cache_tol(1.0e8, 1.0e8)
  assert_true(huge > 1.0e-7 && huge < 1.0e-6)
}

///|
test "wb: pending_order auto-compacts under repeated retain/dec_ref without drain" {
  let cache = MeasureCache::new(max_definite_slots=1)
  let vm = VirtualTextMeasurer::new()
  let style = TextStyle::default()
  let max_c = @style.AvailableSpace::max_content()
  let r0 = cache.measure(
    vm,
    "alpha beta",
    style,
    @style.AvailableSpace::definite(50.0),
    max_c,
  )
  let id0 = r0.shaped_text_id()
  // Evict id0 so it enters pending_set.
  let _ = cache.measure(
    vm,
    "alpha beta",
    style,
    @style.AvailableSpace::definite(70.0),
    max_c,
  )
  assert_measure_cache_invariants(cache)
  assert_eq(cache.pending_retirement_count(), 1)
  // Repeatedly adopt(id0) -> adopt(none()) 60 times without draining.
  for _i = 0; _i < 60; _i = _i + 1 {
    cache.adopt(id0)
    assert_measure_cache_invariants(cache)
    cache.adopt(@geom.ShapedTextId::none())
    assert_measure_cache_invariants(cache)
  }
  // Memory bound held strictly throughout.
  assert_true(
    cache.pending_order.length() <= cache.pending_set.length() * 2 + 16,
  )
  // Single deduplicated drain of id0.
  let retired = cache.drain_retired()
  assert_eq(retired, [id0])
  vm.release(id0)
  cache.clear_all()
  assert_eq(cache.release_retired(vm), 1)
  assert_measure_cache_invariants(cache)
  vm.assert_clean()
}

///|
test "wb: 260-step pseudo-random stress enforces internal disjointness and exact ref-counts" {
  let cache = MeasureCache::new(max_definite_slots=3)
  let vm = VirtualTextMeasurer::new()
  let texts = ["hello world", "你好世界😀", "a b c d e", ""]
  let styles = [
    TextStyle::default(),
    TextStyle::default().with_wrap(TextWrap::NoWrap),
    TextStyle::default().with_max_lines(Some(2)),
    TextStyle::default().with_font_size(20.0),
  ]
  let widths : Array[@style.AvailableSpace] = [
    @style.AvailableSpace::min_content(),
    @style.AvailableSpace::max_content(),
    @style.AvailableSpace::definite(24.0),
    @style.AvailableSpace::definite(48.0),
    @style.AvailableSpace::definite(72.0),
    @style.AvailableSpace::definite(96.0),
    @style.AvailableSpace::definite(160.0),
  ]
  let heights : Array[@style.AvailableSpace] = [
    @style.AvailableSpace::max_content(),
    @style.AvailableSpace::min_content(),
    @style.AvailableSpace::definite(20.0),
    @style.AvailableSpace::definite(40.0),
    @style.AvailableSpace::definite(100.0),
  ]
  let mut seed : UInt64 = 0x9E3779B97F4A7C15UL
  let next_u = fn(bound : Int32) -> Int32 {
    seed = seed * 6364136223846793005UL + 1442695040888963407UL
    ((seed >> 33) % bound.to_uint64()).to_int()
  }
  let mut last_id = @geom.ShapedTextId::none()
  for _step = 0; _step < 260; _step = _step + 1 {
    let op = next_u(10)
    if op < 5 {
      let t = texts[next_u(texts.length())]
      let s = styles[next_u(styles.length())]
      let aw = widths[next_u(widths.length())]
      let ah = heights[next_u(heights.length())]
      let res = cache.measure(vm, t, s, aw, ah)
      last_id = res.shaped_text_id()
    } else if op == 5 {
      // Adopt last_id only if it is still active (could be live or pending!).
      if !last_id.is_none() && vm.is_active(last_id) {
        cache.adopt(last_id)
      }
    } else if op == 6 {
      // Re-adopt an arbitrary pending ID (B-01 stress!) if any exist.
      if cache.pending_order.length() > 0 {
        for cand in cache.pending_order {
          if cache.pending_set.contains(cand) {
            cache.adopt(cand)
            break
          }
        }
      } else {
        cache.adopt(@geom.ShapedTextId::none())
      }
    } else if op == 7 {
      cache.invalidate()
    } else if op == 8 {
      let _ = cache.release_retired(vm)
    } else {
      cache.adopt(@geom.ShapedTextId::none())
    }
    assert_measure_cache_invariants(cache)
    let adopted = cache.adopted_shaped_text_id()
    if !adopted.is_none() {
      assert_true(vm.is_active(adopted))
    }
    assert_eq(vm.invalid_release_calls(), 0)
    assert_eq(
      vm.active_shaped_count(),
      cache.live_shaped_count() + cache.pending_retirement_count(),
    )
  }
  cache.clear_all()
  assert_measure_cache_invariants(cache)
  let _ = cache.release_retired(vm)
  assert_measure_cache_invariants(cache)
  assert_eq(cache.live_shaped_count(), 0)
  assert_eq(cache.pending_retirement_count(), 0)
  assert_eq(cache.cached_entry_count(), 0)
  assert_true(cache.adopted_shaped_text_id().is_none())
  assert_eq(vm.active_shaped_count(), 0)
  vm.assert_clean()
}
