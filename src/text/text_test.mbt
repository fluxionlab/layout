///|
fn[T : Debug] assert_debug_non_empty(value : T) -> Unit raise {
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
fn is_pos_zero(v : Double) -> Bool {
  v == 0.0 && v.reinterpret_as_uint64() == 0UL
}

///|
fn assert_rect_finite(r : @geom.Rect) -> Unit raise {
  assert_false(r.x().is_nan() || r.x().is_inf())
  assert_false(r.y().is_nan() || r.y().is_inf())
  assert_false(r.width().is_nan() || r.width().is_inf())
  assert_false(r.height().is_nan() || r.height().is_inf())
}

///|
/// External custom `TextMeasurer` + `TextLayoutQuery` implementation to prove
/// `pub(open) trait` openness and `&Trait` trait-object dispatch across backends.
struct CustomProbeMeasurer {
  mut calls : Int32
  mut releases : Int32
  last_released : Array[@geom.ShapedTextId]
}

///|
impl @text.TextMeasurer for CustomProbeMeasurer with fn measure(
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
    shaped_text_id=@geom.ShapedTextId::from_u64(self.calls.to_uint64() + 100UL),
  )
}

///|
impl @text.TextMeasurer for CustomProbeMeasurer with fn release(self, id) -> Unit {
  self.releases = self.releases + 1
  self.last_released.push(id)
}

///|
impl @text.TextLayoutQuery for CustomProbeMeasurer with fn caret_rect(
  _self,
  id,
  offset,
) -> @geom.Rect? {
  if id.is_none() {
    None
  } else {
    let x = if offset < 0 { 0.0 } else { offset.to_double() * 8.0 }
    Some(@geom.Rect::new(x, 0.0, 1.0, 20.0))
  }
}

///|
impl @text.TextLayoutQuery for CustomProbeMeasurer with fn selection_rects(
  _self,
  id,
  start_utf16,
  end_utf16,
) -> Array[@geom.Rect] {
  if id.is_none() || start_utf16 == end_utf16 {
    []
  } else {
    let s = if start_utf16 < end_utf16 { start_utf16 } else { end_utf16 }
    let e = if start_utf16 < end_utf16 { end_utf16 } else { start_utf16 }
    [@geom.Rect::new(s.to_double() * 8.0, 0.0, (e - s).to_double() * 8.0, 20.0)]
  }
}

///|
impl @text.TextLayoutQuery for CustomProbeMeasurer with fn hit_test_point(
  _self,
  id,
  pt,
) -> @text.TextHitResult? {
  if id.is_none() {
    None
  } else {
    let off = if pt.x() <= 0.0 { 0 } else { (pt.x() / 8.0).to_int() }
    Some(@text.TextHitResult::new(off, @text.TextAffinity::Leading, 0))
  }
}

///|
fn measure_via_trait_obj(
  measurer : &@text.TextMeasurer,
  text : String,
  style : @text.TextStyle,
  w : @style.AvailableSpace,
  h : @style.AvailableSpace,
) -> @text.TextMeasureResult {
  measurer.measure(text, style, w, h)
}

///|
fn release_via_trait_obj(
  measurer : &@text.TextMeasurer,
  id : @geom.ShapedTextId,
) -> Unit {
  measurer.release(id)
}

///|
fn query_via_trait_obj(
  query : &@text.TextLayoutQuery,
  id : @geom.ShapedTextId,
  offset : Int32,
  sel_start : Int32,
  sel_end : Int32,
  pt : @geom.Point,
) -> (@geom.Rect?, Array[@geom.Rect], @text.TextHitResult?) {
  (
    query.caret_rect(id, offset),
    query.selection_rects(id, sel_start, sel_end),
    query.hit_test_point(id, pt),
  )
}

///|
test "REQ-02: LineHeight, FontWeight, FontStyle, TextWrap sanitization, Eq, Hash, Debug" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  // LineHeight sanitization & try_* negative controls
  assert_true(@text.LineHeight::normal() is @text.LineHeight::Normal)
  assert_eq(@text.LineHeight::multiple(nan), @text.LineHeight::multiple(0.0))
  assert_eq(@text.LineHeight::multiple(pos_inf), @text.LineHeight::multiple(0.0))
  assert_eq(@text.LineHeight::multiple(neg_inf), @text.LineHeight::multiple(0.0))
  assert_eq(@text.LineHeight::multiple(-2.5), @text.LineHeight::multiple(0.0))
  assert_eq(@text.LineHeight::multiple(neg_zero), @text.LineHeight::multiple(0.0))
  assert_eq(
    hash_of(@text.LineHeight::multiple(neg_zero)),
    hash_of(@text.LineHeight::multiple(0.0)),
  )

  assert_eq(@text.LineHeight::px(nan), @text.LineHeight::px(0.0))
  assert_eq(@text.LineHeight::px(pos_inf), @text.LineHeight::px(0.0))
  assert_eq(@text.LineHeight::px(neg_inf), @text.LineHeight::px(0.0))
  assert_eq(@text.LineHeight::px(-10.0), @text.LineHeight::px(0.0))
  assert_eq(@text.LineHeight::px(neg_zero), @text.LineHeight::px(0.0))
  assert_eq(
    hash_of(@text.LineHeight::px(neg_zero)),
    hash_of(@text.LineHeight::px(0.0)),
  )

  assert_eq(@text.LineHeight::try_multiple(nan), None)
  assert_eq(@text.LineHeight::try_multiple(pos_inf), None)
  assert_eq(@text.LineHeight::try_multiple(neg_inf), None)
  assert_eq(@text.LineHeight::try_multiple(-0.001), None)
  assert_eq(
    @text.LineHeight::try_multiple(neg_zero),
    Some(@text.LineHeight::multiple(0.0)),
  )
  assert_eq(
    @text.LineHeight::try_multiple(1.5),
    Some(@text.LineHeight::multiple(1.5)),
  )

  assert_eq(@text.LineHeight::try_px(nan), None)
  assert_eq(@text.LineHeight::try_px(pos_inf), None)
  assert_eq(@text.LineHeight::try_px(neg_inf), None)
  assert_eq(@text.LineHeight::try_px(-1.0), None)
  assert_eq(
    @text.LineHeight::try_px(neg_zero),
    Some(@text.LineHeight::px(0.0)),
  )
  assert_eq(@text.LineHeight::try_px(24.0), Some(@text.LineHeight::px(24.0)))

  // LineHeight::resolve including overflow safety
  assert_eq(@text.LineHeight::normal().resolve(16.0), 20.0)
  assert_eq(@text.LineHeight::multiple(1.5).resolve(16.0), 24.0)
  assert_eq(@text.LineHeight::px(18.0).resolve(16.0), 18.0)
  assert_true(is_pos_zero(@text.LineHeight::normal().resolve(nan)))
  assert_true(is_pos_zero(@text.LineHeight::multiple(2.0).resolve(1.0e308)))

  // FontWeight clamping & try_new
  assert_eq(@text.FontWeight::normal().value(), 400)
  assert_eq(@text.FontWeight::bold().value(), 700)
  assert_eq(@text.FontWeight::new(-50).value(), 1)
  assert_eq(@text.FontWeight::new(0).value(), 1)
  assert_eq(@text.FontWeight::new(1).value(), 1)
  assert_eq(@text.FontWeight::new(1000).value(), 1000)
  assert_eq(@text.FontWeight::new(1500).value(), 1000)
  assert_eq(@text.FontWeight::try_new(0), None)
  assert_eq(@text.FontWeight::try_new(-1), None)
  assert_eq(@text.FontWeight::try_new(1001), None)
  assert_eq(@text.FontWeight::try_new(1), Some(@text.FontWeight::new(1)))
  assert_eq(@text.FontWeight::try_new(1000), Some(@text.FontWeight::new(1000)))
  assert_eq(
    hash_of(@text.FontWeight::bold()),
    hash_of(@text.FontWeight::new(700)),
  )

  // FontStyle & TextWrap
  assert_eq(@text.FontStyle::default(), @text.FontStyle::Normal)
  assert_eq(@text.TextWrap::default(), @text.TextWrap::Wrap)
  assert_debug_non_empty(@text.LineHeight::normal())
  assert_debug_non_empty(@text.FontWeight::bold())
  assert_debug_non_empty(@text.FontStyle::Italic)
  assert_debug_non_empty(@text.TextWrap::BreakWord)
}

///|
test "REQ-02: TextStyle and TextMeasureResult NaN-free boundaries, Eq reflexivity, Hash" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  let def = @text.TextStyle::default()
  assert_eq(def.font_family(), "system")
  assert_eq(def.font_size(), 16.0)
  assert_eq(def.line_height(), @text.LineHeight::normal())
  assert_eq(def.font_weight(), @text.FontWeight::normal())
  assert_eq(def.font_style(), @text.FontStyle::Normal)
  assert_false(def.is_italic())
  assert_eq(def.wrap(), @text.TextWrap::Wrap)
  assert_eq(def.max_lines(), None)

  // Sanitization via TextStyle::new and with_*
  let s_nan = @text.TextStyle::new(font_size=nan, max_lines=Some(0))
  let s_pinf = def.with_font_size(pos_inf).with_max_lines(Some(-3))
  let s_ninf = def.with_font_size(neg_inf)
  let s_neg = def.with_font_size(-12.0)
  let s_nz = def.with_font_size(neg_zero)
  let s_zero = def.with_font_size(0.0)

  assert_true(is_pos_zero(s_nan.font_size()))
  assert_true(is_pos_zero(s_nz.font_size()))
  assert_eq(s_nan, s_nan)
  assert_eq(s_nan, s_zero)
  assert_eq(s_pinf, s_zero)
  assert_eq(s_ninf, s_zero)
  assert_eq(s_neg, s_zero)
  assert_eq(s_nz, s_zero)
  assert_eq(s_nan.max_lines(), None)
  assert_eq(s_pinf.max_lines(), None)
  assert_eq(hash_of(s_nan), hash_of(s_zero))
  assert_eq(hash_of(s_nz), hash_of(s_zero))

  // Strict try_with_font_size
  assert_eq(def.try_with_font_size(nan), None)
  assert_eq(def.try_with_font_size(pos_inf), None)
  assert_eq(def.try_with_font_size(neg_inf), None)
  assert_eq(def.try_with_font_size(-0.5), None)
  match def.try_with_font_size(neg_zero) {
    Some(s) => {
      assert_true(is_pos_zero(s.font_size()))
      assert_eq(s, s_zero)
    }
    None => fail("expected Some for -0.0 normalized to +0.0")
  }
  match def.try_with_font_size(20.0) {
    Some(s) => assert_eq(s.font_size(), 20.0)
    None => fail("expected Some for 20.0")
  }

  // All modifiers & Map key stability
  let styled = def
    .with_font_family("Inter")
    .with_font_size(14.0)
    .with_line_height(@text.LineHeight::px(22.0))
    .with_font_weight(@text.FontWeight::bold())
    .with_italic(true)
    .with_wrap(@text.TextWrap::BreakWord)
    .with_max_lines(Some(3))
  assert_eq(styled.font_family(), "Inter")
  assert_eq(styled.font_size(), 14.0)
  assert_eq(styled.line_height(), @text.LineHeight::px(22.0))
  assert_eq(styled.font_weight().value(), 700)
  assert_eq(styled.font_style(), @text.FontStyle::Italic)
  assert_true(styled.is_italic())
  assert_eq(styled.with_italic(false).is_italic(), false)
  assert_eq(styled.with_font_style(@text.FontStyle::Normal).is_italic(), false)
  assert_eq(styled.wrap(), @text.TextWrap::BreakWord)
  assert_eq(styled.max_lines(), Some(3))

  let map : Map[@text.TextStyle, Int] = Map([])
  map.set(styled, 42)
  assert_eq(map.get(styled), Some(42))
  assert_debug_non_empty(styled)

  // TextMeasureResult sanitization
  let res_bad = @text.TextMeasureResult::new(
    size=@geom.Size::new(nan, neg_inf),
    first_baseline=nan,
    last_baseline=-5.0,
    line_count=-7,
    shaped_text_id=@geom.ShapedTextId::none(),
  )
  let res_empty = @text.TextMeasureResult::empty()
  assert_eq(res_bad, res_bad)
  assert_eq(res_bad, res_empty)
  assert_eq(hash_of(res_bad), hash_of(res_empty))
  assert_true(is_pos_zero(res_bad.first_baseline()))
  assert_true(is_pos_zero(res_bad.last_baseline()))
  assert_eq(res_bad.line_count(), 0)
  assert_eq(res_bad.shaped_text_id(), @geom.ShapedTextId::none())
  let id1 = @geom.ShapedTextId::from_u64(99UL)
  assert_eq(res_empty.with_shaped_text_id(id1).shaped_text_id(), id1)
  assert_debug_non_empty(res_bad)

  // TextHitResult clamping
  let hit = @text.TextHitResult::new(-4, @text.TextAffinity::Trailing, -2)
  assert_eq(hit.utf16_offset(), 0)
  assert_eq(hit.affinity(), @text.TextAffinity::Trailing)
  assert_eq(hit.line_index(), 0)
  assert_eq(hit, hit)
  assert_eq(
    hash_of(hit),
    hash_of(@text.TextHitResult::new(0, @text.TextAffinity::Trailing, 0)),
  )
  assert_debug_non_empty(hit)
}

///|
test "REQ-03: pub(open) trait TextMeasurer & TextLayoutQuery via &Trait objects" {
  let custom : CustomProbeMeasurer = { calls: 0, releases: 0, last_released: [] }
  let style = @text.TextStyle::default()
  let r1 = measure_via_trait_obj(
    custom,
    "hello",
    style,
    @style.AvailableSpace::max_content(),
    @style.AvailableSpace::max_content(),
  )
  assert_eq(custom.calls, 1)
  assert_eq(r1.size(), @geom.Size::new(40.0, 20.0))
  assert_eq(r1.line_count(), 1)
  let (caret, sels, hit) = query_via_trait_obj(
    custom,
    r1.shaped_text_id(),
    2,
    1,
    4,
    @geom.Point::new(16.0, 5.0),
  )
  assert_eq(caret, Some(@geom.Rect::new(16.0, 0.0, 1.0, 20.0)))
  assert_eq(sels, [@geom.Rect::new(8.0, 0.0, 24.0, 20.0)])
  assert_eq(hit, Some(@text.TextHitResult::new(2, @text.TextAffinity::Leading, 0)))
  release_via_trait_obj(custom, r1.shaped_text_id())
  assert_eq(custom.releases, 1)
  assert_eq(custom.last_released, [r1.shaped_text_id()])

  // Also dispatch VirtualTextMeasurer through &TextMeasurer and &TextLayoutQuery
  let vm = @text.VirtualTextMeasurer::new()
  let r2 = measure_via_trait_obj(
    vm,
    "A😀",
    style,
    @style.AvailableSpace::max_content(),
    @style.AvailableSpace::max_content(),
  )
  assert_eq(r2.size(), @geom.Size::new(24.0, 20.0))
  let (vc, vs, vh) = query_via_trait_obj(
    vm,
    r2.shaped_text_id(),
    2,
    0,
    2,
    @geom.Point::new(20.0, 10.0),
  )
  assert_eq(vc, Some(@geom.Rect::new(8.0, 0.0, 1.0, 20.0)))
  assert_eq(vs, [@geom.Rect::new(0.0, 0.0, 24.0, 20.0)])
  assert_eq(
    vh,
    Some(@text.TextHitResult::new(3, @text.TextAffinity::Trailing, 0)),
  )
  release_via_trait_obj(vm, r2.shaped_text_id())
  vm.assert_clean()
}

///|
test "REQ-06: VirtualTextMeasurer empty string, ASCII, CJK, newlines, baselines, zero font_size" {
  let vm = @text.VirtualTextMeasurer::new()
  let style = @text.TextStyle::default() // 16px, line_height=20, ascent=14
  let max_c = @style.AvailableSpace::max_content()

  // Empty string
  let r_empty = vm.measure("", style, max_c, max_c)
  assert_eq(r_empty.size(), @geom.Size::zero())
  assert_eq(r_empty.line_count(), 0)
  assert_eq(r_empty.first_baseline(), 0.0)
  assert_eq(r_empty.last_baseline(), 0.0)
  assert_false(r_empty.shaped_text_id().is_none())
  assert_eq(
    vm.caret_rect(r_empty.shaped_text_id(), 0),
    Some(@geom.Rect::new(0.0, 0.0, 1.0, 20.0)),
  )
  assert_eq(
    vm.caret_rect(r_empty.shaped_text_id(), 10),
    Some(@geom.Rect::new(0.0, 0.0, 1.0, 20.0)),
  )
  assert_eq(
    vm.hit_test_point(r_empty.shaped_text_id(), @geom.Point::new(5.0, 5.0)),
    Some(@text.TextHitResult::new(0, @text.TextAffinity::Leading, 0)),
  )
  assert_eq(vm.selection_rects(r_empty.shaped_text_id(), 0, 1), [])
  vm.release(r_empty.shaped_text_id())

  // ASCII + CJK widths (ASCII=8px, CJK=16px)
  let r_mix = vm.measure("ab中文あ한", style, max_c, max_c)
  // 2 ASCII (16) + 4 CJK (64) = 80
  assert_eq(r_mix.size(), @geom.Size::new(80.0, 20.0))
  assert_eq(r_mix.line_count(), 1)
  assert_eq(r_mix.first_baseline(), 14.0)
  assert_eq(r_mix.last_baseline(), 14.0)
  vm.release(r_mix.shaped_text_id())

  // Explicit "\n" produces 2 lines
  let r_nl = vm.measure("\n", style, max_c, max_c)
  assert_eq(r_nl.size(), @geom.Size::new(0.0, 40.0))
  assert_eq(r_nl.line_count(), 2)
  assert_eq(r_nl.first_baseline(), 14.0)
  assert_eq(r_nl.last_baseline(), 34.0)
  assert_eq(
    vm.caret_rect(r_nl.shaped_text_id(), 0),
    Some(@geom.Rect::new(0.0, 0.0, 1.0, 20.0)),
  )
  assert_eq(
    vm.caret_rect(r_nl.shaped_text_id(), 1),
    Some(@geom.Rect::new(0.0, 20.0, 1.0, 20.0)),
  )
  vm.release(r_nl.shaped_text_id())

  // Explicit "\r\n" treated as indivisible hard newline (2 UTF-16 units)
  let r_crlf = vm.measure("A\r\nB", style, max_c, max_c)
  assert_eq(r_crlf.size(), @geom.Size::new(8.0, 40.0))
  assert_eq(r_crlf.line_count(), 2)
  // Offset 2 falls inside \r\n (1..3) -> snaps down to 1 (end of line 0)
  assert_eq(
    vm.caret_rect(r_crlf.shaped_text_id(), 1),
    Some(@geom.Rect::new(8.0, 0.0, 1.0, 20.0)),
  )
  assert_eq(
    vm.caret_rect(r_crlf.shaped_text_id(), 2),
    Some(@geom.Rect::new(8.0, 0.0, 1.0, 20.0)),
  )
  assert_eq(
    vm.caret_rect(r_crlf.shaped_text_id(), 3),
    Some(@geom.Rect::new(0.0, 20.0, 1.0, 20.0)),
  )
  assert_eq(vm.selection_rects(r_crlf.shaped_text_id(), 0, 4), [
    @geom.Rect::new(0.0, 0.0, 8.0, 20.0),
    @geom.Rect::new(0.0, 20.0, 8.0, 20.0),
  ])
  vm.release(r_crlf.shaped_text_id())

  // Standalone \r is zero-width and never panics
  let r_cr = vm.measure("A\rB", style, max_c, max_c)
  assert_eq(r_cr.size(), @geom.Size::new(16.0, 20.0))
  assert_eq(r_cr.line_count(), 1)
  vm.release(r_cr.shaped_text_id())

  // Zero font_size and zero line_height produce finite, NaN-free geometry
  let zero_style = style
    .with_font_size(0.0)
    .with_line_height(@text.LineHeight::px(0.0))
  let r_zero = vm.measure("A😀\nB", zero_style, max_c, max_c)
  assert_eq(r_zero.size(), @geom.Size::zero())
  assert_eq(r_zero.line_count(), 2)
  assert_eq(r_zero.first_baseline(), 0.0)
  assert_eq(r_zero.last_baseline(), 0.0)
  match vm.caret_rect(r_zero.shaped_text_id(), 2) {
    Some(rect) => assert_rect_finite(rect)
    None => fail("expected Some caret_rect for zero-font text")
  }
  for rect in vm.selection_rects(r_zero.shaped_text_id(), 0, 5) {
    assert_rect_finite(rect)
  }
  match
    vm.hit_test_point(r_zero.shaped_text_id(), @geom.Point::new(10.0, 10.0)) {
    Some(h) => assert_true(h.utf16_offset() >= 0)
    None => fail("expected Some hit_test_point for zero-font text")
  }
  vm.release(r_zero.shaped_text_id())
  vm.assert_clean()
}

///|
test "REQ-06: VirtualTextMeasurer Definite/MinContent/MaxContent, TextWrap, max_lines, wrap_tol" {
  let vm = @text.VirtualTextMeasurer::new()
  let style = @text.TextStyle::default() // ASCII 8px, CJK/Emoji 16px, line_h 20px
  let max_c = @style.AvailableSpace::max_content()
  let min_c = @style.AvailableSpace::min_content()

  // MaxContent vs MinContent vs Definite on "hello world"
  let r_max = vm.measure("hello world", style, max_c, max_c)
  assert_eq(r_max.size(), @geom.Size::new(88.0, 20.0))
  assert_eq(r_max.line_count(), 1)

  let r_min = vm.measure("hello world", style, min_c, max_c)
  assert_eq(r_min.size(), @geom.Size::new(40.0, 40.0))
  assert_eq(r_min.line_count(), 2)

  // Definite(50.0) wraps into "hello" (40) + "world" (40)
  let r_def = vm.measure(
    "hello world",
    style,
    @style.AvailableSpace::definite(50.0),
    max_c,
  )
  assert_eq(r_def.size(), @geom.Size::new(40.0, 40.0))
  assert_eq(r_def.line_count(), 2)

  // wrap_tol: 88.0 - 5e-7 does NOT spuriously wrap, whereas 88.0 - 1e-3 DOES wrap
  let r_tol_keep = vm.measure(
    "hello world",
    style,
    @style.AvailableSpace::definite(88.0 - 5.0e-7),
    max_c,
  )
  assert_eq(r_tol_keep.line_count(), 1)
  assert_eq(r_tol_keep.size(), @geom.Size::new(88.0, 20.0))

  let r_tol_wrap = vm.measure(
    "hello world",
    style,
    @style.AvailableSpace::definite(88.0 - 1.0e-3),
    max_c,
  )
  assert_eq(r_tol_wrap.line_count(), 2)
  assert_eq(r_tol_wrap.size(), @geom.Size::new(40.0, 40.0))

  // NoWrap ignores Definite and MinContent
  let nowrap = style.with_wrap(@text.TextWrap::NoWrap)
  let r_nw_def = vm.measure(
    "hello world",
    nowrap,
    @style.AvailableSpace::definite(20.0),
    max_c,
  )
  assert_eq(r_nw_def.size(), @geom.Size::new(88.0, 20.0))
  assert_eq(r_nw_def.line_count(), 1)

  let r_nw_min = vm.measure("hello world", nowrap, min_c, max_c)
  assert_eq(r_nw_min.size(), @geom.Size::new(88.0, 20.0))
  assert_eq(r_nw_min.line_count(), 1)

  // BreakWord splits by individual cluster in MinContent and Definite
  let bw = style.with_wrap(@text.TextWrap::BreakWord)
  let r_bw_min = vm.measure("ab cd", bw, min_c, max_c)
  assert_eq(r_bw_min.size(), @geom.Size::new(8.0, 80.0))
  assert_eq(r_bw_min.line_count(), 4)

  // Overwide single word emergency break in Wrap mode ("abcdefghij" at 32px -> 4+4+2 = 3 lines)
  let r_emerg = vm.measure(
    "abcdefghij",
    style,
    @style.AvailableSpace::definite(32.0),
    max_c,
  )
  assert_eq(r_emerg.size(), @geom.Size::new(32.0, 60.0))
  assert_eq(r_emerg.line_count(), 3)

  // CJK MinContent breaks per CJK character
  let r_cjk_min = vm.measure("你好世界", style, min_c, max_c)
  assert_eq(r_cjk_min.size(), @geom.Size::new(16.0, 80.0))
  assert_eq(r_cjk_min.line_count(), 4)

  // max_lines truncates lines, height, and last_baseline
  let capped = style.with_max_lines(Some(2))
  let r_cap = vm.measure("a\nb\nc\nd", capped, max_c, max_c)
  assert_eq(r_cap.size(), @geom.Size::new(8.0, 40.0))
  assert_eq(r_cap.line_count(), 2)
  assert_eq(r_cap.first_baseline(), 14.0)
  assert_eq(r_cap.last_baseline(), 34.0)

  for id in [
    r_max.shaped_text_id(),
    r_min.shaped_text_id(),
    r_def.shaped_text_id(),
    r_tol_keep.shaped_text_id(),
    r_tol_wrap.shaped_text_id(),
    r_nw_def.shaped_text_id(),
    r_nw_min.shaped_text_id(),
    r_bw_min.shaped_text_id(),
    r_emerg.shaped_text_id(),
    r_cjk_min.shaped_text_id(),
    r_cap.shaped_text_id(),
  ] {
    vm.release(id)
  }
  vm.assert_clean()
}

///|
test "REQ-06: UTF-16 surrogate pair (Emoji) never split in wrap, caret, selection, or hit-test" {
  let vm = @text.VirtualTextMeasurer::new()
  let style = @text.TextStyle::default() // ASCII=8px, CJK=16px, Emoji=16px, line_h=20px
  let max_c = @style.AvailableSpace::max_content()

  // 1. Single-line mixed ASCII + CJK + multiple Emojis:
  // "A中😀B🚀" -> UTF-16 offsets:
  //   A: 0..1 (x=0..8)
  //   中: 1..2 (x=8..24)
  //   😀: 2..4 (x=24..40)  <-- internal surrogate offset = 3
  //   B: 4..5 (x=40..48)
  //   🚀: 5..7 (x=48..64)  <-- internal surrogate offset = 6
  let text = "A中😀B🚀"
  assert_eq(text.length(), 7)
  let r = vm.measure(text, style, max_c, max_c)
  let id = r.shaped_text_id()
  assert_eq(r.size(), @geom.Size::new(64.0, 20.0))
  assert_eq(r.line_count(), 1)

  // caret_rect at every offset including internal surrogate offsets 3 and 6
  assert_eq(vm.caret_rect(id, -5), Some(@geom.Rect::new(0.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(id, 0), Some(@geom.Rect::new(0.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(id, 1), Some(@geom.Rect::new(8.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(id, 2), Some(@geom.Rect::new(24.0, 0.0, 1.0, 20.0)))
  // Internal surrogate offset 3 MUST snap to 2 (x=24.0), never split 😀
  assert_eq(vm.caret_rect(id, 3), Some(@geom.Rect::new(24.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(id, 4), Some(@geom.Rect::new(40.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(id, 5), Some(@geom.Rect::new(48.0, 0.0, 1.0, 20.0)))
  // Internal surrogate offset 6 MUST snap to 5 (x=48.0), never split 🚀
  assert_eq(vm.caret_rect(id, 6), Some(@geom.Rect::new(48.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(id, 7), Some(@geom.Rect::new(64.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(id, 99), Some(@geom.Rect::new(64.0, 0.0, 1.0, 20.0)))

  // selection_rects: half-surrogate ranges MUST expand outward to full Emoji cluster
  // [2, 3) -> [2, 4) (x=24, w=16)
  assert_eq(vm.selection_rects(id, 2, 3), [@geom.Rect::new(24.0, 0.0, 16.0, 20.0)])
  // [3, 4) -> [2, 4) (x=24, w=16)
  assert_eq(vm.selection_rects(id, 3, 4), [@geom.Rect::new(24.0, 0.0, 16.0, 20.0)])
  // Reversed [3, 2) -> [2, 4) (x=24, w=16)
  assert_eq(vm.selection_rects(id, 3, 2), [@geom.Rect::new(24.0, 0.0, 16.0, 20.0)])
  // Equal [3, 3) -> []
  assert_eq(vm.selection_rects(id, 3, 3), [])
  // [3, 6) spans middle of 😀 to middle of 🚀 -> expands to [2, 7) (x=24..64, w=40)
  assert_eq(vm.selection_rects(id, 3, 6), [@geom.Rect::new(24.0, 0.0, 40.0, 20.0)])
  // Reversed [6, 3) -> same [2, 7)
  assert_eq(vm.selection_rects(id, 6, 3), [@geom.Rect::new(24.0, 0.0, 40.0, 20.0)])

  // hit_test_point: sweep across the entire line in 1px steps -> NEVER returns 3 or 6
  for step = -4; step <= 72; step = step + 1 {
    let x = step.to_double()
    match vm.hit_test_point(id, @geom.Point::new(x, 10.0)) {
      Some(hit) => {
        assert_true(hit.utf16_offset() != 3)
        assert_true(hit.utf16_offset() != 6)
        assert_eq(hit.line_index(), 0)
      }
      None => fail("expected Some hit result")
    }
  }
  // Exact left/right half check on 😀 (x=24..40, midpoint=32)
  assert_eq(
    vm.hit_test_point(id, @geom.Point::new(31.5, 10.0)),
    Some(@text.TextHitResult::new(2, @text.TextAffinity::Leading, 0)),
  )
  assert_eq(
    vm.hit_test_point(id, @geom.Point::new(32.0, 10.0)),
    Some(@text.TextHitResult::new(4, @text.TextAffinity::Trailing, 0)),
  )
  // Exact left/right half check on 🚀 (x=48..64, midpoint=56)
  assert_eq(
    vm.hit_test_point(id, @geom.Point::new(55.9, 10.0)),
    Some(@text.TextHitResult::new(5, @text.TextAffinity::Leading, 0)),
  )
  assert_eq(
    vm.hit_test_point(id, @geom.Point::new(56.0, 10.0)),
    Some(@text.TextHitResult::new(7, @text.TextAffinity::Trailing, 0)),
  )
  vm.release(id)

  // 2. Ultra-narrow width (< single Emoji 16px) and zero width:
  // "😀🎉🚀" (UTF-16 length 6) at Definite(10.0) and Definite(0.0) -> 3 intact lines
  for narrow_w in [10.0, 0.0] {
    let rn = vm.measure(
      "😀🎉🚀",
      style,
      @style.AvailableSpace::definite(narrow_w),
      max_c,
    )
    let nid = rn.shaped_text_id()
    assert_eq(rn.size(), @geom.Size::new(16.0, 60.0))
    assert_eq(rn.line_count(), 3)
    // Caret across 3 directly-continued Emoji lines (internal offsets 1, 3, 5 snap to 0, 2, 4)
    assert_eq(vm.caret_rect(nid, 0), Some(@geom.Rect::new(0.0, 0.0, 1.0, 20.0)))
    assert_eq(vm.caret_rect(nid, 1), Some(@geom.Rect::new(0.0, 0.0, 1.0, 20.0)))
    assert_eq(vm.caret_rect(nid, 2), Some(@geom.Rect::new(0.0, 20.0, 1.0, 20.0)))
    assert_eq(vm.caret_rect(nid, 3), Some(@geom.Rect::new(0.0, 20.0, 1.0, 20.0)))
    assert_eq(vm.caret_rect(nid, 4), Some(@geom.Rect::new(0.0, 40.0, 1.0, 20.0)))
    assert_eq(vm.caret_rect(nid, 5), Some(@geom.Rect::new(0.0, 40.0, 1.0, 20.0)))
    assert_eq(vm.caret_rect(nid, 6), Some(@geom.Rect::new(16.0, 40.0, 1.0, 20.0)))
    // Multi-line selection from internal offset 1 (middle of 😀) to 5 (middle of 🚀)
    // expands to [0, 6) across all 3 lines, each full width 16.0!
    assert_eq(vm.selection_rects(nid, 1, 5), [
      @geom.Rect::new(0.0, 0.0, 16.0, 20.0),
      @geom.Rect::new(0.0, 20.0, 16.0, 20.0),
      @geom.Rect::new(0.0, 40.0, 16.0, 20.0),
    ])
    // Reverse multi-line selection
    assert_eq(vm.selection_rects(nid, 5, 1), [
      @geom.Rect::new(0.0, 0.0, 16.0, 20.0),
      @geom.Rect::new(0.0, 20.0, 16.0, 20.0),
      @geom.Rect::new(0.0, 40.0, 16.0, 20.0),
    ])
    // Hit test each row's left & right halves + extreme y clamping
    assert_eq(
      vm.hit_test_point(nid, @geom.Point::new(4.0, 25.0)),
      Some(@text.TextHitResult::new(2, @text.TextAffinity::Leading, 1)),
    )
    assert_eq(
      vm.hit_test_point(nid, @geom.Point::new(12.0, 25.0)),
      Some(@text.TextHitResult::new(4, @text.TextAffinity::Trailing, 1)),
    )
    assert_eq(
      vm.hit_test_point(nid, @geom.Point::new(100.0, 1.0e20)),
      Some(@text.TextHitResult::new(6, @text.TextAffinity::Trailing, 2)),
    )
    assert_eq(
      vm.hit_test_point(nid, @geom.Point::new(-10.0, -50.0)),
      Some(@text.TextHitResult::new(0, @text.TextAffinity::Leading, 0)),
    )
    vm.release(nid)
  }

  // 3. Multi-line selection across empty lines "\n\n"
  let r_empties = vm.measure("\n\n", style, max_c, max_c)
  assert_eq(r_empties.line_count(), 3)
  let empty_sels = vm.selection_rects(r_empties.shaped_text_id(), 0, 2)
  assert_eq(empty_sels.length(), 2)
  assert_false(empty_sels[0].is_empty())
  assert_false(empty_sels[1].is_empty())
  assert_eq(empty_sels[0].y(), 0.0)
  assert_eq(empty_sels[1].y(), 20.0)
  vm.release(r_empties.shaped_text_id())

  // 4. Soft-wrapped multi-line ASCII + Emoji with dropped spaces & BreakWord:
  // "hello   😀world" at Definite(50.0)
  // Line 0: "hello" (0..5, w=40, y=0)
  // Soft-wrap drops spaces 5..8
  // Line 1: "😀world" -> 😀 (8..10, w=16) + "world" (10..15, w=40) = 56 > 50!
  //   So Line 1: "😀" (8..10, w=16, y=20)
  //   Line 2: "world" (10..15, w=40, y=40)
  let r_soft = vm.measure(
    "hello   😀world",
    style,
    @style.AvailableSpace::definite(50.0),
    max_c,
  )
  let sid = r_soft.shaped_text_id()
  assert_eq(r_soft.line_count(), 3)
  assert_eq(r_soft.size(), @geom.Size::new(40.0, 60.0))
  // Caret at gap offset 6 -> end of line 0; offset 8 & 9 (middle of 😀) -> start of line 1
  assert_eq(vm.caret_rect(sid, 6), Some(@geom.Rect::new(40.0, 0.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(sid, 8), Some(@geom.Rect::new(0.0, 20.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(sid, 9), Some(@geom.Rect::new(0.0, 20.0, 1.0, 20.0)))
  assert_eq(vm.caret_rect(sid, 10), Some(@geom.Rect::new(0.0, 40.0, 1.0, 20.0)))
  // Multi-line selection across all 3 soft-wrapped lines starting at 2, ending at 9 (middle of 😀 -> expands to 10)
  assert_eq(vm.selection_rects(sid, 2, 9), [
    @geom.Rect::new(16.0, 0.0, 24.0, 20.0),
    @geom.Rect::new(0.0, 20.0, 16.0, 20.0),
  ])
  vm.release(sid)

  // 5. BreakWord with Emoji at Definite(0.0) & max_lines query safety & extreme font_size overflow safety
  let bw_emoji = vm.measure(
    "A😀B",
    style.with_wrap(@text.TextWrap::BreakWord),
    @style.AvailableSpace::definite(0.0),
    max_c,
  )
  assert_eq(bw_emoji.line_count(), 3)
  assert_eq(bw_emoji.size(), @geom.Size::new(16.0, 60.0))
  vm.release(bw_emoji.shaped_text_id())

  let r_trunc = vm.measure("A\nB\nC", style.with_max_lines(Some(1)), max_c, max_c)
  assert_eq(r_trunc.line_count(), 1)
  assert_eq(
    vm.caret_rect(r_trunc.shaped_text_id(), 5),
    Some(@geom.Rect::new(8.0, 0.0, 1.0, 20.0)),
  )
  assert_eq(vm.selection_rects(r_trunc.shaped_text_id(), 0, 5), [
    @geom.Rect::new(0.0, 0.0, 8.0, 20.0),
  ])
  vm.release(r_trunc.shaped_text_id())

  let r_huge = vm.measure(
    "😀😀",
    style.with_font_size(1.0e308),
    max_c,
    max_c,
  )
  assert_false(r_huge.size().width().is_nan() || r_huge.size().width().is_inf())
  assert_false(r_huge.size().height().is_nan() || r_huge.size().height().is_inf())
  assert_false(r_huge.first_baseline().is_nan() || r_huge.first_baseline().is_inf())
  assert_false(r_huge.last_baseline().is_nan() || r_huge.last_baseline().is_inf())
  vm.release(r_huge.shaped_text_id())

  vm.assert_clean()
}

///|
test "REQ-07: VirtualTextMeasurer diagnostics, active lifecycle, and invalid release detection" {
  let style = @text.TextStyle::default()
  let max_c = @style.AvailableSpace::max_content()

  // 1. Clean lifecycle & leak detection
  let vm1 = @text.VirtualTextMeasurer::new()
  assert_eq(vm1.measure_calls(), 0)
  assert_eq(vm1.release_calls(), 0)
  assert_eq(vm1.active_shaped_count(), 0)
  assert_eq(vm1.invalid_release_calls(), 0)
  vm1.assert_clean()

  let r1 = vm1.measure("one", style, max_c, max_c)
  let r2 = vm1.measure("two", style, max_c, max_c)
  assert_true(r1.shaped_text_id() != r2.shaped_text_id())
  assert_eq(vm1.measure_calls(), 2)
  assert_eq(vm1.active_shaped_count(), 2)
  assert_true(vm1.is_active(r1.shaped_text_id()))
  assert_true(vm1.is_active(r2.shaped_text_id()))
  assert_false(vm1.is_active(@geom.ShapedTextId::none()))

  // assert_no_invalid_releases passes while handles are active, but assert_clean reports leak
  vm1.assert_no_invalid_releases()
  let mut caught_leak = 0
  try vm1.assert_clean() catch {
    @text.TextMeasurerError::LeakedShapedTexts(n) => caught_leak = n
    _ => fail("expected LeakedShapedTexts")
  }
  assert_eq(caught_leak, 2)

  // Release both -> queries on released IDs return None/[], assert_clean passes
  vm1.release(r1.shaped_text_id())
  assert_false(vm1.is_active(r1.shaped_text_id()))
  assert_eq(vm1.caret_rect(r1.shaped_text_id(), 0), None)
  assert_eq(vm1.selection_rects(r1.shaped_text_id(), 0, 1), [])
  assert_eq(
    vm1.hit_test_point(r1.shaped_text_id(), @geom.Point::zero()),
    None,
  )
  // Queries on none() and unknown ID also return None/[]
  assert_eq(vm1.caret_rect(@geom.ShapedTextId::none(), 0), None)
  assert_eq(vm1.selection_rects(@geom.ShapedTextId::none(), 0, 1), [])
  assert_eq(
    vm1.hit_test_point(@geom.ShapedTextId::none(), @geom.Point::zero()),
    None,
  )
  let bogus = @geom.ShapedTextId::from_u64(9999UL)
  assert_eq(vm1.caret_rect(bogus, 0), None)
  assert_eq(vm1.selection_rects(bogus, 0, 1), [])
  assert_eq(vm1.hit_test_point(bogus, @geom.Point::zero()), None)

  vm1.release(r2.shaped_text_id())
  assert_eq(vm1.release_calls(), 2)
  assert_eq(vm1.active_shaped_count(), 0)
  vm1.assert_clean()

  // 2. Negative control: double release
  let vm_dup = @text.VirtualTextMeasurer::new()
  let rd = vm_dup.measure("dup", style, max_c, max_c)
  vm_dup.release(rd.shaped_text_id())
  vm_dup.release(rd.shaped_text_id())
  assert_eq(vm_dup.release_calls(), 1)
  assert_eq(vm_dup.double_release_calls(), 1)
  assert_eq(vm_dup.unknown_release_calls(), 0)
  assert_eq(vm_dup.none_release_calls(), 0)
  assert_eq(vm_dup.invalid_release_calls(), 1)
  let mut dup_id = @geom.ShapedTextId::none()
  try vm_dup.assert_no_invalid_releases() catch {
    @text.TextMeasurerError::DoubleRelease(id) => dup_id = id
    _ => fail("expected DoubleRelease")
  }
  assert_eq(dup_id, rd.shaped_text_id())

  // 3. Negative control: unknown ID release
  let vm_unk = @text.VirtualTextMeasurer::new()
  let unk = @geom.ShapedTextId::from_u64(777UL)
  vm_unk.release(unk)
  assert_eq(vm_unk.unknown_release_calls(), 1)
  assert_eq(vm_unk.invalid_release_calls(), 1)
  let mut unk_id = @geom.ShapedTextId::none()
  try vm_unk.assert_no_invalid_releases() catch {
    @text.TextMeasurerError::UnknownShapedTextId(id) => unk_id = id
    _ => fail("expected UnknownShapedTextId")
  }
  assert_eq(unk_id, unk)

  // 4. Negative control: ShapedTextId::none() release
  let vm_none = @text.VirtualTextMeasurer::new()
  vm_none.release(@geom.ShapedTextId::none())
  assert_eq(vm_none.none_release_calls(), 1)
  assert_eq(vm_none.invalid_release_calls(), 1)
  let mut caught_none = false
  try vm_none.assert_no_invalid_releases() catch {
    @text.TextMeasurerError::NoneShapedTextId => caught_none = true
    _ => fail("expected NoneShapedTextId")
  }
  assert_true(caught_none)

  // 5. Multiple combined invalid releases -> InvalidReleases(3)
  let vm_multi = @text.VirtualTextMeasurer::new()
  let rm = vm_multi.measure("m", style, max_c, max_c)
  vm_multi.release(rm.shaped_text_id())
  vm_multi.release(rm.shaped_text_id()) // double
  vm_multi.release(unk) // unknown
  vm_multi.release(@geom.ShapedTextId::none()) // none
  assert_eq(vm_multi.double_release_calls(), 1)
  assert_eq(vm_multi.unknown_release_calls(), 1)
  assert_eq(vm_multi.none_release_calls(), 1)
  assert_eq(vm_multi.invalid_release_calls(), 3)
  let mut multi_count = 0
  try vm_multi.assert_clean() catch {
    @text.TextMeasurerError::InvalidReleases(n) => multi_count = n
    _ => fail("expected InvalidReleases(3)")
  }
  assert_eq(multi_count, 3)

  // 6. strict_abort=true still succeeds on completely valid release sequence
  let vm_strict = @text.VirtualTextMeasurer::new(strict_abort=true)
  let rs = vm_strict.measure("ok", style, max_c, max_c)
  vm_strict.release(rs.shaped_text_id())
  vm_strict.assert_clean()
}

///|
test "monotonic virtual IDs distinguish long-retired, active and never-issued handles after churn" {
  let m = @text.VirtualTextMeasurer::new()
  let space = @style.AvailableSpace::max_content()
  let issue = fn() {
    m.measure("", @text.TextStyle::default(), space, space).shaped_text_id()
  }
  let old = issue()
  let kept = issue()
  m.release(old)
  for _i = 0; _i < 10000; _i = _i + 1 {
    m.release(issue())
  }
  assert_eq(m.active_shaped_count(), 1)
  assert_true(m.is_active(kept))
  m.release(kept)
  m.assert_clean()
  m.release(old)
  m.release(@geom.ShapedTextId::from_u64(10003UL))
  assert_eq(m.double_release_calls(), 1)
  assert_eq(m.unknown_release_calls(), 1)
}
