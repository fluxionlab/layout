///|
/// Black-box parity, high-DPI pixel-grid closure, 5,000+ node O(|Δ_layout|)
/// incremental complexity, flat wire round-trip, and 2,000+ round triple-zero-leak
/// stress gate (`REQ-06`, `REQ-07`, `REQ-08`).
///
/// Strictly imports only `@layout` and `@delta` (zero direct subpackage imports).

///|
fn parity_abs(v : Double) -> Double {
  if v < 0.0 {
    -v
  } else {
    v
  }
}

///|
fn parity_assert_near(
  actual : Double,
  expected : Double,
  eps~ : Double = 1.0e-9,
  label~ : String = "",
) -> Unit raise {
  let diff = parity_abs(actual - expected)
  if diff > eps {
    fail(
      "parity_assert_near(\{label}) failed: actual=\{actual}, expected=\{expected}, diff=\{diff}, eps=\{eps}",
    )
  }
}

///|
/// Verifies `val * sf` is an exact physical-pixel integer within `1e-9`.
fn assert_phys_integer(val : Double, sf : Double) -> Unit raise {
  let scaled = val * sf
  assert_true(parity_abs(scaled - scaled.round()) <= 1.0e-9)
}

///|
/// Verifies every `LayoutPatch::Remove` strictly precedes every
/// `LayoutPatch::Upsert` and returns `(remove_count, upsert_count)`.
fn assert_removes_before_upserts(
  patches : Array[@layout.LayoutPatch],
) -> (Int32, Int32) raise {
  let mut saw_upsert = false
  let mut removes : Int32 = 0
  let mut upserts : Int32 = 0
  for p in patches {
    if p.is_remove() {
      assert_false(saw_upsert)
      removes = removes + 1
    } else {
      assert_true(p.is_upsert())
      saw_upsert = true
      upserts = upserts + 1
    }
  }
  (removes, upserts)
}

///|
/// Verifies horizontal sibling row closure under high-DPI `scale_factor`:
/// - All sibling frames are physical-pixel aligned on x/y/width/height;
/// - Adjacent siblings `(a, b)` satisfy `a.x + a.w == b.x` in logical & physical
///   pixels (including with cumulative aligned parent origin `aligned_ox`);
/// - First sibling left edge closes against parent inner left, and last sibling
///   right edge closes against parent inner right;
/// - If `check_cross_edges` is `true`, every sibling's top/bottom edges also
///   close against `row_top` / `row_bottom`.
fn assert_seamless_row(
  parent_frame : @layout.LayoutFrame,
  aligned_ox : Double,
  siblings : Array[@layout.LayoutFrame],
  sf : Double,
  row_top : Double,
  row_bottom : Double,
) -> Unit raise {
  assert_true(siblings.length() > 0)
  let inner_left = parent_frame.border().left() + parent_frame.padding().left()
  let inner_right = parent_frame.rect().width() -
    parent_frame.border().right() -
    parent_frame.padding().right()
  assert_phys_integer(aligned_ox, sf)
  assert_phys_integer(inner_left, sf)
  assert_phys_integer(inner_right, sf)
  assert_phys_integer(row_top, sf)
  assert_phys_integer(row_bottom, sf)

  for i = 0; i < siblings.length(); i = i + 1 {
    let f = siblings[i]
    let r = f.rect()
    assert_phys_integer(r.x(), sf)
    assert_phys_integer(r.y(), sf)
    assert_phys_integer(r.width(), sf)
    assert_phys_integer(r.height(), sf)
    assert_true(r.width() > 0.0)
    assert_true(r.height() > 0.0)

    // Cross-axis closure against row band
    parity_assert_near(r.y(), row_top, label="row[\{i}].y sf=\{sf}")
    parity_assert_near(
      r.y() + r.height(),
      row_bottom,
      label="row[\{i}].bottom sf=\{sf}",
    )
    assert_eq((r.y() * sf).round(), (row_top * sf).round())
    assert_eq(((r.y() + r.height()) * sf).round(), (row_bottom * sf).round())

    if i == 0 {
      parity_assert_near(r.x(), inner_left, label="row[0].x sf=\{sf}")
      assert_eq((r.x() * sf).round(), (inner_left * sf).round())
      assert_eq(
        ((aligned_ox + r.x()) * sf).round(),
        ((aligned_ox + inner_left) * sf).round(),
      )
    } else {
      let prev = siblings[i - 1].rect()
      let prev_right = prev.x() + prev.width()
      parity_assert_near(
        prev_right,
        r.x(),
        label="row[\{i-1}->\{i}] gap sf=\{sf} parent=\{parent_frame.rect().width()}",
      )
      assert_eq((prev_right * sf).round(), (r.x() * sf).round())
      assert_eq(
        ((aligned_ox + prev_right) * sf).round(),
        ((aligned_ox + r.x()) * sf).round(),
      )
    }
    if i == siblings.length() - 1 {
      let last_right = r.x() + r.width()
      let pr = parent_frame.rect()
      let s0 = siblings[0].rect()
      parity_assert_near(
        last_right,
        inner_right,
        label="row[last].right sf=\{sf} ox=\{aligned_ox} p=(\{pr.x()},\{pr.width()}) s0=(\{s0.x()},\{s0.width()}) sl=(\{r.x()},\{r.width()})",
      )
      assert_eq((last_right * sf).round(), (inner_right * sf).round())
      assert_eq(
        ((aligned_ox + last_right) * sf).round(),
        ((aligned_ox + inner_right) * sf).round(),
      )
    }
  }
}

///|
/// Verifies vertical sibling column closure under high-DPI `scale_factor`:
/// - All sibling frames are physical-pixel aligned on x/y/width/height;
/// - Adjacent siblings `(a, b)` satisfy `a.y + a.h == b.y` in logical & physical
///   pixels (including with cumulative aligned parent origin `aligned_oy`);
/// - First sibling top edge closes against parent inner top, and last sibling
///   bottom edge closes against parent inner bottom;
/// - Every sibling's left/right edges close against `col_left` / `col_right`.
fn assert_seamless_col(
  parent_frame : @layout.LayoutFrame,
  aligned_oy : Double,
  siblings : Array[@layout.LayoutFrame],
  sf : Double,
  col_left : Double,
  col_right : Double,
) -> Unit raise {
  assert_true(siblings.length() > 0)
  let inner_top = parent_frame.border().top() + parent_frame.padding().top()
  let inner_bottom = parent_frame.rect().height() -
    parent_frame.border().bottom() -
    parent_frame.padding().bottom()
  assert_phys_integer(aligned_oy, sf)
  assert_phys_integer(inner_top, sf)
  assert_phys_integer(inner_bottom, sf)
  assert_phys_integer(col_left, sf)
  assert_phys_integer(col_right, sf)

  for i = 0; i < siblings.length(); i = i + 1 {
    let f = siblings[i]
    let r = f.rect()
    assert_phys_integer(r.x(), sf)
    assert_phys_integer(r.y(), sf)
    assert_phys_integer(r.width(), sf)
    assert_phys_integer(r.height(), sf)
    assert_true(r.width() > 0.0)
    assert_true(r.height() > 0.0)

    // Cross-axis closure against column band
    parity_assert_near(r.x(), col_left, label="col[\{i}].x sf=\{sf}")
    parity_assert_near(
      r.x() + r.width(),
      col_right,
      label="col[\{i}].right sf=\{sf}",
    )
    assert_eq((r.x() * sf).round(), (col_left * sf).round())
    assert_eq(((r.x() + r.width()) * sf).round(), (col_right * sf).round())

    if i == 0 {
      parity_assert_near(r.y(), inner_top, label="col[0].y sf=\{sf}")
      assert_eq((r.y() * sf).round(), (inner_top * sf).round())
      assert_eq(
        ((aligned_oy + r.y()) * sf).round(),
        ((aligned_oy + inner_top) * sf).round(),
      )
    } else {
      let prev = siblings[i - 1].rect()
      let prev_bottom = prev.y() + prev.height()
      parity_assert_near(
        prev_bottom,
        r.y(),
        label="col[\{i-1}->\{i}] gap sf=\{sf} parent=\{parent_frame.rect().height()}",
      )
      assert_eq((prev_bottom * sf).round(), (r.y() * sf).round())
      assert_eq(
        ((aligned_oy + prev_bottom) * sf).round(),
        ((aligned_oy + r.y()) * sf).round(),
      )
    }
    if i == siblings.length() - 1 {
      let last_bottom = r.y() + r.height()
      parity_assert_near(
        last_bottom,
        inner_bottom,
        label="col[last].bottom sf=\{sf} parent=\{parent_frame.rect().height()}",
      )
      assert_eq((last_bottom * sf).round(), (inner_bottom * sf).round())
      assert_eq(
        ((aligned_oy + last_bottom) * sf).round(),
        ((aligned_oy + inner_bottom) * sf).round(),
      )
    }
  }
}

///|
/// Builds and verifies a multi-layer nested `1fr 2fr 1fr` CSS Grid + three-way
/// equal `flex_grow: 1` Flexbox layout (both Row and Column, plus nested Grid
/// inside middle Flex child, shifted by a non-trivial fractional/odd sidebar
/// offset) across `scale_factor` in `[1.25, 1.5, 2.0, 3.0]`.
fn verify_hidpi_nested_closure_for_viewport(
  vw : Double,
  vh : Double,
  pad : Double,
) -> Unit raise {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let engine = @layout.LayoutEngine::new(rt, wire_initial_capacity=8192)
  let measurer = @layout.VirtualTextMeasurer::new(strict_abort=true)

  // Layer 0: Outer Flex(Row) with an odd-width left offset rail (37.0px) + main flex_grow: 1 pane.
  // This forces nested Grid & Flex containers to sit at non-integer physical origins at 1.25x/1.5x.
  let root = engine.create_node(
    style=@layout.flex_row()
      .with_size(@layout.px(vw), @layout.px(vh))
      .with_padding(@layout.edges_uniform(pad))
      .with_align_items(@layout.AlignItems::Stretch),
    user_tag=1UL,
    owner=scope,
  )
  let offset_rail = engine.create_node(
    style=@layout.block_style().with_width(@layout.px(37.0)),
    user_tag=2UL,
    owner=scope,
  )

  // Layer 1: 3x3 CSS Grid (`1fr 2fr 1fr` cols x `1fr 2fr 1fr` rows) filling remaining space
  let outer_grid = engine.create_node(
    style=@layout.grid_style(
        columns=[@layout.fr(1.0), @layout.fr(2.0), @layout.fr(1.0)],
        rows=[@layout.fr(1.0), @layout.fr(2.0), @layout.fr(1.0)],
      )
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0))
      .with_padding(@layout.edges_uniform(pad)),
    user_tag=3UL,
    owner=scope,
  )

  // 9 Grid cells in row-major order:
  // (0,0) block, (0,1) horizontal 3-way flex_grow:1, (0,2) block
  // (1,0) vertical 3-way flex_grow:1, (1,1) horizontal 3-way flex_grow:1 containing nested 1fr 2fr 1fr Grid, (1,2) block
  // (2,0) block, (2,1) block, (2,2) block
  let g00 = engine.create_node(
    style=@layout.block_style(),
    user_tag=10UL,
    owner=scope,
  )
  let g01_flex_row = engine.create_node(
    style=@layout.flex_row()
      .with_padding(@layout.edges_uniform(pad))
      .with_align_items(@layout.AlignItems::Stretch),
    user_tag=11UL,
    owner=scope,
  )
  let g02 = engine.create_node(
    style=@layout.block_style(),
    user_tag=12UL,
    owner=scope,
  )

  let g10_flex_col = engine.create_node(
    style=@layout.flex_column()
      .with_padding(@layout.edges_uniform(pad))
      .with_align_items(@layout.AlignItems::Stretch),
    user_tag=13UL,
    owner=scope,
  )
  let g11_flex_row = engine.create_node(
    style=@layout.flex_row().with_align_items(@layout.AlignItems::Stretch),
    user_tag=14UL,
    owner=scope,
  )
  let g12 = engine.create_node(
    style=@layout.block_style(),
    user_tag=15UL,
    owner=scope,
  )

  let g20 = engine.create_node(
    style=@layout.block_style(),
    user_tag=16UL,
    owner=scope,
  )
  let g21 = engine.create_node(
    style=@layout.block_style(),
    user_tag=17UL,
    owner=scope,
  )
  let g22 = engine.create_node(
    style=@layout.block_style(),
    user_tag=18UL,
    owner=scope,
  )

  // Layer 2A: 3 equal flex_grow: 1 horizontal children inside g01 (2fr column)
  let row_f0 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=20UL,
    owner=scope,
  )
  let row_f1 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=21UL,
    owner=scope,
  )
  let row_f2 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=22UL,
    owner=scope,
  )
  ignore(engine.set_children(g01_flex_row, [row_f0, row_f1, row_f2]))

  // Layer 2B: 3 equal flex_grow: 1 vertical children inside g10 (2fr row)
  let col_f0 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=30UL,
    owner=scope,
  )
  let col_f1 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=31UL,
    owner=scope,
  )
  let col_f2 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=32UL,
    owner=scope,
  )
  ignore(engine.set_children(g10_flex_col, [col_f0, col_f1, col_f2]))

  // Layer 2C -> Layer 3: Inside g11 (`2fr x 2fr` center cell), a 3-way equal
  // `flex_grow: 1` Flex(Row) whose middle child is ITSELF a `1fr 2fr 1fr` Grid!
  let mid_f0 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=40UL,
    owner=scope,
  )
  let mid_f1_inner_grid = engine.create_node(
    style=@layout.grid_style(
        columns=[@layout.fr(1.0), @layout.fr(2.0), @layout.fr(1.0)],
        rows=[@layout.fr(1.0), @layout.fr(2.0), @layout.fr(1.0)],
      )
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=41UL,
    owner=scope,
  )
  let mid_f2 = engine.create_node(
    style=@layout.block_style()
      .with_flex_grow(1.0)
      .with_flex_basis(@layout.px(0.0)),
    user_tag=42UL,
    owner=scope,
  )
  let inner_cells : Array[@layout.LayoutNodeId] = []
  for k = 0; k < 9; k = k + 1 {
    inner_cells.push(
      engine.create_node(
        style=@layout.block_style(),
        user_tag=50UL + k.to_uint64(),
        owner=scope,
      ),
    )
  }
  ignore(engine.set_children(mid_f1_inner_grid, inner_cells))
  ignore(engine.set_children(g11_flex_row, [mid_f0, mid_f1_inner_grid, mid_f2]))

  ignore(
    engine.set_children(outer_grid, [
      g00, g01_flex_row, g02, g10_flex_col, g11_flex_row, g12, g20, g21, g22,
    ]),
  )
  ignore(engine.set_children(root, [offset_rail, outer_grid]))

  // Test all 4 scale factors via scale_factor hot-switching on the same engine
  // (plus return to 1.25x to test round-trip realignment consistency)
  let scale_seq = [1.25, 1.5, 2.0, 3.0, 1.25]
  let mut first_125_frames : Array[@layout.LayoutFrame] = []
  for step = 0; step < scale_seq.length(); step = step + 1 {
    let sf = scale_seq[step]
    let (res, wire) = engine.compute_wire(
      root,
      @layout.AvailableSpace::definite(vw),
      @layout.AvailableSpace::definite(vh),
      measurer,
      scale_factor=sf,
    )
    assert_eq(@layout.decode_patches(wire), res.patches)

    let f_root = engine.committed_frame(root).unwrap()
    let f_rail = engine.committed_frame(offset_rail).unwrap()
    let f_grid = engine.committed_frame(outer_grid).unwrap()
    assert_phys_integer(f_root.rect().width(), sf)
    assert_phys_integer(f_root.rect().height(), sf)

    // Layer 0: offset_rail + outer_grid seamlessly tile root inner width
    assert_seamless_row(
      f_root,
      0.0,
      [f_rail, f_grid],
      sf,
      pad,
      f_root.rect().height() - pad,
    )

    // Layer 1: 3x3 outer Grid rows & columns seamlessly tile outer_grid inner box
    let grid_ox = f_grid.rect().x()
    let grid_oy = f_grid.rect().y()
    let fg00 = engine.committed_frame(g00).unwrap()
    let fg01 = engine.committed_frame(g01_flex_row).unwrap()
    let fg02 = engine.committed_frame(g02).unwrap()
    let fg10 = engine.committed_frame(g10_flex_col).unwrap()
    let fg11 = engine.committed_frame(g11_flex_row).unwrap()
    let fg12 = engine.committed_frame(g12).unwrap()
    let fg20 = engine.committed_frame(g20).unwrap()
    let fg21 = engine.committed_frame(g21).unwrap()
    let fg22 = engine.committed_frame(g22).unwrap()

    // Check all 3 rows horizontally
    assert_seamless_row(
      f_grid,
      grid_ox,
      [fg00, fg01, fg02],
      sf,
      fg00.rect().y(),
      fg00.rect().y() + fg00.rect().height(),
    )
    assert_seamless_row(
      f_grid,
      grid_ox,
      [fg10, fg11, fg12],
      sf,
      fg10.rect().y(),
      fg10.rect().y() + fg10.rect().height(),
    )
    assert_seamless_row(
      f_grid,
      grid_ox,
      [fg20, fg21, fg22],
      sf,
      fg20.rect().y(),
      fg20.rect().y() + fg20.rect().height(),
    )

    // Check all 3 columns vertically
    assert_seamless_col(
      f_grid,
      grid_oy,
      [fg00, fg10, fg20],
      sf,
      fg00.rect().x(),
      fg00.rect().x() + fg00.rect().width(),
    )
    assert_seamless_col(
      f_grid,
      grid_oy,
      [fg01, fg11, fg21],
      sf,
      fg01.rect().x(),
      fg01.rect().x() + fg01.rect().width(),
    )
    assert_seamless_col(
      f_grid,
      grid_oy,
      [fg02, fg12, fg22],
      sf,
      fg02.rect().x(),
      fg02.rect().x() + fg02.rect().width(),
    )

    // Layer 2A: Three-way equal flex_grow: 1 horizontal row inside g01
    let g01_ox = grid_ox + fg01.rect().x()
    assert_seamless_row(
      fg01,
      g01_ox,
      [
        engine.committed_frame(row_f0).unwrap(),
        engine.committed_frame(row_f1).unwrap(),
        engine.committed_frame(row_f2).unwrap(),
      ],
      sf,
      pad,
      fg01.rect().height() - pad,
    )

    // Layer 2B: Three-way equal flex_grow: 1 vertical column inside g10
    let g10_oy = grid_oy + fg10.rect().y()
    assert_seamless_col(
      fg10,
      g10_oy,
      [
        engine.committed_frame(col_f0).unwrap(),
        engine.committed_frame(col_f1).unwrap(),
        engine.committed_frame(col_f2).unwrap(),
      ],
      sf,
      pad,
      fg10.rect().width() - pad,
    )

    // Layer 2C: Three-way equal flex_grow: 1 horizontal row inside g11
    let g11_ox = grid_ox + fg11.rect().x()
    let g11_oy = grid_oy + fg11.rect().y()
    let f_mf0 = engine.committed_frame(mid_f0).unwrap()
    let f_mf1 = engine.committed_frame(mid_f1_inner_grid).unwrap()
    let f_mf2 = engine.committed_frame(mid_f2).unwrap()
    assert_seamless_row(
      fg11,
      g11_ox,
      [f_mf0, f_mf1, f_mf2],
      sf,
      0.0,
      fg11.rect().height(),
    )

    // Layer 3: Deeply nested 3x3 `1fr 2fr 1fr` Grid inside the middle `flex_grow: 1` child
    let ig_ox = g11_ox + f_mf1.rect().x()
    let ig_oy = g11_oy + f_mf1.rect().y()
    let ic : Array[@layout.LayoutFrame] = []
    for cid in inner_cells {
      ic.push(engine.committed_frame(cid).unwrap())
    }
    for row = 0; row < 3; row = row + 1 {
      let r0 = ic[row * 3]
      let r1 = ic[row * 3 + 1]
      let r2 = ic[row * 3 + 2]
      assert_seamless_row(
        f_mf1,
        ig_ox,
        [r0, r1, r2],
        sf,
        r0.rect().y(),
        r0.rect().y() + r0.rect().height(),
      )
    }
    for col = 0; col < 3; col = col + 1 {
      let c0 = ic[col]
      let c1 = ic[3 + col]
      let c2 = ic[6 + col]
      assert_seamless_col(
        f_mf1,
        ig_oy,
        [c0, c1, c2],
        sf,
        c0.rect().x(),
        c0.rect().x() + c0.rect().width(),
      )
    }

    if step == 0 {
      first_125_frames = [
        f_root,
        f_grid,
        fg00,
        fg01,
        fg02,
        f_mf0,
        f_mf1,
        f_mf2,
        ic[0],
        ic[4],
        ic[8],
      ]
    } else if step == scale_seq.length() - 1 {
      let returned_125_frames = [
        f_root,
        f_grid,
        fg00,
        fg01,
        fg02,
        f_mf0,
        f_mf1,
        f_mf2,
        ic[0],
        ic[4],
        ic[8],
      ]
      assert_eq(returned_125_frames, first_125_frames)
    }
  }

  scope.dispose()
  ignore(engine.release_retired_shaped_texts(measurer))
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_eq(measurer.active_shaped_count(), 0)
  measurer.assert_clean()
}

///|
test "req-06: high-DPI 1.25x/1.5x/2.0x/3.0x seamless pixel-grid closure across nested 1fr 2fr 1fr Grid and 3-way Flex" {
  // Odd integer viewports + half-pixel ULP cliff viewports + non-divisible fractional
  // viewports, with 0px / 4px / 8px scale-common-multiple paddings (N-01) so both
  // sibling edges and parent inner boundaries close with zero 1px gaps or overflows.
  verify_hidpi_nested_closure_for_viewport(117.0, 111.0, 0.0)
  verify_hidpi_nested_closure_for_viewport(333.0, 221.0, 0.0)
  verify_hidpi_nested_closure_for_viewport(415.0, 317.0, 4.0)
  verify_hidpi_nested_closure_for_viewport(799.0, 503.0, 8.0)
  verify_hidpi_nested_closure_for_viewport(517.3, 389.7, 4.0)
}

///|
test "req-07: 5,000+ node strict O(|delta_layout|) RelayoutBoundary pruning, wire round-trip, and RxList splice/reorder" {
  let rt = @delta.Runtime::new()
  let root_scope = rt.create_scope()
  // Large initial wire buffer to test steady-state zero WireEncoder reallocations
  // across incremental updates after initial cold frame.
  let engine = @layout.LayoutEngine::new(rt, wire_initial_capacity=65536)
  let measurer = @layout.VirtualTextMeasurer::new(strict_abort=true)

  let panel_count : Int32 = 260
  let target_idx : Int32 = 137

  let root = engine.create_node(
    style=@layout.flex_row()
      .with_flex_wrap(@layout.FlexWrap::Wrap)
      .with_size(@layout.px(1200.0), @layout.px(9000.0))
      .with_align_items(@layout.AlignItems::FlexStart)
      .with_align_content(@layout.AlignContent::FlexStart),
    user_tag=1UL,
    owner=root_scope,
  )

  let target_text_atom = root_scope.with_scope(() => {
    @delta.atom(rt, "Target Panel Title")
  })
  let target_height_atom = root_scope.with_scope(() => @delta.atom(rt, 16.0))
  let target_height_computed = root_scope.with_scope(() => {
    @delta.computed(rt, () => target_height_atom.get() + 4.0)
  })
  let target_rx_list : @delta.RxList[@layout.LayoutNodeId] = root_scope.with_scope(() => {
      @delta.rx_list_empty(rt)
    },
  )

  let mut target_panel = root
  let mut target_right_col = root
  let mut target_title_leaf = root
  let mut target_sized_box = root
  let mut next_tag : UInt64 = 100UL

  let panels : Array[@layout.LayoutNodeId] = Array(capacity=panel_count)
  for p = 0; p < panel_count; p = p + 1 {
    // Each panel is a 20-node fixed-size Overflow::Scroll RelayoutBoundary:
    // 1 (panel Grid) + 3 (header Flex + title Text + badge Block)
    // + 4 (left Block + 2 boxes + 1 text) + 12 (right Flex + 11 children) = 20 nodes.
    let panel = engine.create_node(
      style=@layout.grid_style(columns=[@layout.fr(1.0), @layout.fr(1.0)], rows=[
          @layout.track_px(32.0),
          @layout.fr(1.0),
        ])
        .with_size(@layout.px(240.0), @layout.px(160.0))
        .with_overflow(@layout.OverflowAxes::both(@layout.Overflow::Scroll))
        .with_padding(@layout.edges_uniform(4.0)),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL

    let header = engine.create_node(
      style=@layout.flex_row()
        .with_grid_placement(
          @layout.GridPlacement::new(
            row_start=@layout.GridLine::index(1),
            row_end=@layout.GridLine::index(2),
            column_start=@layout.GridLine::index(1),
            column_end=@layout.GridLine::index(3),
          ),
        )
        .with_align_items(@layout.AlignItems::Center)
        .with_column_gap(@layout.lp_px(4.0)),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL

    let title = engine.create_text_node(
      "Panel",
      text_style=@layout.TextStyle::new(font_size=12.0),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL

    let badge = engine.create_node(
      style=@layout.block_style().with_size(@layout.px(24.0), @layout.px(16.0)),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL
    ignore(engine.set_children(header, [title, badge]))

    let left_col = engine.create_node(
      style=@layout.block_style().with_row_gap(@layout.lp_px(2.0)),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL

    let left_b1 = engine.create_node(
      style=@layout.block_style().with_height(@layout.px(20.0)),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL
    let left_b2 = engine.create_node(
      style=@layout.block_style().with_height(@layout.px(18.0)),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL
    let left_txt = engine.create_text_node(
      "Meta",
      text_style=@layout.TextStyle::new(font_size=12.0),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL
    ignore(engine.set_children(left_col, [left_b1, left_b2, left_txt]))

    let right_col = engine.create_node(
      style=@layout.flex_column().with_row_gap(@layout.lp_px(2.0)),
      user_tag=next_tag,
      owner=root_scope,
    )
    next_tag = next_tag + 1UL

    let right_items : Array[@layout.LayoutNodeId] = Array(capacity=11)
    for k = 0; k < 11; k = k + 1 {
      let item = if k % 4 == 0 {
        engine.create_text_node(
          "Row",
          text_style=@layout.TextStyle::new(font_size=10.0),
          user_tag=next_tag,
          owner=root_scope,
        )
      } else {
        engine.create_node(
          style=@layout.block_style().with_height(
            @layout.px(10.0 + k.to_double()),
          ),
          user_tag=next_tag,
          owner=root_scope,
        )
      }
      next_tag = next_tag + 1UL
      right_items.push(item)
    }

    if p == target_idx {
      target_panel = panel
      target_right_col = right_col
      target_title_leaf = title
      target_sized_box = left_b1
      assert_true(
        engine.bind_text(title, fn() {
          (target_text_atom.get(), @layout.TextStyle::new(font_size=12.0))
        }),
      )
      assert_true(
        engine.bind_style(left_b1, fn() {
          @layout.block_style().with_height(
            @layout.px(target_height_computed.get()),
          )
        }),
      )
      target_rx_list.push_all(right_items)
      assert_true(engine.bind_children(right_col, target_rx_list))
    } else {
      ignore(engine.set_children(right_col, right_items))
      // Also attach a reactive binding on every 20th non-target panel to ensure
      // reactive graph presence across the tree does not cause O(N) churn.
      if p % 20 == 0 {
        let local_atom = root_scope.with_scope(() => @delta.atom(rt, 18.0))
        assert_true(
          engine.bind_style(left_b2, fn() {
            @layout.block_style().with_height(@layout.px(local_atom.get()))
          }),
        )
      }
    }

    ignore(engine.set_children(panel, [header, left_col, right_col]))
    panels.push(panel)
  }
  ignore(engine.set_children(root, panels))

  // Verify tree size >= 5,000 nodes (260 * 20 + 1 = 5,201)
  assert_eq(engine.node_count(), 5201)
  assert_true(engine.node_count() >= 5000)

  // --- Frame 1: Cold full solve ---
  let (res_cold, wire_cold) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(1200.0),
    @layout.AvailableSpace::definite(9000.0),
    measurer,
  )
  assert_eq(res_cold.patches.length(), 5201)
  assert_eq(@layout.decode_patches(wire_cold), res_cold.patches)
  assert_true(engine.is_relayout_boundary(target_panel))
  let steady_reallocs = engine.wire_encoder_reallocation_count()

  // --- (a) Static rerun: 0 visited nodes, 0 patches, 0 wire reallocations ---
  let (res_static, wire_static) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(1200.0),
    @layout.AvailableSpace::definite(9000.0),
    measurer,
  )
  assert_eq(res_static.stats.visited_nodes, 0)
  assert_eq(res_static.patches.length(), 0)
  assert_eq(@layout.decode_patches(wire_static), res_static.patches)
  assert_eq(engine.wire_encoder_reallocation_count(), steady_reallocs)

  // --- (b1) Mutate single leaf text Atom inside 20-node RelayoutBoundary ---
  target_text_atom.set("Updated 🚀 Title")
  assert_false(engine.is_dirty(root))
  assert_true(engine.is_dirty(target_panel))
  let (res_txt, wire_txt) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(1200.0),
    @layout.AvailableSpace::definite(9000.0),
    measurer,
  )
  assert_true(res_txt.stats.visited_nodes > 0)
  assert_true(res_txt.stats.visited_nodes < 50)
  assert_true(
    res_txt.stats.visited_nodes + res_txt.stats.layout_cache_hits < 50,
  )
  assert_true(res_txt.patches.length() > 0)
  assert_eq(@layout.decode_patches(wire_txt), res_txt.patches)
  let txt_view = engine.encode_patches_view(res_txt.patches)
  assert_eq(@layout.decode_patches_array_view(txt_view), res_txt.patches)
  assert_eq(engine.wire_encoder_reallocation_count(), steady_reallocs)
  assert_eq(engine.text(target_title_leaf), Some("Updated 🚀 Title"))

  // --- (b2) Mutate single leaf size Atom (via Computed) inside RelayoutBoundary ---
  target_height_atom.set(30.0)
  assert_false(engine.is_dirty(root))
  assert_true(engine.is_dirty(target_panel))
  let (res_sz, wire_sz) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(1200.0),
    @layout.AvailableSpace::definite(9000.0),
    measurer,
  )
  assert_true(res_sz.stats.visited_nodes > 0)
  assert_true(res_sz.stats.visited_nodes < 50)
  assert_true(res_sz.stats.visited_nodes + res_sz.stats.layout_cache_hits < 50)
  assert_true(res_sz.patches.length() > 0)
  assert_eq(@layout.decode_patches(wire_sz), res_sz.patches)
  assert_eq(engine.wire_encoder_reallocation_count(), steady_reallocs)
  parity_assert_near(
    engine.committed_frame(target_sized_box).unwrap().rect().height(),
    34.0,
    eps=1.0e-6,
  )

  // --- (c1) RxList splice (remove 2 old items, insert 2 new items) inside RelayoutBoundary ---
  let new_splice_box = engine.create_node(
    style=@layout.block_style().with_height(@layout.px(22.0)),
    user_tag=990001UL,
    owner=root_scope,
  )
  let new_splice_txt = engine.create_text_node(
    "Spliced ✨",
    text_style=@layout.TextStyle::new(font_size=11.0),
    user_tag=990002UL,
    owner=root_scope,
  )
  let spliced_out = target_rx_list.splice(1, 2, inserted=[
    new_splice_box, new_splice_txt,
  ])
  assert_eq(spliced_out.length(), 2)
  // Destroy one spliced-out node eagerly and leave the other detached-then-cleaned
  // to verify both eager removal and detached-committed cleanup produce Remove < Upsert.
  assert_true(engine.remove_node(spliced_out[0]))
  assert_false(engine.is_dirty(root))
  assert_true(engine.is_dirty(target_panel))

  let (res_splice, wire_splice) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(1200.0),
    @layout.AvailableSpace::definite(9000.0),
    measurer,
  )
  assert_true(res_splice.stats.visited_nodes > 0)
  assert_true(res_splice.stats.visited_nodes < 50)
  // Cache hits remain bounded by the ~20-node local panel (strictly << 260 panels at root)
  assert_true(res_splice.stats.layout_cache_hits < 100)
  let (splice_removes, splice_upserts) = assert_removes_before_upserts(
    res_splice.patches,
  )
  assert_eq(splice_removes, 2)
  assert_true(splice_upserts >= 2)
  assert_eq(@layout.decode_patches(wire_splice), res_splice.patches)
  let splice_hdr = @layout.decode_header(wire_splice)
  assert_eq(splice_hdr.remove_count(), splice_removes)
  assert_eq(splice_hdr.upsert_count(), splice_upserts)
  assert_eq(engine.wire_encoder_reallocation_count(), steady_reallocs)
  assert_true(engine.committed_frame(new_splice_box) is Some(_))
  assert_true(engine.committed_frame(new_splice_txt) is Some(_))
  assert_true(engine.committed_frame(spliced_out[1]) is None)
  // Clean up the detached node as well
  assert_true(engine.remove_node(spliced_out[1]))

  // --- (c2) RxList reorder inside RelayoutBoundary ---
  let before_0 = engine.child_at(target_right_col, 0).unwrap()
  let before_4 = engine.child_at(target_right_col, 4).unwrap()
  let y_before_0 = engine.committed_frame(before_0).unwrap().rect().y()
  let y_before_4 = engine.committed_frame(before_4).unwrap().rect().y()
  assert_true(y_before_0 < y_before_4)

  target_rx_list.reorder([(0, 4), (4, 0), (1, 3), (3, 1)])
  assert_false(engine.is_dirty(root))
  assert_true(engine.is_dirty(target_panel))
  let (res_reorder, wire_reorder) = engine.compute_wire(
    root,
    @layout.AvailableSpace::definite(1200.0),
    @layout.AvailableSpace::definite(9000.0),
    measurer,
  )
  assert_true(res_reorder.stats.visited_nodes > 0)
  assert_true(res_reorder.stats.visited_nodes < 50)
  assert_true(res_reorder.stats.layout_cache_hits < 100)
  let (_, reorder_upserts) = assert_removes_before_upserts(res_reorder.patches)
  assert_true(reorder_upserts >= 4)
  assert_eq(@layout.decode_patches(wire_reorder), res_reorder.patches)
  assert_eq(engine.wire_encoder_reallocation_count(), steady_reallocs)
  assert_eq(engine.child_at(target_right_col, 0), Some(before_4))
  assert_eq(engine.child_at(target_right_col, 4), Some(before_0))
  let y_after_0 = engine.committed_frame(before_0).unwrap().rect().y()
  let y_after_4 = engine.committed_frame(before_4).unwrap().rect().y()
  assert_true(y_after_4 < y_after_0)

  // --- (c3) Batched RxList splice + reorder in a single frame ---
  let mut batched_removed : Array[@layout.LayoutNodeId] = []
  @delta.batch(rt, fn() {
    batched_removed = target_rx_list.splice(5, 1)
    target_rx_list.reorder([(0, 2), (2, 1), (1, 0)])
  })
  assert_eq(batched_removed.length(), 1)
  assert_true(engine.remove_node(batched_removed[0]))
  assert_false(engine.is_dirty(root))
  assert_true(engine.is_dirty(target_panel))

  let (res_batch, wire_batch) = engine.compute_wire_view(
    root,
    @layout.AvailableSpace::definite(1200.0),
    @layout.AvailableSpace::definite(9000.0),
    measurer,
  )
  assert_true(res_batch.stats.visited_nodes > 0)
  assert_true(res_batch.stats.visited_nodes < 50)
  assert_true(res_batch.stats.layout_cache_hits < 100)
  let (batch_removes, batch_upserts) = assert_removes_before_upserts(
    res_batch.patches,
  )
  assert_eq(batch_removes, 1)
  assert_true(batch_upserts >= 2)
  assert_eq(@layout.decode_patches_array_view(wire_batch), res_batch.patches)
  assert_eq(engine.wire_encoder_reallocation_count(), steady_reallocs)

  // --- Clean full teardown & triple diagnostics zero check ---
  root_scope.dispose()
  ignore(engine.release_retired_shaped_texts(measurer))
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_eq(measurer.active_shaped_count(), 0)
  measurer.assert_clean()
}

///|
/// Deterministic xorshift32 PRNG for reproducible 3-target stress loops.
priv struct XorShift32 {
  mut state : UInt32
}

///|
fn XorShift32::new(seed : UInt32) -> XorShift32 {
  { state: if seed == 0U { 0x9E3779B9U } else { seed }, }
}

///|
fn XorShift32::next_u32(self : XorShift32) -> UInt32 {
  let mut x = self.state
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  self.state = x
  x
}

///|
fn XorShift32::next_mod(self : XorShift32, bound : Int32) -> Int32 {
  (self.next_u32() % bound.reinterpret_as_uint()).reinterpret_as_int()
}

///|
fn stress_display_for_code(code : Int32) -> @layout.Display {
  match code % 4 {
    0 => @layout.Display::Flex
    1 => @layout.Display::Grid
    2 => @layout.Display::Block
    _ => @layout.Display::None
  }
}

///|
fn stress_container_style(
  code : Int32,
  width : Double,
  pad : Double,
) -> @layout.BoxStyle {
  match stress_display_for_code(code) {
    @layout.Display::Flex =>
      @layout.flex_row()
      .with_flex_wrap(@layout.FlexWrap::Wrap)
      .with_width(@layout.px(width))
      .with_padding(@layout.edges_uniform(pad))
      .with_gap(@layout.lp_px(4.0), @layout.lp_px(4.0))
    @layout.Display::Grid =>
      @layout.grid_style(columns=[@layout.fr(1.0), @layout.fr(2.0)])
      .with_width(@layout.px(width))
      .with_padding(@layout.edges_uniform(pad))
      .with_gap(@layout.lp_px(4.0), @layout.lp_px(4.0))
    @layout.Display::Block =>
      @layout.block_style()
      .with_width(@layout.px(width))
      .with_padding(@layout.edges_uniform(pad))
      .with_row_gap(@layout.lp_px(4.0))
    @layout.Display::None =>
      @layout.block_style().with_display(@layout.Display::None)
  }
}

///|
fn stress_text_sample(idx : Int32) -> String {
  match idx % 6 {
    0 => "Alpha"
    1 => "布局 🚀"
    2 => "Grid ↔ Flex"
    3 => "CJK 测试 🎉✨"
    4 => "Longer wrapped paragraph content for cache churn"
    _ => "End 🔥"
  }
}

///|
test "req-08: 2,000+ round Perceus, @delta OwnerScope, Display flip, RxList, and ShapedTextId triple zero-leak stress gate" {
  let rt = @delta.Runtime::new()
  let engine = @layout.LayoutEngine::new(rt, wire_initial_capacity=8192)
  let measurer = @layout.VirtualTextMeasurer::new(strict_abort=true)
  let rng = XorShift32::new(0xCAFEBABEU)
  let scales = [1.25, 1.5, 2.0, 3.0]

  // Part A: 1,024 standalone OwnerScope rounds (mixed manual remove_node + OwnerScope::dispose)
  // Part B: 1,024 nested child-scope rounds mounted inside a persistent host container
  // Total = 2,048 rounds (>= 2,000).
  let part_a_rounds : Int32 = 1024
  let part_b_rounds : Int32 = 1024

  // --- Part A: Standalone root OwnerScope rounds ---
  for r = 0; r < part_a_rounds; r = r + 1 {
    let scope = rt.create_scope()
    let disp_atom = scope.with_scope(() => @delta.atom(rt, rng.next_mod(4)))
    let width_atom = scope.with_scope(() => {
      @delta.atom(rt, 240.0 + rng.next_mod(120).to_double())
    })
    let pad_comp = scope.with_scope(() => {
      @delta.computed(rt, () => if width_atom.get() > 300.0 { 8.0 } else { 4.0 })
    })
    let text_atom = scope.with_scope(() => {
      @delta.atom(rt, stress_text_sample(rng.next_mod(6)))
    })

    let root = engine.create_node(
      style=@layout.flex_column().with_size(
        @layout.px(400.0),
        @layout.px(300.0),
      ),
      user_tag=1000UL + r.to_uint64(),
      owner=scope,
    )
    let container = engine.create_node(
      style=stress_container_style(disp_atom.get(), width_atom.get(), 4.0),
      user_tag=2000UL + r.to_uint64(),
      owner=scope,
    )
    assert_true(
      engine.bind_style(container, fn() {
        stress_container_style(
          disp_atom.get(),
          width_atom.get(),
          pad_comp.get(),
        )
      }),
    )

    let leaf_text = engine.create_text_node(
      text_atom.get(),
      text_style=@layout.TextStyle::new(font_size=14.0),
      user_tag=3000UL + r.to_uint64(),
      owner=scope,
    )
    assert_true(
      engine.bind_text(leaf_text, fn() {
        (text_atom.get(), @layout.TextStyle::new(font_size=14.0))
      }),
    )

    let box_a = engine.create_node(
      style=@layout.block_style().with_size(@layout.px(60.0), @layout.px(24.0)),
      user_tag=4000UL + r.to_uint64(),
      owner=scope,
    )
    let box_b = engine.create_text_node(
      "Static 🧭",
      text_style=@layout.TextStyle::new(font_size=12.0),
      user_tag=5000UL + r.to_uint64(),
      owner=scope,
    )
    let child_list = scope.with_scope(() => {
      @delta.rx_list(rt, [leaf_text, box_a, box_b])
    })
    assert_true(engine.bind_children(container, child_list))
    assert_true(engine.append_child(root, container))

    let sf = scales[r % 4]
    let (res1, view1) = engine.compute_wire_view(
      root,
      @layout.AvailableSpace::definite(400.0),
      @layout.AvailableSpace::definite(300.0),
      measurer,
      scale_factor=sf,
    )
    assert_eq(@layout.decode_patches_array_view(view1), res1.patches)

    // High-frequency Display flip (Flex <-> Grid <-> Block <-> None), text/size flips,
    // and deterministic RxList splice + reorder
    disp_atom.set((disp_atom.get() + 1) % 4)
    width_atom.set(220.0 + rng.next_mod(160).to_double())
    text_atom.set(stress_text_sample(rng.next_mod(6)))

    let extra_text = engine.create_text_node(
      stress_text_sample(rng.next_mod(6)),
      text_style=@layout.TextStyle::new(font_size=16.0),
      user_tag=6000UL + r.to_uint64(),
      owner=scope,
    )
    let spliced = child_list.splice(1, 1, inserted=[extra_text])
    if r % 2 == 0 && spliced.length() > 0 {
      ignore(engine.remove_node(spliced[0]))
    }
    child_list.reorder([(0, 2), (2, 1), (1, 0)])

    let (res2, view2) = engine.compute_wire_view(
      root,
      @layout.AvailableSpace::definite(400.0),
      @layout.AvailableSpace::definite(300.0),
      measurer,
      scale_factor=sf,
    )
    assert_eq(@layout.decode_patches_array_view(view2), res2.patches)
    ignore(assert_removes_before_upserts(res2.patches))

    // Second flip to guarantee Display::None <-> visible round-trips
    disp_atom.set(if r % 2 == 0 { 3 } else { rng.next_mod(3) })
    text_atom.set(stress_text_sample(rng.next_mod(6)))
    let res3 = engine.compute(root, 400.0, 300.0, measurer, scale_factor=sf)
    ignore(assert_removes_before_upserts(res3.patches))

    // Mixed teardown paths:
    match r % 3 {
      0 => {
        // Early manual remove_node of leaf + container before scope.dispose()
        ignore(engine.remove_node(leaf_text))
        ignore(engine.remove_node(container))
        scope.dispose()
        // Run compute on dead root to exercise dead-root cleanup + retirement drain
        let res_dead = engine.compute(root, 400.0, 300.0, measurer)
        ignore(assert_removes_before_upserts(res_dead.patches))
      }
      1 => {
        // Early manual remove_node of root while descendants are still owned by scope
        ignore(engine.remove_node(root))
        scope.dispose()
        ignore(engine.release_retired_shaped_texts(measurer))
      }
      _ => {
        // Pure scope.dispose() cascade teardown
        scope.dispose()
        let res_dead = engine.compute(root, 400.0, 300.0, measurer)
        ignore(assert_removes_before_upserts(res_dead.patches))
      }
    }

    if (r + 1) % 256 == 0 {
      assert_true(engine.diagnostics().is_clean())
      assert_true(rt.diagnostics().is_clean())
      assert_eq(measurer.active_shaped_count(), 0)
      measurer.assert_clean()
    }
  }

  // --- Part B: 1,024 nested child-scope rounds mounted under a persistent host ---
  let host_scope = rt.create_scope()
  let host_root = engine.create_node(
    style=@layout.flex_column()
      .with_size(@layout.px(480.0), @layout.px(360.0))
      .with_padding(@layout.edges_uniform(8.0)),
    user_tag=777777UL,
    owner=host_scope,
  )
  let host_slots = host_scope.with_scope(() => @delta.rx_list_empty(rt))
  assert_true(engine.bind_children(host_root, host_slots))
  ignore(engine.compute(host_root, 480.0, 360.0, measurer))

  for r = 0; r < part_b_rounds; r = r + 1 {
    let child_scope = host_scope.with_scope(() => rt.create_scope())
    let mode_atom = child_scope.with_scope(() => @delta.atom(rt, r % 4))
    let txt_atom = child_scope.with_scope(() => {
      @delta.atom(rt, stress_text_sample(rng.next_mod(6)))
    })

    let card = engine.create_node(
      style=stress_container_style(mode_atom.get(), 420.0, 4.0),
      user_tag=80000UL + r.to_uint64(),
      owner=child_scope,
    )
    assert_true(
      engine.bind_style(card, fn() {
        stress_container_style(mode_atom.get(), 420.0, 4.0)
      }),
    )
    let c_txt = engine.create_text_node(
      txt_atom.get(),
      text_style=@layout.TextStyle::new(font_size=14.0),
      user_tag=90000UL + r.to_uint64(),
      owner=child_scope,
    )
    assert_true(
      engine.bind_text(c_txt, fn() {
        (txt_atom.get(), @layout.TextStyle::new(font_size=14.0))
      }),
    )
    let c_box = engine.create_node(
      style=@layout.block_style().with_size(@layout.px(80.0), @layout.px(20.0)),
      user_tag=95000UL + r.to_uint64(),
      owner=child_scope,
    )
    let inner_list = child_scope.with_scope(() => {
      @delta.rx_list(rt, [c_txt, c_box])
    })
    assert_true(engine.bind_children(card, inner_list))

    // Mount into persistent host_root via RxList
    host_slots.push(card)
    let (res_mount, view_mount) = engine.compute_wire_view(
      host_root,
      @layout.AvailableSpace::definite(480.0),
      @layout.AvailableSpace::definite(360.0),
      measurer,
    )
    assert_eq(@layout.decode_patches_array_view(view_mount), res_mount.patches)

    // Mutate Display, text, and inner RxList while mounted
    mode_atom.set((mode_atom.get() + 1) % 4)
    txt_atom.set(stress_text_sample(rng.next_mod(6)))
    inner_list.swap(0, 1)
    let res_flip = engine.compute(host_root, 480.0, 360.0, measurer)
    ignore(assert_removes_before_upserts(res_flip.patches))

    // Unmount via mixed paths
    if r % 2 == 0 {
      ignore(host_slots.pop())
      ignore(engine.remove_node(c_txt))
      child_scope.dispose()
    } else {
      child_scope.dispose()
      host_slots.clear()
    }
    let res_unmount = engine.compute(host_root, 480.0, 360.0, measurer)
    ignore(assert_removes_before_upserts(res_unmount.patches))

    if (r + 1) % 256 == 0 {
      // Only persistent host_root remains alive; zero active shaped texts!
      assert_eq(engine.node_count(), 1)
      assert_eq(measurer.active_shaped_count(), 0)
      measurer.assert_no_invalid_releases()
    }
  }

  // Final teardown of persistent host_scope -> full triple diagnostics clean
  host_scope.dispose()
  ignore(engine.release_retired_shaped_texts(measurer))
  assert_true(engine.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_eq(measurer.active_shaped_count(), 0)
  measurer.assert_clean()
}
