# fluxionlab/layout

Arena-backed incremental **Flexbox**, **CSS Grid**, and **Block** constraint layout engine with text measurement caching and flat binary wire output for MoonBit 1.0, built on `fluxionlab/delta` (`@delta`) as part of the FluxionLab **L2 cross-platform core**.

- **Project Profile**: [`docs/agent-project-profile.md`](docs/agent-project-profile.md)
- **Cross-Repo L2/L3 Seam Contract**: [`docs/l2-architecture-and-seam-contract.md`](docs/l2-architecture-and-seam-contract.md)

## Quick Start

Downstream native/cross-platform hosts only need to import `fluxionlab/layout` (`@layout`) and `fluxionlab/delta` (`@delta`) to compose reactive `Grid <-> Flex <-> Block <-> Text` trees, query UTF-16 text geometry from committed `ShapedTextId` handles, and encode incremental `LayoutPatch` streams into 8-byte-aligned binary frames.

```mbt check
///|
test "readme: reactive Flex <-> Grid layout, UTF-16 text query, wire round-trip, and zero leaks" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let engine = @layout.LayoutEngine::new(rt)
  let measurer = @layout.VirtualTextMeasurer::new(strict_abort=true)

  // Reactive state owned by `scope`
  let title_atom = scope.with_scope(() => @delta.atom(rt, "布局 🚀 引擎"))
  let sidebar_w = scope.with_scope(() => @delta.atom(rt, 180.0))

  // Layer 1: CSS Grid root shell ([sidebar_w, 1fr])
  let root = engine.create_node(user_tag=1UL, owner=scope)
  assert_true(
    engine.bind_style(root, fn() {
      @layout.grid_style(columns=[@layout.track_px(sidebar_w.get()), @layout.fr(1.0)])
      .with_size(@layout.px(600.0), @layout.px(320.0))
      .with_padding(@layout.edges_uniform(12.0))
      .with_column_gap(@layout.lp_px(12.0))
    }),
  )

  // Layer 2: Fixed sidebar + Flexbox main column
  let sidebar = engine.create_node(
    style=@layout.block_style()
      .with_padding(@layout.edges_uniform(8.0))
      .with_overflow(@layout.OverflowAxes::both(@layout.Overflow::Scroll)),
    user_tag=2UL,
    owner=scope,
  )
  let main_col = engine.create_node(
    style=@layout.flex_column().with_row_gap(@layout.lp_px(8.0)),
    user_tag=3UL,
    owner=scope,
  )

  // Layer 3: Reactive UTF-16 text leaf containing CJK + Emoji surrogate pair
  let heading = engine.create_text_node(
    "布局 🚀 引擎",
    text_style=@layout.TextStyle::new(font_size=16.0),
    user_tag=4UL,
    owner=scope,
  )
  assert_true(
    engine.bind_text(heading, fn() {
      (title_atom.get(), @layout.TextStyle::new(font_size=16.0))
    }),
  )
  let child_list = scope.with_scope(() => @delta.rx_list(rt, [heading]))
  assert_true(engine.bind_children(main_col, child_list))
  assert_true(engine.set_children(root, [sidebar, main_col]))

  // 1. Solve incrementally and encode into an 8-byte-aligned binary frame
  let (res1, wire_bytes) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(600.0),
    @layout.AvailableSpace::definite(320.0),
    measurer,
  )
  assert_eq(@layout.decode_patches(wire_bytes), res1.patches)
  let f_main = engine.committed_frame(main_col).unwrap()
  // Inner width = 600 - 24 = 576; main col starts at 12 + 180 + 12 = 204, width = 384
  assert_eq(f_main.rect().x(), 204.0)
  assert_eq(f_main.rect().width(), 384.0)

  // 2. Static frame performs zero node visits and emits zero patches
  let res_idle = engine.compute(root, 600.0, 320.0, measurer)
  assert_eq(res_idle.stats.visited_nodes, 0)
  assert_eq(res_idle.patches.length(), 0)

  // 3. UTF-16 caret / selection / hit-test query via committed `shaped_text_id`
  // "布局 🚀 引擎": [0,1) '布', [1,2) '局', [2,3) ' ', [3,5) '🚀' (surrogate pair)
  let caret_after_emoji = engine.caret_rect(heading, 5, measurer).unwrap()
  assert_eq(caret_after_emoji.x(), 56.0)
  let sel = engine.selection_rects(heading, 3, 5, measurer)
  assert_eq(sel.length(), 1)
  assert_eq(sel[0].width(), 16.0)
  let hit = engine
    .hit_test_point(heading, @layout.Point::new(44.0, 8.0), measurer)
    .unwrap()
  assert_eq(hit.utf16_offset(), 3)

  // 4. Reactive update retires the previous ShapedTextId automatically
  title_atom.set("更新完成 ✨")
  let (res2, wire2) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(600.0),
    @layout.AvailableSpace::definite(320.0),
    measurer,
  )
  assert_eq(@layout.decode_patches(wire2), res2.patches)
  assert_eq(measurer.active_shaped_count(), 1)

  // 5. Deterministic disposal guarantees triple diagnostics clean
  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_eq(measurer.active_shaped_count(), 0)
  measurer.assert_clean()
}
```
