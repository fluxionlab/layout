///|
/// Custom `TextMeasurer` that returns `ShapedTextId::none()` on every call to
/// prove `MeasureCache` caches geometry while never tracking or releasing
/// `ShapedTextId::none()`.
struct NoneIdMeasurer {
  mut calls : Int32
  mut releases : Int32
}

///|
impl @text.TextMeasurer for NoneIdMeasurer with fn measure(
  self,
  text,
  style,
  _avail_w,
  _avail_h,
) -> @text.TextMeasureResult {
  self.calls = self.calls + 1
  let w = text.length().to_double() * style.font_size() * 0.5
  let h = style.line_height().resolve(style.font_size())
  @text.TextMeasureResult::new(
    size=@geom.Size::new(w, h),
    first_baseline=style.font_size() * 0.75,
    last_baseline=style.font_size() * 0.75,
    line_count=if text.length() == 0 { 0 } else { 1 },
    shaped_text_id=@geom.ShapedTextId::none(),
  )
}

///|
impl @text.TextMeasurer for NoneIdMeasurer with fn release(self, _id) -> Unit {
  self.releases = self.releases + 1
}

///|
/// Custom `TextMeasurer` that clips height against `Definite(avail_h)` so we
/// can verify height-compatibility misses actually trigger re-measurement and
/// return clipped results.
struct HeightClippingMeasurer {
  inner : @text.VirtualTextMeasurer
  mut calls : Int32
}

///|
impl @text.TextMeasurer for HeightClippingMeasurer with fn measure(
  self,
  text,
  style,
  avail_w,
  avail_h,
) -> @text.TextMeasureResult {
  self.calls = self.calls + 1
  let raw = self.inner.measure(text, style, avail_w, avail_h)
  let line_h = style.line_height().resolve(style.font_size())
  match avail_h {
    Definite(h_limit) =>
      if line_h > 0.0 && raw.size().height() > h_limit {
        let max_lines = (h_limit / line_h).floor().to_int()
        let clipped_lines = if max_lines < 0 { 0 } else { max_lines }
        let clipped_h = clipped_lines.to_double() * line_h
        @text.TextMeasureResult::new(
          size=@geom.Size::new(raw.size().width(), clipped_h),
          first_baseline=if clipped_lines > 0 {
            raw.first_baseline()
          } else {
            0.0
          },
          last_baseline=if clipped_lines > 0 {
            raw.first_baseline() + (clipped_lines - 1).to_double() * line_h
          } else {
            0.0
          },
          line_count=clipped_lines,
          shaped_text_id=raw.shaped_text_id(),
        )
      } else {
        raw
      }
    _ => raw
  }
}

///|
impl @text.TextMeasurer for HeightClippingMeasurer with fn release(self, id) -> Unit {
  self.inner.release(id)
}

///|
/// Custom `TextMeasurer` that intentionally reuses a configured `ShapedTextId`
/// across multiple queries / slot overwrites, testing multi-slot shared ID and
/// same-ID overwrite safety (`D-05`).
struct SharedIdMeasurer {
  current_id : @geom.ShapedTextId
  mut calls : Int32
  released : Array[@geom.ShapedTextId]
}

///|
impl @text.TextMeasurer for SharedIdMeasurer with fn measure(
  self,
  text,
  style,
  avail_w,
  _avail_h,
) -> @text.TextMeasureResult {
  self.calls = self.calls + 1
  let line_h = style.line_height().resolve(style.font_size())
  let w = match avail_w {
    Definite(v) => v
    MinContent => 16.0
    MaxContent => text.length().to_double() * 8.0
  }
  @text.TextMeasureResult::new(
    size=@geom.Size::new(w, line_h),
    first_baseline=14.0,
    last_baseline=14.0,
    line_count=1,
    shaped_text_id=self.current_id,
  )
}

///|
impl @text.TextMeasurer for SharedIdMeasurer with fn release(self, id) -> Unit {
  self.released.push(id)
}

///|
fn cold_measure(
  text : String,
  style : @text.TextStyle,
  avail_w : @style.AvailableSpace,
  avail_h : @style.AvailableSpace,
) -> @text.TextMeasureResult raise {
  let fresh = @text.VirtualTextMeasurer::new()
  let res = fresh.measure(text, style, avail_w, avail_h)
  fresh.release(res.shaped_text_id())
  fresh.assert_clean()
  res
}

///|
fn assert_same_geometry(
  actual : @text.TextMeasureResult,
  expected : @text.TextMeasureResult,
) -> Unit raise {
  assert_eq(actual.size(), expected.size())
  assert_eq(actual.line_count(), expected.line_count())
  assert_eq(actual.first_baseline(), expected.first_baseline())
  assert_eq(actual.last_baseline(), expected.last_baseline())
}

///|
test "MeasureCache: capacity clamping, trait object dispatch, and ShapedTextId::none handling" {
  let default_cache = @text.MeasureCache::new()
  assert_eq(default_cache.max_definite_slots(), 8)
  assert_eq(default_cache.cached_entry_count(), 0)
  assert_eq(default_cache.live_shaped_count(), 0)
  assert_eq(default_cache.pending_retirement_count(), 0)
  assert_true(default_cache.adopted_shaped_text_id().is_none())
  assert_eq(default_cache.cache_hits(), 0)
  assert_eq(default_cache.cache_misses(), 0)

  assert_eq(
    @text.MeasureCache::new(max_definite_slots=0).max_definite_slots(),
    1,
  )
  assert_eq(
    @text.MeasureCache::new(max_definite_slots=-7).max_definite_slots(),
    1,
  )
  assert_eq(
    @text.MeasureCache::new(max_definite_slots=3).max_definite_slots(),
    3,
  )

  // Verify `&TextMeasurer` trait-object dispatch and `ShapedTextId::none()`
  // exclusion from ref-counting / retirement.
  let none_m = NoneIdMeasurer::{ calls: 0, releases: 0, }
  let measurer_obj : &@text.TextMeasurer = none_m
  let cache = @text.MeasureCache::new(max_definite_slots=2)
  let style = @text.TextStyle::default()
  let max_c = @style.AvailableSpace::max_content()
  let r1 = cache.measure(measurer_obj, "hello", style, max_c, max_c)
  assert_true(r1.shaped_text_id().is_none())
  assert_eq(cache.cached_entry_count(), 1)
  assert_eq(cache.live_shaped_count(), 0)
  assert_eq(cache.pending_retirement_count(), 0)
  // Definite width >= actual width hits max_content slot.
  let r2 = cache.measure(
    measurer_obj,
    "hello",
    style,
    @style.AvailableSpace::definite(100.0),
    max_c,
  )
  assert_eq(r2, r1)
  assert_eq(none_m.calls, 1)
  assert_eq(cache.cache_hits(), 1)
  assert_eq(cache.cache_misses(), 1)
  // Adopt none, invalidate, clear_all, release_retired -> never calls release(none).
  cache.adopt(@geom.ShapedTextId::none())
  cache.invalidate()
  cache.clear_all()
  assert_eq(cache.pending_retirement_count(), 0)
  assert_eq(cache.release_retired(measurer_obj), 0)
  assert_eq(none_m.releases, 0)
}

///|
test "MeasureCache: Flexbox/Grid multi-pass probing sequence achieves zero redundant measures" {
  let vm = @text.VirtualTextMeasurer::new()
  let cache = @text.MeasureCache::new()
  let text = "hello world foo bar baz"
  let style = @text.TextStyle::default()
  let max_c = @style.AvailableSpace::max_content()
  let min_c = @style.AvailableSpace::min_content()

  // Pass 1: MaxContent intrinsic width probe (23 ASCII chars * 8 = 184, 1 line h=20)
  let r_max = cache.measure(vm, text, style, max_c, max_c)
  assert_same_geometry(r_max, cold_measure(text, style, max_c, max_c))
  assert_eq(r_max.size(), @geom.Size::new(184.0, 20.0))
  assert_eq(vm.measure_calls(), 1)

  // Pass 2: MinContent intrinsic width probe (5 chars * 8 = 40, 5 lines h=100)
  let r_min = cache.measure(vm, text, style, min_c, max_c)
  assert_same_geometry(r_min, cold_measure(text, style, min_c, max_c))
  assert_eq(r_min.size(), @geom.Size::new(40.0, 100.0))
  assert_eq(vm.measure_calls(), 2)

  // Pass 3: Wide Definite >= w_max hits max_content
  let wide_probes : Array[(@style.AvailableSpace, @style.AvailableSpace)] = [
    (@style.AvailableSpace::definite(300.0), max_c),
    (@style.AvailableSpace::definite(184.0), max_c),
    (
      @style.AvailableSpace::definite(220.0),
      @style.AvailableSpace::definite(40.0),
    ),
    (@style.AvailableSpace::definite(184.0 - 1.0e-7), max_c),
    (max_c, @style.AvailableSpace::definite(20.0)),
    (min_c, @style.AvailableSpace::definite(100.0)),
  ]
  for pair in wide_probes {
    let (aw, ah) = pair
    let r = cache.measure(vm, text, style, aw, ah)
    assert_same_geometry(r, cold_measure(text, style, aw, ah))
  }
  assert_eq(vm.measure_calls(), 2)
  assert_eq(cache.cache_hits(), 6)

  // Pass 4: Narrow wrap Definite(100.0) misses -> 2 lines ("hello world"=88, "foo bar baz"=88)
  let r_narrow = cache.measure(
    vm,
    text,
    style,
    @style.AvailableSpace::definite(100.0),
    max_c,
  )
  assert_eq(r_narrow.size(), @geom.Size::new(88.0, 40.0))
  assert_eq(r_narrow.line_count(), 2)
  assert_eq(vm.measure_calls(), 3)

  // Pass 5: Multiple micro-adjustments inside [w_actual=88, w_prev=100] +
  // cache_tol jitter (88 - 1e-7) + compatible heights ALL hit with 0 misses.
  let narrow_probes : Array[(@style.AvailableSpace, @style.AvailableSpace)] = [
    (@style.AvailableSpace::definite(96.0), max_c),
    (@style.AvailableSpace::definite(90.0), max_c),
    (@style.AvailableSpace::definite(88.0), max_c),
    (@style.AvailableSpace::definite(88.0 - 1.0e-7), max_c),
    (
      @style.AvailableSpace::definite(92.0),
      @style.AvailableSpace::definite(40.0),
    ),
    (
      @style.AvailableSpace::definite(92.0),
      @style.AvailableSpace::definite(100.0),
    ),
  ]
  for pair in narrow_probes {
    let (aw, ah) = pair
    let r = cache.measure(vm, text, style, aw, ah)
    assert_same_geometry(r, cold_measure(text, style, aw, ah))
    assert_eq(r.shaped_text_id(), r_narrow.shaped_text_id())
  }
  assert_eq(vm.measure_calls(), 3)
  assert_eq(cache.cache_hits(), 12)
  assert_eq(cache.cache_misses(), 3)

  cache.adopt(r_narrow.shaped_text_id())
  cache.clear_all()
  assert_eq(cache.release_retired(vm), 3)
  vm.assert_clean()
}

///|
test "MeasureCache: 4 overflow and critical-band slices repeat 8x with 1 measure and zero upward slack" {
  let max_c = @style.AvailableSpace::max_content()
  let default_style = @text.TextStyle::default()

  // Slice 1: Narrow container with wide Emoji ("😀" w=16 in Definite(10))
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let aw = @style.AvailableSpace::definite(10.0)
    let cold = cold_measure("😀", default_style, aw, max_c)
    assert_eq(cold.size(), @geom.Size::new(16.0, 20.0))
    for _i = 0; _i < 8; _i = _i + 1 {
      let r = cache.measure(vm, "😀", default_style, aw, max_c)
      assert_same_geometry(r, cold)
    }
    assert_eq(vm.measure_calls(), 1)
    assert_eq(cache.cached_entry_count(), 1)
    assert_eq(cache.cache_hits(), 7)
    // Zero upward slack: widening 10 -> 12 must MISS.
    let _ = cache.measure(
      vm,
      "😀",
      default_style,
      @style.AvailableSpace::definite(12.0),
      max_c,
    )
    assert_eq(vm.measure_calls(), 2)
    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Slice 2: TextWrap::NoWrap overflow ("hello world" w=88 in Definite(50))
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let nowrap = default_style.with_wrap(@text.TextWrap::NoWrap)
    let aw = @style.AvailableSpace::definite(50.0)
    let cold = cold_measure("hello world", nowrap, aw, max_c)
    assert_eq(cold.size(), @geom.Size::new(88.0, 20.0))
    for _i = 0; _i < 8; _i = _i + 1 {
      let r = cache.measure(vm, "hello world", nowrap, aw, max_c)
      assert_same_geometry(r, cold)
    }
    assert_eq(vm.measure_calls(), 1)
    assert_eq(cache.cached_entry_count(), 1)
    // Widening 50 -> 60 must MISS.
    let _ = cache.measure(
      vm,
      "hello world",
      nowrap,
      @style.AvailableSpace::definite(60.0),
      max_c,
    )
    assert_eq(vm.measure_calls(), 2)
    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Slice 3: Unclipped 2-line height overflow ("hello world" h=40 in Definite(20))
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let aw = @style.AvailableSpace::definite(50.0)
    let ah = @style.AvailableSpace::definite(20.0)
    let cold = cold_measure("hello world", default_style, aw, ah)
    assert_eq(cold.size(), @geom.Size::new(40.0, 40.0))
    for _i = 0; _i < 8; _i = _i + 1 {
      let r = cache.measure(vm, "hello world", default_style, aw, ah)
      assert_same_geometry(r, cold)
    }
    assert_eq(vm.measure_calls(), 1)
    assert_eq(cache.cached_entry_count(), 1)
    // Widening height 20 -> 25 must MISS (zero upward slack on height).
    let _ = cache.measure(
      vm,
      "hello world",
      default_style,
      aw,
      @style.AvailableSpace::definite(25.0),
    )
    assert_eq(vm.measure_calls(), 2)
    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Slice 4: Critical band w = 88.0 - 5e-7 in [w_max - wrap_tol, w_max - cache_tol]
  let vm = @text.VirtualTextMeasurer::new()
  let cache = @text.MeasureCache::new()
  let aw = @style.AvailableSpace::definite(88.0 - 5.0e-7)
  let cold = cold_measure("hello world", default_style, aw, max_c)
  assert_eq(cold.size(), @geom.Size::new(88.0, 20.0))
  assert_eq(cold.line_count(), 1)
  for _i = 0; _i < 8; _i = _i + 1 {
    let r = cache.measure(vm, "hello world", default_style, aw, max_c)
    assert_same_geometry(r, cold)
  }
  assert_eq(vm.measure_calls(), 1)
  assert_eq(cache.cached_entry_count(), 1)
  // Reverse widening to 88.0 must MISS (zero upward slack).
  let _ = cache.measure(
    vm,
    "hello world",
    default_style,
    @style.AvailableSpace::definite(88.0),
    max_c,
  )
  assert_eq(vm.measure_calls(), 2)
  cache.clear_all()
  assert_eq(cache.release_retired(vm), 2)
  vm.assert_clean()
}

///|
test "MeasureCache: negative controls, w_max/w_crit jitter, and 1.0e7 scale zero divergence" {
  let max_c = @style.AvailableSpace::max_content()
  let min_c = @style.AvailableSpace::min_content()
  let default_style = @text.TextStyle::default()

  // Negative Control 1: MinContent -> Definite(w <= w_min) MUST MISS.
  // "a b hello": MinContent puts each word on its own line (3 lines, w_min=40).
  // Definite(40.0) packs "a b" (24) on line 1 and "hello" (40) on line 2 (2 lines!).
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let r_min = cache.measure(vm, "a b hello", default_style, min_c, max_c)
    assert_eq(r_min.size(), @geom.Size::new(40.0, 60.0))
    assert_eq(r_min.line_count(), 3)
    let r_def = cache.measure(
      vm,
      "a b hello",
      default_style,
      @style.AvailableSpace::definite(40.0),
      max_c,
    )
    assert_eq(vm.measure_calls(), 2)
    assert_eq(r_def.size(), @geom.Size::new(40.0, 40.0))
    assert_eq(r_def.line_count(), 2)
    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Negative Control 2: Definite(w_req > w_prev) MUST MISS (including max_lines=Some(1)).
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let one_line = default_style.with_max_lines(Some(1))
    let r1 = cache.measure(
      vm,
      "hello world",
      one_line,
      @style.AvailableSpace::definite(64.0),
      max_c,
    )
    assert_eq(r1.size(), @geom.Size::new(40.0, 20.0))
    assert_eq(r1.line_count(), 1)
    let r2 = cache.measure(
      vm,
      "hello world",
      one_line,
      @style.AvailableSpace::definite(120.0),
      max_c,
    )
    assert_eq(vm.measure_calls(), 2)
    assert_eq(r2.size(), @geom.Size::new(88.0, 20.0))
    assert_eq(r2.line_count(), 1)
    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Negative Control 3: Definite(w_req < w_actual - 0.001) MUST MISS.
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let _ = cache.measure(vm, "hello world", default_style, max_c, max_c)
    let r_narrow = cache.measure(
      vm,
      "hello world",
      default_style,
      @style.AvailableSpace::definite(88.0 - 0.001),
      max_c,
    )
    assert_eq(vm.measure_calls(), 2)
    assert_eq(r_narrow.line_count(), 2)
    assert_eq(r_narrow.size(), @geom.Size::new(40.0, 40.0))
    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Negative Control 4: Definite(h_req < h_actual - 0.001) MUST MISS (with real height clipper).
  {
    let inner = @text.VirtualTextMeasurer::new()
    let clipper = HeightClippingMeasurer::{ inner, calls: 0, }
    let cache = @text.MeasureCache::new()
    let r_full = cache.measure(
      clipper,
      "hello world",
      default_style,
      @style.AvailableSpace::definite(50.0),
      max_c,
    )
    assert_eq(r_full.size(), @geom.Size::new(40.0, 40.0))
    assert_eq(r_full.line_count(), 2)
    let r_tight_h = cache.measure(
      clipper,
      "hello world",
      default_style,
      @style.AvailableSpace::definite(50.0),
      @style.AvailableSpace::definite(40.0 - 0.001),
    )
    assert_eq(clipper.calls, 2)
    assert_eq(r_tight_h.size(), @geom.Size::new(40.0, 20.0))
    assert_eq(r_tight_h.line_count(), 1)
    cache.clear_all()
    assert_eq(cache.release_retired(clipper), 2)
    inner.assert_clean()
  }

  // Negative Control 5: w_max / w_crit jitter matrix (11x11 pairs + MaxContent) -> zero divergence.
  {
    let w_max = 88.0
    let w_crit = w_max - 1.0e-6
    let jitter_widths = [
      w_max,
      w_max - 1.0e-12,
      w_max - 1.0e-9,
      w_max - 1.0e-7,
      w_max - 5.0e-7,
      w_crit + 1.0e-8,
      w_crit + 1.0e-10,
      w_crit - 1.0e-10,
      w_crit - 1.0e-8,
      w_max - 1.0e-5,
      w_max - 1.0e-3,
    ]
    for w1 in jitter_widths {
      let vm = @text.VirtualTextMeasurer::new()
      let cache = @text.MeasureCache::new()
      let _ = cache.measure(vm, "hello world", default_style, max_c, max_c)
      let r1 = cache.measure(
        vm,
        "hello world",
        default_style,
        @style.AvailableSpace::definite(w1),
        max_c,
      )
      assert_same_geometry(
        r1,
        cold_measure(
          "hello world",
          default_style,
          @style.AvailableSpace::definite(w1),
          max_c,
        ),
      )
      for w2 in jitter_widths {
        let r2 = cache.measure(
          vm,
          "hello world",
          default_style,
          @style.AvailableSpace::definite(w2),
          max_c,
        )
        assert_same_geometry(
          r2,
          cold_measure(
            "hello world",
            default_style,
            @style.AvailableSpace::definite(w2),
            max_c,
          ),
        )
      }
      cache.clear_all()
      let _ = cache.release_retired(vm)
      vm.assert_clean()
    }
  }

  // Negative Control 6: Large coordinate scale 1.1e7 (font_size = 2.0e6 -> narrow=1.0e6).
  let big_style = default_style.with_font_size(2.0e6)
  let w_big = 11.0 * 1.0e6
  let big_crit = w_big - 1.0e-6
  let big_widths = [
    w_big,
    w_big - 1.0e-8,
    w_big - 1.0e-7,
    big_crit + 1.0e-9,
    big_crit - 1.0e-9,
    w_big - 0.001,
    w_big - 0.01,
    w_big - 1.0,
  ]
  // Verify w_big - 0.001 explicitly misses from MaxContent and wraps to 2 lines.
  let vm_check = @text.VirtualTextMeasurer::new()
  let c_check = @text.MeasureCache::new()
  let r_big_max = c_check.measure(
    vm_check, "hello world", big_style, max_c, max_c,
  )
  assert_eq(r_big_max.size().width(), w_big)
  assert_eq(r_big_max.line_count(), 1)
  let r_big_narrow = c_check.measure(
    vm_check,
    "hello world",
    big_style,
    @style.AvailableSpace::definite(w_big - 0.001),
    max_c,
  )
  assert_eq(vm_check.measure_calls(), 2)
  assert_eq(r_big_narrow.line_count(), 2)
  c_check.clear_all()
  assert_eq(c_check.release_retired(vm_check), 2)
  vm_check.assert_clean()

  for w1 in big_widths {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let _ = cache.measure(vm, "hello world", big_style, max_c, max_c)
    let aw1 = @style.AvailableSpace::definite(w1)
    assert_same_geometry(
      cache.measure(vm, "hello world", big_style, aw1, max_c),
      cold_measure("hello world", big_style, aw1, max_c),
    )
    for w2 in big_widths {
      let aw2 = @style.AvailableSpace::definite(w2)
      assert_same_geometry(
        cache.measure(vm, "hello world", big_style, aw2, max_c),
        cold_measure("hello world", big_style, aw2, max_c),
      )
    }
    cache.clear_all()
    let _ = cache.release_retired(vm)
    vm.assert_clean()
  }
}

///|
test "MeasureCache: LRU eviction preserves recently-hit definite entry" {
  let vm = @text.VirtualTextMeasurer::new()
  let cache = @text.MeasureCache::new(max_definite_slots=2)
  let style = @text.TextStyle::default()
  let max_c = @style.AvailableSpace::max_content()
  let text = "aa bb cc dd ee ff gg hh"

  // Miss 1: W=48, Miss 2: W=72 -> slots = [48, 72]
  let r1 = cache.measure(
    vm,
    text,
    style,
    @style.AvailableSpace::definite(48.0),
    max_c,
  )
  let r2 = cache.measure(
    vm,
    text,
    style,
    @style.AvailableSpace::definite(72.0),
    max_c,
  )
  assert_eq(vm.measure_calls(), 2)
  assert_eq(cache.cached_entry_count(), 2)

  // Hit W=48 -> promotes 48 to MRU: slots = [72, 48]
  let r1_hit = cache.measure(
    vm,
    text,
    style,
    @style.AvailableSpace::definite(48.0),
    max_c,
  )
  assert_eq(r1_hit.shaped_text_id(), r1.shaped_text_id())
  assert_eq(vm.measure_calls(), 2)

  // Miss 3: W=104 -> evicts LRU (72), keeps 48: slots = [48, 104]
  let _r3 = cache.measure(
    vm,
    text,
    style,
    @style.AvailableSpace::definite(104.0),
    max_c,
  )
  assert_eq(vm.measure_calls(), 3)
  assert_eq(cache.pending_retirement_count(), 1)
  assert_eq(cache.drain_retired(), [r2.shaped_text_id()])
  vm.release(r2.shaped_text_id())

  // W=48 still hits with 0 new measures!
  let r1_still = cache.measure(
    vm,
    text,
    style,
    @style.AvailableSpace::definite(48.0),
    max_c,
  )
  assert_eq(r1_still.shaped_text_id(), r1.shaped_text_id())
  assert_eq(vm.measure_calls(), 3)

  cache.clear_all()
  assert_eq(cache.release_retired(vm), 2)
  vm.assert_clean()
}

///|
test "MeasureCache: deterministic lifecycle matrix (LRU+adopted, B-01 evict-then-adopt, shared ID, dedup)" {
  let style = @text.TextStyle::default()
  let max_c = @style.AvailableSpace::max_content()
  let min_c = @style.AvailableSpace::min_content()

  // Scenario 1: LRU eviction hitting currently adopted frame keeps it alive.
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new(max_definite_slots=2)
    let r_a = cache.measure(
      vm,
      "one two three four",
      style,
      @style.AvailableSpace::definite(40.0),
      max_c,
    )
    let id_a = r_a.shaped_text_id()
    cache.adopt(id_a)
    let _r_b = cache.measure(
      vm,
      "one two three four",
      style,
      @style.AvailableSpace::definite(70.0),
      max_c,
    )
    let r_c = cache.measure(
      vm,
      "one two three four",
      style,
      @style.AvailableSpace::definite(100.0),
      max_c,
    )
    // id_a evicted from LRU, but still adopted -> NOT retired!
    assert_eq(cache.pending_retirement_count(), 0)
    assert_eq(cache.release_retired(vm), 0)
    assert_true(vm.is_active(id_a))
    assert_true(vm.caret_rect(id_a, 0) is Some(_))

    // Switching adoption to r_c retires id_a once.
    cache.adopt(r_c.shaped_text_id())
    assert_eq(cache.pending_retirement_count(), 1)
    assert_eq(cache.release_retired(vm), 1)
    assert_false(vm.is_active(id_a))
    assert_true(vm.is_active(r_c.shaped_text_id()))

    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Scenario 2 (B-01 exact repro): evict -> adopt(evicted_id) -> release_retired
  // AND invalidate -> adopt(evicted_id) -> release_retired.
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new(max_definite_slots=1)
    let r1 = cache.measure(
      vm,
      "hello world",
      style,
      @style.AvailableSpace::definite(40.0),
      max_c,
    )
    let id1 = r1.shaped_text_id()
    // Evict id1 into the pending ledger.
    let r2 = cache.measure(
      vm,
      "hello world",
      style,
      @style.AvailableSpace::definite(70.0),
      max_c,
    )
    assert_eq(cache.pending_retirement_count(), 1)
    // Adopt id1 BEFORE release_retired -> must revoke pending retirement!
    cache.adopt(id1)
    assert_eq(cache.pending_retirement_count(), 0)
    assert_eq(cache.live_shaped_count(), 2)
    assert_eq(cache.release_retired(vm), 0)
    assert_true(vm.is_active(id1))
    assert_true(vm.is_active(r2.shaped_text_id()))

    // Now invalidate (r2 enters the pending ledger, id1 remains adopted), then adopt(r2)!
    cache.invalidate()
    assert_eq(cache.pending_retirement_count(), 1)
    cache.adopt(r2.shaped_text_id())
    // id1 retired, r2 revoked from pending and adopted!
    assert_eq(cache.pending_retirement_count(), 1)
    assert_eq(cache.release_retired(vm), 1)
    assert_false(vm.is_active(id1))
    assert_true(vm.is_active(r2.shaped_text_id()))

    // Repeated adopt(same_id) must not inflate ref count.
    cache.adopt(r2.shaped_text_id())
    cache.adopt(r2.shaped_text_id())
    cache.adopt(r2.shaped_text_id())
    cache.adopt(@geom.ShapedTextId::none())
    assert_eq(cache.pending_retirement_count(), 1)
    assert_eq(cache.release_retired(vm), 1)
    assert_eq(cache.live_shaped_count(), 0)
    assert_eq(vm.active_shaped_count(), 0)
    vm.assert_clean()
  }

  // Scenario 3: Text/style change invalidates slots while keeping adopted alive;
  // drain_retired_into appends cleanly.
  {
    let vm = @text.VirtualTextMeasurer::new()
    let cache = @text.MeasureCache::new()
    let r1 = cache.measure(vm, "alpha", style, max_c, max_c)
    let r2 = cache.measure(vm, "alpha", style, min_c, max_c)
    cache.adopt(r1.shaped_text_id())
    // Text changes -> invalidates both slots, only r2 enters pending (r1 adopted).
    let r3 = cache.measure(vm, "beta", style, max_c, max_c)
    assert_eq(cache.pending_retirement_count(), 1)
    let drained : Array[@geom.ShapedTextId] = []
    cache.drain_retired_into(drained)
    assert_eq(drained, [r2.shaped_text_id()])
    vm.release(r2.shaped_text_id())
    assert_true(vm.is_active(r1.shaped_text_id()))
    // Style change invalidates r3 while keeping r1 adopted.
    let r4 = cache.measure(vm, "beta", style.with_font_size(24.0), max_c, max_c)
    cache.drain_retired_into(drained)
    assert_eq(drained, [r2.shaped_text_id(), r3.shaped_text_id()])
    vm.release(r3.shaped_text_id())
    assert_true(vm.is_active(r1.shaped_text_id()))
    assert_true(vm.is_active(r4.shaped_text_id()))

    cache.clear_all()
    assert_eq(cache.release_retired(vm), 2)
    vm.assert_clean()
  }

  // Scenario 4: Shared ID across multiple slots + same-ID slot overwrite +
  // dec_ref -> retain -> dec_ref deduplication before drain.
  let shared_id = @geom.ShapedTextId::from_u64(77UL)
  let m = SharedIdMeasurer::{ current_id: shared_id, calls: 0, released: [], }
  let cache = @text.MeasureCache::new(max_definite_slots=1)

  // Populate min_content, max_content, definite_slots[0], and adopted all with shared_id.
  let _ = cache.measure(m, "shared", style, min_c, max_c)
  let _ = cache.measure(m, "shared", style, max_c, max_c)
  let _ = cache.measure(
    m,
    "shared",
    style,
    @style.AvailableSpace::definite(10.0),
    max_c,
  )
  cache.adopt(shared_id)
  assert_eq(cache.live_shaped_count(), 1)
  assert_eq(cache.pending_retirement_count(), 0)

  // Overwrite definite slot (cap=1) with SAME shared_id -> never retires!
  let _ = cache.measure(
    m,
    "shared",
    style,
    @style.AvailableSpace::definite(20.0),
    max_c,
  )
  // Overwrite min_content with tighter height returning SAME shared_id -> never retires!
  let _ = cache.measure(
    m,
    "shared",
    style,
    min_c,
    @style.AvailableSpace::definite(10.0),
  )
  // Overwrite max_content with tighter height returning SAME shared_id -> never retires!
  let _ = cache.measure(
    m,
    "shared",
    style,
    max_c,
    @style.AvailableSpace::definite(10.0),
  )
  assert_eq(cache.pending_retirement_count(), 0)
  assert_eq(cache.live_shaped_count(), 1)

  // Invalidate drops 3 slot refs, leaving adopted ref = 1 -> still not retired!
  cache.invalidate()
  assert_eq(cache.live_shaped_count(), 1)
  assert_eq(cache.pending_retirement_count(), 0)

  // dec_ref -> retain -> dec_ref BEFORE drain -> must retire EXACTLY ONCE!
  cache.adopt(@geom.ShapedTextId::none())
  assert_eq(cache.pending_retirement_count(), 1)
  cache.adopt(shared_id)
  assert_eq(cache.pending_retirement_count(), 0)
  cache.adopt(@geom.ShapedTextId::none())
  assert_eq(cache.pending_retirement_count(), 1)

  assert_eq(cache.release_retired(m), 1)
  assert_eq(m.released, [shared_id])
  assert_eq(cache.live_shaped_count(), 0)
  assert_eq(cache.pending_retirement_count(), 0)
}

///|
test "MeasureCache: 300-step deterministic pseudo-random interleaved stress (R-03)" {
  let vm = @text.VirtualTextMeasurer::new()
  let cache = @text.MeasureCache::new(max_definite_slots=4)
  let texts = [
    "hello world foo bar", "中文测试😀🚀布局缓存", "a b hello", "line1\nline2\r\n😀end",
    "",
  ]
  let styles = [
    @text.TextStyle::default(),
    @text.TextStyle::default().with_wrap(@text.TextWrap::NoWrap),
    @text.TextStyle::default().with_wrap(@text.TextWrap::BreakWord),
    @text.TextStyle::default().with_max_lines(Some(2)),
    @text.TextStyle::default().with_font_size(24.0),
  ]
  let widths : Array[@style.AvailableSpace] = [
    @style.AvailableSpace::min_content(),
    @style.AvailableSpace::max_content(),
    @style.AvailableSpace::definite(10.0),
    @style.AvailableSpace::definite(40.0),
    @style.AvailableSpace::definite(64.0),
    @style.AvailableSpace::definite(88.0 - 5.0e-7),
    @style.AvailableSpace::definite(88.0),
    @style.AvailableSpace::definite(120.0),
    @style.AvailableSpace::definite(240.0),
  ]
  let heights : Array[@style.AvailableSpace] = [
    @style.AvailableSpace::max_content(),
    @style.AvailableSpace::min_content(),
    @style.AvailableSpace::definite(20.0),
    @style.AvailableSpace::definite(40.0),
    @style.AvailableSpace::definite(120.0),
  ]
  let recent_ids : Array[@geom.ShapedTextId] = []
  let mut seed : UInt64 = 0xD1B54A32D192ED03UL
  let next_u = fn(bound : Int32) -> Int32 {
    seed = seed * 6364136223846793005UL + 1442695040888963407UL
    ((seed >> 33) % bound.to_uint64()).to_int()
  }
  for _step = 0; _step < 300; _step = _step + 1 {
    let op = next_u(12)
    if op < 6 {
      let t = texts[next_u(texts.length())]
      let s = styles[next_u(styles.length())]
      let aw = widths[next_u(widths.length())]
      let ah = heights[next_u(heights.length())]
      let res = cache.measure(vm, t, s, aw, ah)
      // Every cached or fresh measurement MUST match cold VirtualTextMeasurer!
      assert_same_geometry(res, cold_measure(t, s, aw, ah))
      recent_ids.push(res.shaped_text_id())
      if recent_ids.length() > 12 {
        let _ = recent_ids.remove(0)
      }
    } else if op < 8 {
      // Adopt a recently seen still-active handle (may be currently in cache OR
      // just evicted into the pending ledger!).
      if recent_ids.length() > 0 {
        let cand = recent_ids[next_u(recent_ids.length())]
        if vm.is_active(cand) {
          cache.adopt(cand)
        }
      }
    } else if op == 8 {
      cache.adopt(@geom.ShapedTextId::none())
    } else if op == 9 {
      cache.invalidate()
    } else if op == 10 {
      let _ = cache.release_retired(vm)
    } else {
      cache.clear_all()
      let _ = cache.release_retired(vm)
    }

    // Per-step strong invariants:
    // 1. Adopted frame is always alive in VirtualTextMeasurer (zero early release).
    let adopted = cache.adopted_shaped_text_id()
    if !adopted.is_none() {
      assert_true(vm.is_active(adopted))
    }
    // 2. Zero invalid releases (no double, unknown, or none() release).
    assert_eq(vm.invalid_release_calls(), 0)
    // 3. Exact handle conservation law: active == live + pending (proves disjointness & zero leaks).
    assert_eq(
      vm.active_shaped_count(),
      cache.live_shaped_count() + cache.pending_retirement_count(),
    )
  }

  // Final teardown & strict cleanliness assertion.
  cache.clear_all()
  let _ = cache.release_retired(vm)
  assert_eq(cache.live_shaped_count(), 0)
  assert_eq(cache.pending_retirement_count(), 0)
  assert_eq(cache.cached_entry_count(), 0)
  assert_true(cache.adopted_shaped_text_id().is_none())
  assert_eq(vm.active_shaped_count(), 0)
  assert_eq(vm.invalid_release_calls(), 0)
  vm.assert_clean()
}

///|
test "MeasureCache: self-check sweep across whitespace, CJK, Emoji, CRLF, and wrap modes matches cold measure" {
  let max_c = @style.AvailableSpace::max_content()
  let min_c = @style.AvailableSpace::min_content()
  let texts = [
    "hello   world", "   hello   ", "你好世界😀🚀测试", "superlongword😀end",
    "a\nb\r\nc d e",
  ]
  let styles = [
    @text.TextStyle::default(),
    @text.TextStyle::default().with_wrap(@text.TextWrap::NoWrap),
    @text.TextStyle::default().with_wrap(@text.TextWrap::BreakWord),
    @text.TextStyle::default().with_max_lines(Some(2)),
  ]
  let widths : Array[@style.AvailableSpace] = [
    max_c,
    min_c,
    @style.AvailableSpace::definite(200.0),
    @style.AvailableSpace::definite(100.0),
    @style.AvailableSpace::definite(64.0),
    @style.AvailableSpace::definite(48.0),
    @style.AvailableSpace::definite(40.0),
    @style.AvailableSpace::definite(24.0),
    @style.AvailableSpace::definite(10.0),
    @style.AvailableSpace::definite(0.0),
    @style.AvailableSpace::definite(48.0),
    @style.AvailableSpace::definite(100.0),
  ]
  let vm = @text.VirtualTextMeasurer::new()
  let cache = @text.MeasureCache::new(max_definite_slots=6)
  for t in texts {
    for s in styles {
      for aw in widths {
        let res = cache.measure(vm, t, s, aw, max_c)
        assert_same_geometry(res, cold_measure(t, s, aw, max_c))
      }
    }
  }
  assert_true(cache.cache_hits() > 0)
  cache.clear_all()
  let _ = cache.release_retired(vm)
  assert_eq(cache.live_shaped_count(), 0)
  assert_eq(cache.pending_retirement_count(), 0)
  vm.assert_clean()
}

///|
test "a revoked retirement loses its original position when the ID retires again" {
  let cache = @text.MeasureCache::new()
  let a = @geom.ShapedTextId::from_u64(42UL)
  let b = @geom.ShapedTextId::from_u64(43UL)
  cache.adopt(a)
  cache.adopt(b)
  cache.clear_all()
  cache.adopt(a)
  cache.clear_all()
  assert_eq(cache.drain_retired(), [b, a])
  assert_eq(cache.live_shaped_count(), 0)
  assert_eq(cache.pending_retirement_count(), 0)
}

///|
test "ledger counts shared caches once and isolates a standalone cache with the same ID" {
  let ledger = @text.ShapedTextLedger::new()
  let a = ledger.new_cache()
  let b = ledger.new_cache(max_definite_slots=1)
  let independent = @text.MeasureCache::new()
  let id = @geom.ShapedTextId::from_u64(42UL)
  let m : SharedIdMeasurer = { current_id: id, calls: 0, released: [], }
  let space = @style.AvailableSpace::max_content()
  for cache in [a, b, independent] {
    ignore(cache.measure(m, "x", @text.TextStyle::default(), space, space))
    cache.adopt(id)
  }
  assert_eq(ledger.retained_count(), 1)
  a.clear_all()
  assert_eq(a.live_shaped_count(), 1)
  assert_eq(ledger.drain_retired(), [])
  b.invalidate()
  assert_eq(b.adopted_shaped_text_id(), id)
  assert_eq(b.pending_retirement_count(), 0)
  b.clear_all()
  assert_eq(a.live_shaped_count(), 0)
  assert_eq(b.pending_retirement_count(), 1)
  assert_eq(ledger.retained_count(), 1)
  assert_eq(independent.drain_retired(), [])
  assert_eq(independent.live_shaped_count(), 1)
  a.adopt(id)
  assert_eq(b.pending_retirement_count(), 0)
  assert_eq(ledger.drain_retired(), [])
  let other = @geom.ShapedTextId::from_u64(43UL)
  a.adopt(other)
  a.adopt(id)
  assert_eq(ledger.drain_retired(), [other])
  a.clear_all()
  assert_eq(ledger.drain_retired(), [id])
  assert_eq(b.drain_retired(), [])
  assert_eq(ledger.retained_count(), 0)
  independent.clear_all()
  assert_eq(independent.drain_retired(), [id])
  assert_eq(independent.live_shaped_count(), 0)
  assert_eq(independent.pending_retirement_count(), 0)
}
