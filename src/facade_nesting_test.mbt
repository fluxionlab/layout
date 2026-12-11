///|
/// Black-box facade and 4+ layer `Flex <-> Grid <-> Block <-> Text` nesting
/// tests (`REQ-02`, `REQ-03`, `REQ-05`).
///
/// Strictly imports only `@layout` and `@delta` (zero direct subpackage imports).

///|
fn assert_near(
  actual : Double,
  expected : Double,
  eps~ : Double = 1.0e-6,
) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  assert_true(diff <= eps)
}

///|
/// Recording `TextMeasurer` + `TextLayoutQuery` adapter wrapping
/// `@layout.VirtualTextMeasurer` to verify zero duplicate `(text, constraint)`
/// shaping calls during multi-pass nested layout negotiation (`N-04`).
priv struct RecordingMeasurer {
  inner : @layout.VirtualTextMeasurer
  seen : Map[String, Int32]
  mut duplicate_calls : Int32
}

///|
fn RecordingMeasurer::new() -> RecordingMeasurer {
  {
    inner: @layout.VirtualTextMeasurer::new(strict_abort=true),
    seen: Map([]),
    duplicate_calls: 0,
  }
}

///|
fn avail_key(space : @layout.AvailableSpace) -> String {
  match space {
    @layout.AvailableSpace::MinContent => "min"
    @layout.AvailableSpace::MaxContent => "max"
    @layout.AvailableSpace::Definite(v) => "def:\{v}"
  }
}

///|
impl @layout.TextMeasurer for RecordingMeasurer with fn measure(
  self,
  text,
  style,
  avail_w,
  avail_h,
) {
  let key = "\{text}|\{style.font_size()}|\{avail_key(avail_w)}|\{avail_key(avail_h)}"
  match self.seen.get(key) {
    Some(c) => {
      self.seen.set(key, c + 1)
      self.duplicate_calls = self.duplicate_calls + 1
    }
    None => self.seen.set(key, 1)
  }
  self.inner.measure(text, style, avail_w, avail_h)
}

///|
impl @layout.TextMeasurer for RecordingMeasurer with fn release(self, id) {
  self.inner.release(id)
}

///|
impl @layout.TextLayoutQuery for RecordingMeasurer with fn caret_rect(
  self,
  id,
  offset,
) {
  self.inner.caret_rect(id, offset)
}

///|
impl @layout.TextLayoutQuery for RecordingMeasurer with fn selection_rects(
  self,
  id,
  start,
  end,
) {
  self.inner.selection_rects(id, start, end)
}

///|
impl @layout.TextLayoutQuery for RecordingMeasurer with fn hit_test_point(
  self,
  id,
  point,
) {
  self.inner.hit_test_point(id, point)
}

///|
test "facade: LayoutEngine API, reactive bindings, wire encoding, and UTF-16 query safety" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let engine = @layout.LayoutEngine::new(rt, wire_initial_capacity=2048)
  let measurer = @layout.VirtualTextMeasurer::new(strict_abort=true)

  assert_eq(engine.node_count(), 0)
  assert_true(engine.diagnostics().is_clean())

  let root = engine.create_node(
    style=@layout.flex_column()
      .with_size(@layout.px(320.0), @layout.px(200.0))
      .with_padding(@layout.edges_uniform(8.0)),
    user_tag=100UL,
    owner=scope,
  )
  let a = engine.create_node(
    style=@layout.block_style().with_height(@layout.px(30.0)),
    user_tag=101UL,
    owner=scope,
  )
  let b = engine.create_text_node(
    "Hello",
    text_style=@layout.TextStyle::new(font_size=16.0),
    user_tag=102UL,
    owner=scope,
  )
  let c = engine.create_node(
    style=@layout.block_style().with_height(@layout.px(20.0)),
    user_tag=103UL,
    owner=scope,
  )

  // Topology operations
  assert_true(engine.append_child(root, a))
  assert_true(engine.insert_child_at(root, 1, b))
  assert_true(engine.append_child(root, c))
  assert_eq(engine.child_count(root), 3)
  assert_eq(engine.first_child(root), Some(a))
  assert_eq(engine.last_child(root), Some(c))
  assert_eq(engine.prev_sibling(b), Some(a))
  assert_eq(engine.next_sibling(b), Some(c))
  assert_eq(engine.child_at(root, 1), Some(b))
  assert_eq(engine.parent(b), Some(root))
  assert_eq(engine.children(root), [a, b, c])

  let visited_children : Array[@layout.LayoutNodeId] = []
  engine.for_each_child(root, fn(id) { visited_children.push(id) })
  assert_eq(visited_children, [a, b, c])

  assert_true(engine.remove_child(root, c))
  assert_true(engine.replace_child(root, a, c))
  assert_eq(engine.children(root), [c, b])
  assert_true(engine.set_children(root, [a, b]))
  assert_true(engine.remove_node(c))
  assert_false(engine.is_alive(c))

  // Metadata, style, and text accessors
  assert_eq(engine.user_tag(root), Some(100UL))
  assert_true(engine.set_user_tag(root, 200UL))
  assert_eq(engine.user_tag(root), Some(200UL))
  assert_true(engine.is_text_node(b))
  assert_eq(engine.text(b), Some("Hello"))
  assert_true(engine.text_style(b) is Some(_))

  // Uncommitted / dead / non-text UTF-16 query safety
  assert_true(engine.caret_rect(b, 0, measurer) is None)
  assert_eq(engine.selection_rects(b, 0, 2, measurer), [])
  assert_true(engine.hit_test_point(b, @layout.Point::zero(), measurer) is None)
  assert_true(engine.caret_rect(c, 0, measurer) is None)

  // Reactive style, text, and children bindings
  let pad_atom = scope.with_scope(() => @delta.atom(rt, 10.0))
  let label_atom = scope.with_scope(() => @delta.atom(rt, "World"))
  let child_list = scope.with_scope(() => @delta.rx_list(rt, [a, b]))

  assert_true(
    engine.bind_style(root, fn() {
      @layout.flex_column()
      .with_size(@layout.px(320.0), @layout.px(200.0))
      .with_padding(@layout.edges_uniform(pad_atom.get()))
    }),
  )
  assert_true(engine.has_style_binding(root))
  assert_true(
    engine.bind_text(b, fn() {
      (label_atom.get(), @layout.TextStyle::new(font_size=16.0))
    }),
  )
  assert_true(engine.has_text_binding(b))
  assert_true(engine.bind_children(root, child_list))
  assert_true(engine.has_children_binding(root))
  assert_true(engine.is_dirty(root))

  // compute_wire + decode_patches + steady-state zero WireEncoder reallocation
  let (res1, bytes1) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(320.0),
    @layout.AvailableSpace::definite(200.0),
    measurer,
  )
  assert_eq(res1.patches.length(), 3)
  let decoded1 = @layout.decode_patches(bytes1)
  assert_eq(decoded1, res1.patches)
  let hdr1 = @layout.decode_header(bytes1)
  assert_eq(hdr1.upsert_count(), 3)
  assert_eq(hdr1.remove_count(), 0)
  let reallocs_after_first = engine.wire_encoder_reallocation_count()

  // Non-text container returns None/[] safely even after commit
  assert_true(engine.caret_rect(root, 0, measurer) is None)
  assert_eq(engine.selection_rects(root, 0, 1, measurer), [])
  assert_true(
    engine.hit_test_point(root, @layout.Point::zero(), measurer) is None,
  )
  // Committed text leaf responds to UTF-16 queries
  assert_true(engine.caret_rect(b, 2, measurer) is Some(_))

  // compute_wire_view + encode_patches_view/bytes reuse WireEncoder with 0 reallocs
  label_atom.set("Updated")
  let (res2, view2) = engine.compute_wire_view(
    root,
    @layout.AvailableSpace::definite(320.0),
    @layout.AvailableSpace::definite(200.0),
    measurer,
  )
  let decoded2 = @layout.decode_patches_array_view(view2)
  assert_eq(decoded2, res2.patches)
  let direct_bytes = engine.encode_patches_bytes(res2.patches)
  assert_eq(@layout.decode_patches(direct_bytes), res2.patches)
  let direct_view = engine.encode_patches_view(res2.patches)
  assert_eq(@layout.decode_patches_array_view(direct_view), res2.patches)
  assert_eq(engine.wire_encoder_reallocation_count(), reallocs_after_first)

  // Custom solver dispatch via compute_with_solver
  let res3 = engine.compute_with_solver(
    root,
    @layout.AvailableSpace::definite(320.0),
    @layout.AvailableSpace::definite(200.0),
    @layout.UnifiedSolver::new(),
    measurer,
  )
  assert_eq(res3.stats.visited_nodes, 0)

  // Unbind + clear_text + drain_retired_shaped_texts
  assert_true(engine.unbind_style(root))
  assert_false(engine.has_style_binding(root))
  assert_true(engine.unbind_text(b))
  assert_false(engine.has_text_binding(b))
  assert_true(engine.unbind_children(root))
  assert_false(engine.has_children_binding(root))
  assert_true(engine.clear_text(b))
  let retired = engine.drain_retired_shaped_texts()
  for id in retired {
    measurer.release(id)
  }

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_eq(measurer.active_shaped_count(), 0)
  measurer.assert_clean()
}

///|
test "req-05: 4+ layer Flex<->Grid<->Block<->Text workbench, zero duplicate shaping, UTF-16 surrogates, and full retirement" {
  let rt = @delta.Runtime::new()
  let root_scope = rt.create_scope()
  let card1_scope = root_scope.with_scope(() => rt.create_scope())
  let engine = @layout.LayoutEngine::new(rt, wire_initial_capacity=8192)
  let measurer = RecordingMeasurer::new()

  let sidebar_text_atom = root_scope.with_scope(() => {
    @delta.atom(rt, "导航 🧭")
  })

  // Layer 1: Responsive Grid workbench skeleton (824x600, pad 8 -> inner 808x584, gap 8)
  // Cols: [200px, 1fr(600px)], Rows: [48px, 1fr(528px)]
  let workbench = engine.create_node(
    style=@layout.grid_style(
        columns=[@layout.track_px(200.0), @layout.fr(1.0)],
        rows=[@layout.track_px(48.0), @layout.fr(1.0)],
      )
      .with_size(@layout.px(824.0), @layout.px(600.0))
      .with_padding(@layout.edges_uniform(8.0))
      .with_gap(@layout.lp_px(8.0), @layout.lp_px(8.0)),
    user_tag=1UL,
    owner=root_scope,
  )

  // Layer 2A: Top Baseline Flex toolbar spanning columns 1..3
  let toolbar = engine.create_node(
    style=@layout.flex_row()
      .with_grid_placement(
        @layout.GridPlacement::new(
          row_start=@layout.GridLine::index(1),
          row_end=@layout.GridLine::index(2),
          column_start=@layout.GridLine::index(1),
          column_end=@layout.GridLine::index(3),
        ),
      )
      .with_align_items(@layout.AlignItems::Baseline)
      .with_padding(@layout.edges_xy(12.0, 4.0))
      .with_column_gap(@layout.lp_px(12.0)),
    user_tag=2UL,
    owner=root_scope,
  )
  let toolbar_title = engine.create_text_node(
    "工作台 🚀",
    text_style=@layout.TextStyle::new(font_size=24.0),
    user_tag=3UL,
    owner=root_scope,
  )
  let toolbar_badge = engine.create_node(
    style=@layout.block_style().with_size(@layout.px(20.0), @layout.px(18.0)),
    user_tag=4UL,
    owner=root_scope,
  )
  let toolbar_status = engine.create_text_node(
    "Ready 🎉",
    text_style=@layout.TextStyle::new(font_size=12.0),
    user_tag=5UL,
    owner=root_scope,
  )
  ignore(
    engine.set_children(toolbar, [toolbar_title, toolbar_badge, toolbar_status]),
  )

  // Layer 2B: Fixed-size Overflow::Scroll RelayoutBoundary sidebar (row 2, col 1)
  let sidebar = engine.create_node(
    style=@layout.flex_column()
      .with_grid_placement(
        @layout.GridPlacement::new(
          row_start=@layout.GridLine::index(2),
          row_end=@layout.GridLine::index(3),
          column_start=@layout.GridLine::index(1),
          column_end=@layout.GridLine::index(2),
        ),
      )
      .with_size(@layout.px(200.0), @layout.px(528.0))
      .with_overflow(@layout.OverflowAxes::both(@layout.Overflow::Scroll))
      .with_padding(@layout.edges_uniform(8.0))
      .with_row_gap(@layout.lp_px(6.0)),
    user_tag=10UL,
    owner=root_scope,
  )
  let sidebar_heading = engine.create_text_node(
    "导航 🧭",
    text_style=@layout.TextStyle::new(font_size=16.0),
    user_tag=11UL,
    owner=root_scope,
  )
  assert_true(
    engine.bind_text(sidebar_heading, fn() {
      (sidebar_text_atom.get(), @layout.TextStyle::new(font_size=16.0))
    }),
  )
  let sidebar_nav_1 = engine.create_node(
    style=@layout.block_style().with_height(@layout.px(32.0)),
    user_tag=12UL,
    owner=root_scope,
  )
  let sidebar_nav_2 = engine.create_node(
    style=@layout.block_style().with_height(@layout.px(32.0)),
    user_tag=13UL,
    owner=root_scope,
  )
  ignore(
    engine.set_children(sidebar, [sidebar_heading, sidebar_nav_1, sidebar_nav_2]),
  )

  // Layer 2C: Main adaptive FlexWrap card flow (row 2, col 2 -> 600x528)
  let main_area = engine.create_node(
    style=@layout.flex_row()
      .with_grid_placement(
        @layout.GridPlacement::new(
          row_start=@layout.GridLine::index(2),
          row_end=@layout.GridLine::index(3),
          column_start=@layout.GridLine::index(2),
          column_end=@layout.GridLine::index(3),
        ),
      )
      .with_flex_wrap(@layout.FlexWrap::Wrap)
      .with_align_items(@layout.AlignItems::FlexStart)
      .with_align_content(@layout.AlignContent::FlexStart)
      .with_gap(@layout.lp_px(12.0), @layout.lp_px(12.0)),
    user_tag=20UL,
    owner=root_scope,
  )

  // Card 1 (owned by card1_scope for subtree unmount test): width 294, pad 12 -> inner 270
  let card_1 = engine.create_node(
    style=@layout.flex_column()
      .with_width(@layout.px(294.0))
      .with_padding(@layout.edges_uniform(12.0))
      .with_row_gap(@layout.lp_px(8.0)),
    user_tag=30UL,
    owner=card1_scope,
  )

  // Layer 3A inside Card 1: Nested Grid form [auto, 1fr] with Baseline alignment
  let form_grid = engine.create_node(
    style=@layout.grid_style(columns=[@layout.track_auto(), @layout.fr(1.0)])
      .with_gap(@layout.lp_px(4.0), @layout.lp_px(8.0))
      .with_align_items(@layout.AlignItems::Baseline),
    user_tag=31UL,
    owner=card1_scope,
  )
  let form_label = engine.create_text_node(
    "标签:",
    text_style=@layout.TextStyle::new(font_size=14.0),
    user_tag=32UL,
    owner=card1_scope,
  )
  let form_value = engine.create_text_node(
    "布局 🚀🎉 引擎",
    text_style=@layout.TextStyle::new(font_size=16.0),
    user_tag=33UL,
    owner=card1_scope,
  )
  ignore(engine.set_children(form_grid, [form_label, form_value]))

  // Layer 3B inside Card 1: Nested Display::Block description section
  let desc_block = engine.create_node(
    style=@layout.block_style()
      .with_padding(@layout.edges_uniform(8.0))
      .with_row_gap(@layout.lp_px(6.0)),
    user_tag=34UL,
    owner=card1_scope,
  )
  let desc_pill = engine.create_node(
    style=@layout.block_style()
      .with_size(@layout.px(80.0), @layout.px(16.0))
      .with_margin(@layout.dim_edges_xy(@layout.auto_dim(), @layout.px(0.0))),
    user_tag=35UL,
    owner=card1_scope,
  )
  // Layer 4 inside Block: Multi-line wrapping CJK + Emoji + ASCII text leaf
  let desc_para_str = "布局 🚀🎉 引擎 multi-line wrapping paragraph 测试文本 alpha beta gamma delta"
  let desc_para = engine.create_text_node(
    desc_para_str,
    text_style=@layout.TextStyle::new(font_size=16.0),
    user_tag=36UL,
    owner=card1_scope,
  )
  ignore(engine.set_children(desc_block, [desc_pill, desc_para]))

  // Layer 3C inside Card 1: Nested Baseline Flex action bar
  let action_bar = engine.create_node(
    style=@layout.flex_row()
      .with_align_items(@layout.AlignItems::Baseline)
      .with_column_gap(@layout.lp_px(8.0)),
    user_tag=37UL,
    owner=card1_scope,
  )
  let action_btn = engine.create_text_node(
    "确认 ✅",
    text_style=@layout.TextStyle::new(font_size=14.0),
    user_tag=38UL,
    owner=card1_scope,
  )
  let action_hint = engine.create_text_node(
    "提示 🔥",
    text_style=@layout.TextStyle::new(font_size=20.0),
    user_tag=39UL,
    owner=card1_scope,
  )
  ignore(engine.set_children(action_bar, [action_btn, action_hint]))
  ignore(engine.set_children(card_1, [form_grid, desc_block, action_bar]))

  // Card 2 & Card 3 (Card 3 wraps onto second FlexWrap line: 294 + 12 + 294 = 600)
  let card_2 = engine.create_node(
    style=@layout.flex_column()
      .with_size(@layout.px(294.0), @layout.px(120.0))
      .with_padding(@layout.edges_uniform(12.0)),
    user_tag=40UL,
    owner=root_scope,
  )
  let card_2_text = engine.create_text_node(
    "Card Two",
    text_style=@layout.TextStyle::new(font_size=16.0),
    user_tag=41UL,
    owner=root_scope,
  )
  ignore(engine.append_child(card_2, card_2_text))

  let card_3 = engine.create_node(
    style=@layout.flex_column()
      .with_size(@layout.px(294.0), @layout.px(100.0))
      .with_padding(@layout.edges_uniform(12.0)),
    user_tag=50UL,
    owner=root_scope,
  )
  let card_3_text = engine.create_text_node(
    "Card Three",
    text_style=@layout.TextStyle::new(font_size=16.0),
    user_tag=51UL,
    owner=root_scope,
  )
  ignore(engine.append_child(card_3, card_3_text))

  ignore(engine.set_children(main_area, [card_1, card_2, card_3]))
  ignore(engine.set_children(workbench, [toolbar, sidebar, main_area]))

  // --- Frame 1: Initial full nested solve + wire round-trip ---
  let (res1, wire1) = engine.compute_wire(
    workbench,
    @layout.AvailableSpace::definite(824.0),
    @layout.AvailableSpace::definite(600.0),
    measurer,
  )
  assert_eq(@layout.decode_patches(wire1), res1.patches)

  // Assert Layer 1 & Layer 2 Grid skeleton geometry
  let f_toolbar = engine.committed_frame(toolbar).unwrap()
  assert_near(f_toolbar.rect().x(), 8.0)
  assert_near(f_toolbar.rect().y(), 8.0)
  assert_near(f_toolbar.rect().width(), 808.0)
  assert_near(f_toolbar.rect().height(), 48.0)

  let f_sidebar = engine.committed_frame(sidebar).unwrap()
  assert_near(f_sidebar.rect().x(), 8.0)
  assert_near(f_sidebar.rect().y(), 64.0)
  assert_near(f_sidebar.rect().width(), 200.0)
  assert_near(f_sidebar.rect().height(), 528.0)
  assert_true(engine.is_relayout_boundary(sidebar))

  let f_main = engine.committed_frame(main_area).unwrap()
  assert_near(f_main.rect().x(), 216.0)
  assert_near(f_main.rect().y(), 64.0)
  assert_near(f_main.rect().width(), 600.0)
  assert_near(f_main.rect().height(), 528.0)

  // Assert Layer 2A Baseline alignment across 24px and 12px text
  let f_title = engine.committed_frame(toolbar_title).unwrap()
  let f_status = engine.committed_frame(toolbar_status).unwrap()
  let title_bl = f_title.first_baseline().unwrap()
  let status_bl = f_status.first_baseline().unwrap()
  assert_near(f_title.rect().y() + title_bl, f_status.rect().y() + status_bl)
  assert_true(f_title.rect().y() < f_status.rect().y())

  // Assert Layer 2C FlexWrap places Card 1 & Card 2 on row 1, Card 3 on row 2
  let f_c1 = engine.committed_frame(card_1).unwrap()
  let f_c2 = engine.committed_frame(card_2).unwrap()
  let f_c3 = engine.committed_frame(card_3).unwrap()
  assert_near(f_c1.rect().x(), 0.0)
  assert_near(f_c1.rect().y(), 0.0)
  assert_near(f_c1.rect().width(), 294.0)
  assert_near(f_c2.rect().x(), 306.0)
  assert_near(f_c2.rect().y(), 0.0)
  assert_near(f_c3.rect().x(), 0.0)
  assert_true(f_c3.rect().y() >= f_c1.rect().height() + 12.0 - 1.0e-6)

  // Assert Layer 3A nested Grid form [auto, 1fr] + Baseline alignment
  let f_form = engine.committed_frame(form_grid).unwrap()
  let f_flabel = engine.committed_frame(form_label).unwrap()
  let f_fval = engine.committed_frame(form_value).unwrap()
  assert_near(f_form.rect().width(), 270.0)
  // "标签:" at 14px = 14 + 14 + 7 = 35px; col 1 starts at 35 + 8 = 43px, width = 227px
  assert_near(f_flabel.rect().width(), 35.0)
  assert_near(f_fval.rect().x(), 43.0)
  assert_near(f_fval.rect().width(), 227.0)
  assert_near(
    f_flabel.rect().y() + f_flabel.first_baseline().unwrap(),
    f_fval.rect().y() + f_fval.first_baseline().unwrap(),
  )

  // Assert Layer 3B nested Display::Block centered pill & wrapped multi-line paragraph
  let f_desc = engine.committed_frame(desc_block).unwrap()
  let f_pill = engine.committed_frame(desc_pill).unwrap()
  let f_para = engine.committed_frame(desc_para).unwrap()
  assert_near(f_desc.rect().width(), 270.0)
  // Inner width = 270 - 16 = 254; pill width 80 centered at 8 + (254 - 80)/2 = 95
  assert_near(f_pill.rect().x(), 95.0)
  assert_near(f_pill.rect().y(), 8.0)
  assert_near(f_para.rect().x(), 8.0)
  assert_near(f_para.rect().y(), 30.0)
  assert_near(f_para.rect().width(), 254.0)
  // Multi-line wrapping: line height = 16 * 1.2 = 19.2 -> height >= 2 * 19.2
  assert_true(f_para.rect().height() >= 38.0)

  // Assert Layer 3C nested Baseline Flex action bar
  let f_abtn = engine.committed_frame(action_btn).unwrap()
  let f_ahint = engine.committed_frame(action_hint).unwrap()
  assert_near(
    f_abtn.rect().y() + f_abtn.first_baseline().unwrap(),
    f_ahint.rect().y() + f_ahint.first_baseline().unwrap(),
  )
  assert_true(f_ahint.rect().y() < f_abtn.rect().y())

  // Assert zero duplicate `(text, constraint)` shaping during multi-pass negotiation (N-04)
  assert_eq(measurer.duplicate_calls, 0)
  let calls_after_frame1 = measurer.inner.measure_calls()
  assert_true(calls_after_frame1 > 0)

  // Static rerun: 0 visited nodes, 0 patches, 0 additional text measure calls
  let res_static = engine.compute(workbench, 824.0, 600.0, measurer)
  assert_eq(res_static.stats.visited_nodes, 0)
  assert_eq(res_static.patches.length(), 0)
  assert_eq(measurer.inner.measure_calls(), calls_after_frame1)

  // --- UTF-16 TextLayoutQuery via committed shaped_text_id (CJK + Emoji surrogates) ---
  // "布局 🚀🎉 引擎":
  // [0,1) '布' (16px), [1,2) '局' (16px), [2,3) ' ' (8px),
  // [3,5) '🚀' (16px, surrogate pair), [5,7) '🎉' (16px, surrogate pair),
  // [7,8) ' ' (8px), [8,9) '引' (16px), [9,10) '擎' (16px)
  assert_false(f_fval.shaped_text_id().is_none())
  let caret_before_rocket = engine.caret_rect(form_value, 3, measurer).unwrap()
  let caret_mid_rocket = engine.caret_rect(form_value, 4, measurer).unwrap()
  let caret_after_rocket = engine.caret_rect(form_value, 5, measurer).unwrap()
  let caret_mid_party = engine.caret_rect(form_value, 6, measurer).unwrap()
  let caret_after_party = engine.caret_rect(form_value, 7, measurer).unwrap()
  assert_near(caret_before_rocket.x(), 40.0)
  assert_near(caret_after_rocket.x(), 56.0)
  assert_near(caret_after_party.x(), 72.0)
  // Mid-surrogate offset MUST snap to a valid cluster boundary (never split surrogate pair)
  assert_true(
    caret_mid_rocket == caret_before_rocket ||
    caret_mid_rocket == caret_after_rocket,
  )
  assert_true(
    caret_mid_party == caret_after_rocket ||
    caret_mid_party == caret_after_party,
  )

  // Selection across both surrogate-pair emojis [3, 7) -> width 32px at x=40px
  let emoji_sel = engine.selection_rects(form_value, 3, 7, measurer)
  assert_eq(emoji_sel.length(), 1)
  assert_near(emoji_sel[0].x(), 40.0)
  assert_near(emoji_sel[0].width(), 32.0)

  // Hit-testing left & right halves of both emojis must NEVER return mid-surrogate 4 or 6
  let hit_r_left = engine
    .hit_test_point(form_value, @layout.Point::new(43.0, 8.0), measurer)
    .unwrap()
  assert_eq(hit_r_left.utf16_offset(), 3)
  let hit_r_right = engine
    .hit_test_point(form_value, @layout.Point::new(53.0, 8.0), measurer)
    .unwrap()
  assert_eq(hit_r_right.utf16_offset(), 5)
  let hit_p_left = engine
    .hit_test_point(form_value, @layout.Point::new(59.0, 8.0), measurer)
    .unwrap()
  assert_eq(hit_p_left.utf16_offset(), 5)
  let hit_p_right = engine
    .hit_test_point(form_value, @layout.Point::new(69.0, 8.0), measurer)
    .unwrap()
  assert_eq(hit_p_right.utf16_offset(), 7)

  // Multi-line selection on desc_para spans >= 2 lines
  let para_sel = engine.selection_rects(
    desc_para,
    0,
    desc_para_str.length(),
    measurer,
  )
  assert_true(para_sel.length() >= 2)

  // --- Dynamic text mutation inside RelayoutBoundary sidebar -> old ShapedTextId retired ---
  let old_sidebar_shaped = engine
    .committed_frame(sidebar_heading)
    .unwrap()
    .shaped_text_id()
  assert_true(measurer.inner.is_active(old_sidebar_shaped))
  let active_before_mutate = measurer.inner.active_shaped_count()
  // Exact 1:1 accounting between LayoutEngine MeasureCache slots and host TextMeasurer
  // (10 live text leaves + distinct MinContent/MaxContent/Definite cached constraint slots).
  assert_eq(active_before_mutate, engine.diagnostics().active_shaped_texts)
  assert_true(active_before_mutate >= 10)

  sidebar_text_atom.set("系统设置 ⚙️")
  let (res_mut, wire_mut) = engine.compute_wire(
    workbench,
    @layout.AvailableSpace::definite(824.0),
    @layout.AvailableSpace::definite(600.0),
    measurer,
  )
  assert_eq(@layout.decode_patches(wire_mut), res_mut.patches)
  // RelayoutBoundary truncation: only sidebar subtree is visited, NOT workbench or cards
  assert_true(res_mut.stats.visited_nodes <= 6)
  let new_sidebar_shaped = engine
    .committed_frame(sidebar_heading)
    .unwrap()
    .shaped_text_id()
  assert_true(new_sidebar_shaped != old_sidebar_shaped)
  assert_false(measurer.inner.is_active(old_sidebar_shaped))
  assert_true(measurer.inner.is_active(new_sidebar_shaped))
  assert_eq(
    measurer.inner.active_shaped_count(),
    engine.diagnostics().active_shaped_texts,
  )
  measurer.inner.assert_no_invalid_releases()

  // --- Subtree unmount (card1_scope.dispose) -> all 5 Card 1 ShapedTextIds 100% retired ---
  let c1_shaped_ids = [
    engine.committed_frame(form_label).unwrap().shaped_text_id(),
    engine.committed_frame(form_value).unwrap().shaped_text_id(),
    engine.committed_frame(desc_para).unwrap().shaped_text_id(),
    engine.committed_frame(action_btn).unwrap().shaped_text_id(),
    engine.committed_frame(action_hint).unwrap().shaped_text_id(),
  ]
  let active_before_unmount = measurer.inner.active_shaped_count()
  card1_scope.dispose()
  let (res_unmount, wire_unmount) = engine.compute_wire(
    workbench,
    @layout.AvailableSpace::definite(824.0),
    @layout.AvailableSpace::definite(600.0),
    measurer,
  )
  assert_eq(@layout.decode_patches(wire_unmount), res_unmount.patches)
  // Verify all Remove patches strictly precede all Upsert patches
  let mut saw_upsert = false
  let mut remove_count = 0
  for p in res_unmount.patches {
    if p.is_remove() {
      assert_false(saw_upsert)
      remove_count = remove_count + 1
    } else {
      saw_upsert = true
    }
  }
  assert_true(remove_count >= 10)
  for sid in c1_shaped_ids {
    assert_false(measurer.inner.is_active(sid))
  }
  // Every adopted & cached ShapedTextId owned by Card 1's 5 text leaves was released
  assert_true(measurer.inner.active_shaped_count() <= active_before_unmount - 5)
  assert_eq(
    measurer.inner.active_shaped_count(),
    engine.diagnostics().active_shaped_texts,
  )
  measurer.inner.assert_no_invalid_releases()

  // --- Full teardown: triple diagnostics clean ---
  root_scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_eq(measurer.inner.active_shaped_count(), 0)
  measurer.inner.assert_clean()
}

///|
test "req-01: cross-layer MinContent/MaxContent negotiation across Grid <-> Block <-> Flex <-> Text" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let engine = @layout.LayoutEngine::new(rt)
  let measurer = @layout.VirtualTextMeasurer::new(strict_abort=true)

  // Grid with [min-content, max-content, 1fr] columns inside 400px width
  let grid = engine.create_node(
    style=@layout.grid_style(columns=[
        @layout.track_min_content(),
        @layout.track_max_content(),
        @layout.fr(1.0),
      ])
      .with_width(@layout.px(400.0))
      .with_column_gap(@layout.lp_px(10.0)),
    owner=scope,
  )

  // Col 0 (min-content): Block(pad 4) -> Flex(Column) -> Text("alpha beta", 16px)
  // "alpha" = 5 * 8 = 40px, "beta" = 4 * 8 = 32px -> min-content = 40 + 8(pad) = 48px
  let col0_blk = engine.create_node(
    style=@layout.block_style().with_padding(@layout.edges_uniform(4.0)),
    owner=scope,
  )
  let col0_flex = engine.create_node(style=@layout.flex_column(), owner=scope)
  let col0_text = engine.create_text_node(
    "alpha beta",
    text_style=@layout.TextStyle::new(font_size=16.0),
    owner=scope,
  )
  ignore(engine.append_child(col0_flex, col0_text))
  ignore(engine.append_child(col0_blk, col0_flex))

  // Col 1 (max-content): Block(pad 4) -> Flex(Row) -> Text("alpha beta", 16px)
  // "alpha beta" single line = 10 * 8 = 80px -> max-content = 80 + 8(pad) = 88px
  let col1_blk = engine.create_node(
    style=@layout.block_style().with_padding(@layout.edges_uniform(4.0)),
    owner=scope,
  )
  let col1_flex = engine.create_node(style=@layout.flex_row(), owner=scope)
  let col1_text = engine.create_text_node(
    "alpha beta",
    text_style=@layout.TextStyle::new(font_size=16.0),
    owner=scope,
  )
  ignore(engine.append_child(col1_flex, col1_text))
  ignore(engine.append_child(col1_blk, col1_flex))

  // Col 2 (1fr): gets remaining 400 - 48 - 88 - 20(gaps) = 244px
  let col2_box = engine.create_node(style=@layout.block_style(), owner=scope)
  ignore(engine.set_children(grid, [col0_blk, col1_blk, col2_box]))

  let res1 = engine.compute(grid, 400.0, 200.0, measurer)
  assert_true(res1.stats.visited_nodes > 0)
  assert_near(engine.committed_frame(col0_blk).unwrap().rect().width(), 48.0)
  assert_near(engine.committed_frame(col1_blk).unwrap().rect().width(), 88.0)
  assert_near(engine.committed_frame(col2_box).unwrap().rect().width(), 244.0)
  // Col 0 wrapped to 2 lines (38.4 + 8 = 46.4), Col 1 stayed 1 line (19.2 + 8 = 27.2)
  assert_true(
    engine.committed_frame(col0_text).unwrap().rect().height() >
    engine.committed_frame(col1_text).unwrap().rect().height(),
  )

  // Dirtying only col2_box must reuse LayoutCache on clean col0_blk and col1_blk subtrees
  let calls_before = measurer.measure_calls()
  assert_true(
    engine.set_style(
      col2_box,
      @layout.block_style().with_min_height(@layout.px(60.0)),
    ),
  )
  let res2 = engine.compute(grid, 400.0, 200.0, measurer)
  assert_true(res2.stats.layout_cache_hits > 0)
  assert_eq(measurer.measure_calls(), calls_before)
  assert_near(engine.committed_frame(grid).unwrap().rect().height(), 60.0)

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}
