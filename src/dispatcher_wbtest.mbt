///|
/// Whitebox tests for `UnifiedSolver` and `compute_block_layout`.

///|
fn assert_approx(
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
test "block: padding, border, box_sizing, min/max precedence, and aspect_ratio" {
  let rt = @core.Runtime::new()
  let scope = rt.create_scope()
  let engine = LayoutEngine::new(rt)
  let measurer = @text.VirtualTextMeasurer::new(strict_abort=true)

  let root = engine.create_node(
    style=block_style()
      .with_size(px(300.0), px(240.0))
      .with_padding(edges_uniform(10.0))
      .with_border(edges_uniform(2.0)),
    owner=scope,
  )
  // ContentBox child: content 100x40 + padding 10*2 + border 2*2 => 124x64
  let cb_child = engine.create_node(
    style=block_style()
      .with_box_sizing(@style.BoxSizing::ContentBox)
      .with_size(px(100.0), px(40.0))
      .with_padding(edges_uniform(10.0))
      .with_border(edges_uniform(2.0)),
    owner=scope,
  )
  // Min wins over max: width 80, max_width 60, min_width 90 => 90; aspect_ratio 2.0 => height 45
  let min_max_ar = engine.create_node(
    style=block_style()
      .with_width(px(80.0))
      .with_max_width(px(60.0))
      .with_min_width(px(90.0))
      .with_aspect_ratio(Some(2.0)),
    owner=scope,
  )
  // Empty block with aspect_ratio and transferred min_width from min_height
  let transferred_ar = engine.create_node(
    style=block_style()
      .with_min_height(px(30.0))
      .with_aspect_ratio(Some(2.0))
      .with_margin(dim_edges_xy(auto_dim(), px(0.0))),
    owner=scope,
  )
  ignore(engine.set_children(root, [cb_child, min_max_ar, transferred_ar]))

  let _ = engine.compute(root, 400.0, 400.0, measurer)

  let f_root = engine.committed_frame(root).unwrap()
  assert_approx(f_root.rect().width(), 300.0)
  assert_approx(f_root.rect().height(), 240.0)
  assert_approx(f_root.padding().left(), 10.0)
  assert_approx(f_root.border().top(), 2.0)

  let f_cb = engine.committed_frame(cb_child).unwrap()
  assert_approx(f_cb.rect().x(), 12.0)
  assert_approx(f_cb.rect().y(), 12.0)
  assert_approx(f_cb.rect().width(), 124.0)
  assert_approx(f_cb.rect().height(), 64.0)

  let f_mm = engine.committed_frame(min_max_ar).unwrap()
  assert_approx(f_mm.rect().x(), 12.0)
  assert_approx(f_mm.rect().y(), 76.0)
  assert_approx(f_mm.rect().width(), 90.0)
  assert_approx(f_mm.rect().height(), 45.0)

  // transferred_ar: min_h 30 * ratio 2.0 => width 60, height 30; auto horizontal margins center inside 276px inner width
  let f_tr = engine.committed_frame(transferred_ar).unwrap()
  assert_approx(f_tr.rect().width(), 60.0)
  assert_approx(f_tr.rect().height(), 30.0)
  // Inner width = 300 - 24 = 276; centered x = 12 + (276 - 60) / 2 = 120
  assert_approx(f_tr.rect().x(), 120.0)
  assert_approx(f_tr.rect().y(), 121.0)

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "block: auto horizontal stretch, margin auto center/right, row_gap, and Display::None skip" {
  let rt = @core.Runtime::new()
  let scope = rt.create_scope()
  let engine = LayoutEngine::new(rt)
  let measurer = @text.VirtualTextMeasurer::new(strict_abort=true)

  let root = engine.create_node(
    style=block_style()
      .with_width(px(220.0))
      .with_padding(edges_uniform(10.0))
      .with_row_gap(lp_px(8.0)),
    owner=scope,
  )
  // Inner width = 200. Child 1 stretches to 200 - 10 - 20 = 170
  let stretched = engine.create_node(
    style=block_style()
      .with_height(px(20.0))
      .with_margin(
        @style.DimensionEdges::new(px(0.0), px(20.0), px(4.0), px(10.0)),
      ),
    owner=scope,
  )
  // Hidden child skipped (does not consume row_gap)
  let hidden = engine.create_node(
    style=block_style()
      .with_display(@style.Display::None)
      .with_size(px(100.0), px(50.0)),
    owner=scope,
  )
  // Centered child: width 80, margin left/right auto => x = 10 + (200 - 80)/2 = 70
  let centered = engine.create_node(
    style=block_style()
      .with_size(px(80.0), px(30.0))
      .with_margin(dim_edges_xy(auto_dim(), px(0.0))),
    owner=scope,
  )
  // Right-aligned child: width 50, margin_left auto, margin_right 10 => x = 10 + (200 - 50 - 10) = 150
  let right_aligned = engine.create_node(
    style=block_style()
      .with_size(px(50.0), px(25.0))
      .with_margin(
        @style.DimensionEdges::new(px(2.0), px(10.0), px(0.0), auto_dim()),
      ),
    owner=scope,
  )
  ignore(
    engine.set_children(root, [stretched, hidden, centered, right_aligned]),
  )

  let _ = engine.compute(root, 400.0, 400.0, measurer)

  let f_s = engine.committed_frame(stretched).unwrap()
  assert_approx(f_s.rect().x(), 20.0)
  assert_approx(f_s.rect().y(), 10.0)
  assert_approx(f_s.rect().width(), 170.0)
  assert_approx(f_s.rect().height(), 20.0)

  assert_true(engine.committed_frame(hidden) is None)

  // y = 10 + 20 + 4(mb) + 8(row_gap) = 42
  let f_c = engine.committed_frame(centered).unwrap()
  assert_approx(f_c.rect().x(), 70.0)
  assert_approx(f_c.rect().y(), 42.0)
  assert_approx(f_c.rect().width(), 80.0)

  // y = 42 + 30 + 8(row_gap) + 2(mt) = 82
  let f_r = engine.committed_frame(right_aligned).unwrap()
  assert_approx(f_r.rect().x(), 150.0)
  assert_approx(f_r.rect().y(), 82.0)
  assert_approx(f_r.rect().width(), 50.0)

  // Root height = 10(pt) + (20+4) + 8 + 30 + 8 + (2+25) + 10(pb) = 117
  let f_root = engine.committed_frame(root).unwrap()
  assert_approx(f_root.rect().width(), 220.0)
  assert_approx(f_root.rect().height(), 117.0)

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "block: Position::Absolute dual-inset stretch, single-inset anchor, static fallback, and margin auto" {
  let rt = @core.Runtime::new()
  let scope = rt.create_scope()
  let engine = LayoutEngine::new(rt)
  let measurer = @text.VirtualTextMeasurer::new(strict_abort=true)

  // Outer 220x160, border 10 all around => padding box origin (10, 10), size 200x140
  let root = engine.create_node(
    style=block_style()
      .with_size(px(220.0), px(160.0))
      .with_border(edges_uniform(10.0))
      .with_padding(edges_uniform(5.0)),
    owner=scope,
  )
  let in_flow = engine.create_node(
    style=block_style().with_size(px(60.0), px(30.0)),
    owner=scope,
  )
  // Dual inset stretch: left 10, right 20, top 5, bottom 15 => width 170, height 120 at (20, 15)
  let abs_stretch = engine.create_node(
    style=block_style()
      .with_position(@style.Position::Absolute)
      .with_inset(
        @style.DimensionEdges::new(px(5.0), px(20.0), px(15.0), px(10.0)),
      ),
    owner=scope,
  )
  // Single inset bottom-right anchor: right 8, bottom 12, size 40x20 => x = 10+200-8-40 = 162, y = 10+140-12-20 = 118
  let abs_br = engine.create_node(
    style=block_style()
      .with_position(@style.Position::Absolute)
      .with_size(px(40.0), px(20.0))
      .with_inset(
        @style.DimensionEdges::new(auto_dim(), px(8.0), px(12.0), auto_dim()),
      ),
    owner=scope,
  )
  // Dual inset + explicit size + margin auto => centered inside padding box
  let abs_center = engine.create_node(
    style=block_style()
      .with_position(@style.Position::Absolute)
      .with_size(px(60.0), px(40.0))
      .with_inset(dim_edges_uniform(px(0.0)))
      .with_margin(dim_edges_uniform(auto_dim())),
    owner=scope,
  )
  // Static fallback after in_flow: x = 10+5 = 15, y = 10+5+30 = 45
  let abs_static = engine.create_node(
    style=block_style()
      .with_position(@style.Position::Absolute)
      .with_size(px(25.0), px(15.0)),
    owner=scope,
  )
  ignore(
    engine.set_children(root, [
      in_flow, abs_stretch, abs_br, abs_center, abs_static,
    ]),
  )

  let _ = engine.compute(root, 400.0, 400.0, measurer)

  let fs = engine.committed_frame(abs_stretch).unwrap().rect()
  assert_approx(fs.x(), 20.0)
  assert_approx(fs.y(), 15.0)
  assert_approx(fs.width(), 170.0)
  assert_approx(fs.height(), 120.0)

  let fbr = engine.committed_frame(abs_br).unwrap().rect()
  assert_approx(fbr.x(), 162.0)
  assert_approx(fbr.y(), 118.0)
  assert_approx(fbr.width(), 40.0)
  assert_approx(fbr.height(), 20.0)

  let fc = engine.committed_frame(abs_center).unwrap().rect()
  // x = 10 + (200 - 60)/2 = 80; y = 10 + (140 - 40)/2 = 60
  assert_approx(fc.x(), 80.0)
  assert_approx(fc.y(), 60.0)

  let fst = engine.committed_frame(abs_static).unwrap().rect()
  assert_approx(fst.x(), 15.0)
  assert_approx(fst.y(), 45.0)

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "block: ContentSize intrinsic probe, first_baseline propagation, and overflow content_size" {
  let rt = @core.Runtime::new()
  let scope = rt.create_scope()
  let engine = LayoutEngine::new(rt)
  let measurer = @text.VirtualTextMeasurer::new(strict_abort=true)

  // Parent Flex row with Baseline alignment containing a Display::Block wrapper
  // and a direct text node, proving Block honors ContentSize probes and propagates
  // its nested text's first_baseline upward.
  let row = engine.create_node(
    style=flex_row()
      .with_width(px(400.0))
      .with_align_items(@style.AlignItems::Baseline)
      .with_column_gap(lp_px(10.0)),
    owner=scope,
  )
  let blk = engine.create_node(
    style=block_style().with_padding(edges_uniform(12.0)).with_width(px(140.0)),
    owner=scope,
  )
  let empty_spacer = engine.create_node(
    style=block_style().with_height(px(10.0)),
    owner=scope,
  )
  let blk_text = engine.create_text_node(
    "BlockLine",
    text_style=@text.TextStyle::new(font_size=16.0),
    owner=scope,
  )
  ignore(engine.set_children(blk, [empty_spacer, blk_text]))

  let sibling_text = engine.create_text_node(
    "Tall",
    text_style=@text.TextStyle::new(font_size=32.0),
    owner=scope,
  )
  ignore(engine.set_children(row, [blk, sibling_text]))

  let _ = engine.compute(row, 400.0, 200.0, measurer)

  let f_blk = engine.committed_frame(blk).unwrap()
  let f_bt = engine.committed_frame(blk_text).unwrap()
  let f_st = engine.committed_frame(sibling_text).unwrap()

  // Block baseline = pad.top(12) + empty_spacer(10) + blk_text.first_baseline
  let bt_bl = f_bt.first_baseline().unwrap()
  let blk_bl = f_blk.first_baseline().unwrap()
  assert_approx(blk_bl, 12.0 + 10.0 + bt_bl)

  // Baseline alignment inside Flex row: blk.y + blk_bl == sibling_text.y + sibling_text.bl
  let st_bl = f_st.first_baseline().unwrap()
  assert_approx(f_blk.rect().y() + blk_bl, f_st.rect().y() + st_bl)

  // Verify overflow content_size respects Visible vs Hidden clipping
  let clip_root = engine.create_node(
    style=block_style().with_size(px(100.0), px(80.0)),
    owner=scope,
  )
  let visible_box = engine.create_node(
    style=block_style().with_size(px(50.0), px(30.0)),
    owner=scope,
  )
  let wide_grandchild = engine.create_node(
    style=block_style().with_size(px(180.0), px(20.0)),
    owner=scope,
  )
  ignore(engine.append_child(visible_box, wide_grandchild))

  let hidden_box = engine.create_node(
    style=block_style()
      .with_size(px(60.0), px(30.0))
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden)),
    owner=scope,
  )
  let hidden_grandchild = engine.create_node(
    style=block_style().with_size(px(300.0), px(200.0)),
    owner=scope,
  )
  ignore(engine.append_child(hidden_box, hidden_grandchild))
  ignore(engine.set_children(clip_root, [visible_box, hidden_box]))

  let _ = engine.compute(clip_root, 400.0, 400.0, measurer)
  let f_clip = engine.committed_frame(clip_root).unwrap()
  // visible_box's wide_grandchild (180) overflows, while hidden_box clips its 300x200 grandchild to 60x30
  assert_approx(f_clip.content_size().width(), 180.0)
  assert_approx(f_clip.content_size().height(), 60.0)

  // Verify UnifiedSolver routes Flex, Grid, Block, None cleanly when nested inside Block
  let mix_root = engine.create_node(
    style=block_style().with_width(px(200.0)).with_row_gap(lp_px(4.0)),
    owner=scope,
  )
  let nested_grid = engine.create_node(
    style=grid_style(columns=[fr(1.0), fr(1.0)]).with_height(px(40.0)),
    owner=scope,
  )
  let g1 = engine.create_node(style=block_style(), owner=scope)
  let g2 = engine.create_node(style=block_style(), owner=scope)
  ignore(engine.set_children(nested_grid, [g1, g2]))
  let nested_flex = engine.create_node(
    style=flex_row().with_height(px(30.0)),
    owner=scope,
  )
  let fl1 = engine.create_node(
    style=block_style().with_flex_grow(1.0),
    owner=scope,
  )
  let fl2 = engine.create_node(
    style=block_style().with_flex_grow(3.0),
    owner=scope,
  )
  ignore(engine.set_children(nested_flex, [fl1, fl2]))
  ignore(engine.set_children(mix_root, [nested_grid, nested_flex]))

  let _ = engine.compute(mix_root, 300.0, 300.0, measurer)
  assert_approx(engine.committed_frame(g1).unwrap().rect().width(), 100.0)
  assert_approx(engine.committed_frame(g2).unwrap().rect().x(), 100.0)
  assert_approx(engine.committed_frame(fl1).unwrap().rect().width(), 50.0)
  assert_approx(engine.committed_frame(fl2).unwrap().rect().width(), 150.0)
  assert_approx(engine.committed_frame(mix_root).unwrap().rect().height(), 74.0)

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "block: ContentSize mode ignores style.width/min_width when Flex probes intrinsic size (N-02)" {
  let rt = @core.Runtime::new()
  let scope = rt.create_scope()
  let engine = LayoutEngine::new(rt)
  let measurer = @text.VirtualTextMeasurer::new(strict_abort=true)

  // Flex row with a Block child whose style.min_width is 250px, but flex_basis is 100px
  // and flex_shrink is 1.0. Flex probes ContentSize for auto-min / content sizing,
  // and passes known_width = 250 in PerformLayout; if Block has style.width = Auto
  // and min_width = 50 inside a Flex item that shrinks, ContentSize must return content width.
  let flex_root = engine.create_node(
    style=flex_row().with_width(px(120.0)),
    owner=scope,
  )
  let blk_item = engine.create_node(
    style=block_style()
      .with_width(px(200.0))
      .with_flex_shrink(1.0)
      .with_overflow(@style.OverflowAxes::both(@style.Overflow::Hidden)),
    owner=scope,
  )
  let inner = engine.create_node(
    style=block_style().with_size(px(40.0), px(20.0)),
    owner=scope,
  )
  ignore(engine.append_child(blk_item, inner))
  ignore(engine.append_child(flex_root, blk_item))

  let _ = engine.compute(flex_root, 120.0, 100.0, measurer)
  // Flex shrinks blk_item from 200 to 120 (Overflow::Hidden disables auto min size)
  // and passes known_width=120 with SizingMode::ContentSize.
  let f_blk = engine.committed_frame(blk_item).unwrap().rect()
  assert_approx(f_blk.width(), 120.0)
  assert_approx(f_blk.height(), 20.0)

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}

///|
test "block: auto-width block stretches siblings to max intrinsic width and handles absolute text + aspect_ratio" {
  let rt = @core.Runtime::new()
  let scope = rt.create_scope()
  let engine = LayoutEngine::new(rt)
  let measurer = @text.VirtualTextMeasurer::new(strict_abort=true)

  // Auto-width block root containing:
  // - wide child (200x20)
  // - auto-width child (stretches to 200x15)
  // - centered child (80x10, margin_x auto -> x=60)
  // - absolute aspect-ratio box (left=10, right=10 -> width=180, ratio=3.0 -> height=60, top=5)
  // - absolute auto-sized text badge anchored bottom-right
  let root = engine.create_node(
    style=block_style().with_row_gap(lp_px(5.0)),
    owner=scope,
  )
  let wide = engine.create_node(
    style=block_style().with_size(px(200.0), px(20.0)),
    owner=scope,
  )
  let auto_child = engine.create_node(
    style=block_style().with_height(px(15.0)),
    owner=scope,
  )
  let centered = engine.create_node(
    style=block_style()
      .with_size(px(80.0), px(10.0))
      .with_margin(dim_edges_xy(auto_dim(), px(0.0))),
    owner=scope,
  )
  let abs_ar = engine.create_node(
    style=block_style()
      .with_position(@style.Position::Absolute)
      .with_inset(
        @style.DimensionEdges::new(px(5.0), px(10.0), auto_dim(), px(10.0)),
      )
      .with_aspect_ratio(Some(3.0)),
    owner=scope,
  )
  let abs_badge = engine.create_text_node(
    "NEW",
    text_style=@text.TextStyle::new(font_size=12.0),
    style=block_style()
      .with_position(@style.Position::Absolute)
      .with_inset(
        @style.DimensionEdges::new(auto_dim(), px(4.0), px(4.0), auto_dim()),
      ),
    owner=scope,
  )
  ignore(
    engine.set_children(root, [wide, auto_child, centered, abs_ar, abs_badge]),
  )

  let _ = engine.compute(root, 400.0, 400.0, measurer)
  let f_root = engine.committed_frame(root).unwrap().rect()
  assert_approx(f_root.width(), 200.0)
  // height = 20 + 5 + 15 + 5 + 10 = 55
  assert_approx(f_root.height(), 55.0)
  assert_approx(
    engine.committed_frame(auto_child).unwrap().rect().width(),
    200.0,
  )
  assert_approx(engine.committed_frame(centered).unwrap().rect().x(), 60.0)

  let f_ar = engine.committed_frame(abs_ar).unwrap().rect()
  assert_approx(f_ar.x(), 10.0)
  assert_approx(f_ar.y(), 5.0)
  assert_approx(f_ar.width(), 180.0)
  assert_approx(f_ar.height(), 60.0)

  // abs_badge: "NEW" at 12px = 3 * 6 = 18px wide, height = 14.4px -> x = 200 - 4 - 18 = 178
  let f_badge = engine.committed_frame(abs_badge).unwrap().rect()
  assert_approx(f_badge.width(), 18.0)
  assert_approx(f_badge.x(), 178.0)

  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  measurer.assert_clean()
}
