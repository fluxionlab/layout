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
      @layout.grid_style(columns=[
        @layout.track_px(sidebar_w.get()),
        @layout.fr(1.0),
      ])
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

  // 4. A reactive update drops the last reference to the previous shape here
  let prev_shape = engine.committed_frame(heading).unwrap().shaped_text_id()
  title_atom.set("更新完成 ✨")
  let (res2, wire2) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(600.0),
    @layout.AvailableSpace::definite(320.0),
    measurer,
  )
  assert_eq(@layout.decode_patches(wire2), res2.patches)
  let next_shape = engine.committed_frame(heading).unwrap().shaped_text_id()
  assert_true(!measurer.is_active(prev_shape))
  assert_true(next_shape != prev_shape && measurer.is_active(next_shape))
  assert_eq(
    measurer.active_shaped_count(),
    engine.diagnostics().active_shaped_texts,
  )

  // 5. Metadata reuses the aligned frame. A font change needs an explicit refresh.
  assert_true(engine.set_user_tag(heading, 5UL))
  let tagged = engine.compute(root, 600.0, 320.0, measurer)
  assert_eq(tagged.stats.emitted_upserts, 1)
  assert_eq(tagged.stats.visited_nodes, 0)
  assert_eq(tagged.stats.text_measure_calls, 0)
  assert_true(engine.invalidate_text_measurement(heading))
  let refreshed = engine.compute(root, 600.0, 320.0, measurer)
  assert_true(refreshed.stats.text_measure_calls > 0)

  // 6. No further frame will run, so drain after disposing the owner.
  scope.dispose()
  let _ = engine.release_retired_shaped_texts(measurer)
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_eq(measurer.active_shaped_count(), 0)
  measurer.assert_clean()
}
```

## Host integration

### Updates and costs

`set_user_tag` changes metadata immediately. Compute coalesces writes by node index and generation. A visible tag change emits one `Upsert` with the final frame. Restoring the committed tag cancels the update. A node removed or hidden before commit emits `Remove` with its last committed tag. `is_dirty` describes layout work, so schedule a compute for tag edits even when it returns false.

A tag-only frame processes the pending IDs without traversing the tree. Geometry work depends on ancestor depth, dirty-root sorting, the container passes and the affected subtrees. A fixed, clipped subtree can still export a changed first baseline. Compute updates the affected ancestors and aligned siblings before committing. Changing pixel scale can realign the entire visible tree. `visited_nodes` counts solver cache misses. It excludes cache hits, visibility checks and commit traversal. An explicit diagnostics snapshot scans arena slots to count cached measurements.

### Fonts and shaped text

Equal text and style reuse measurements. When fonts load or the shaping environment changes, call `invalidate_text_measurement(id)` on the engine or tree. This drops probe results and keeps the committed shape queryable until layout replaces it or the node is removed. The call returns false for stale handles and nodes without text. For a global change, iterate the host's live text handles, invalidate each affected node, then compute once.

Use the same shaped-text resource pool for measurement, queries and release on a tree. Every cached probe and adopted frame holds a local reference. The final drop queues a nonempty ID once. Reacquiring it before the drain cancels that notice. Compute calls `release` in final retirement order. `diagnostics().active_shaped_texts` counts distinct live and pending IDs.

Each notice applies to one tree. The host can reclaim or reuse a shape only after commit takes effect and all trees, scenes, native views and in-flight frames have finished using it. If teardown ends without another compute, call `release_retired_shaped_texts(measurer)` after disposing owners and removing standalone nodes, or forward the IDs from `drain_retired_shaped_texts()` yourself.

### Ownership and cleanup order

Managed nodes use `Runtime::try_create_child_scope` from `fluxionlab/delta`. The explicit or ambient owner still applies during `pause_collect_child`. An invalid explicit owner yields an invalid node ID. Without an ambient owner, an omitted owner creates a standalone node.

`remove_node` invalidates the entire subtree before disposing its cleanup scopes and bindings. Managed nodes are removed before their owner's own `on_cleanup` callbacks. Early removal can change sibling order because delta swaps the last child into the vacated position. Sibling cleanup order is therefore unspecified. If cleanup installs a replacement style or text binding, that binding wins and the interrupted bind returns false.
