///|
test "workspace smoke check with @delta runtime" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  scope.with_scope(() => {
    let width = @delta.atom(rt, 120.0)
    assert_eq(width.peek(), 120.0)
  })
  scope.dispose()
  assert_eq(@layout.version(), "0.1.0")
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-02/REQ-03: facade ShapedTextId 31-bit pool index helpers and 8-byte wire compatibility" {
  // Non-positive pool indices collapse to ShapedTextId::none() via root facade.
  assert_eq(
    @layout.ShapedTextId::from_pool_index(0),
    @layout.ShapedTextId::none(),
  )
  assert_eq(
    @layout.ShapedTextId::from_pool_index(-1),
    @layout.ShapedTextId::none(),
  )
  assert_eq(
    @layout.ShapedTextId::from_pool_index(-2147483648),
    @layout.ShapedTextId::none(),
  )
  assert_eq(@layout.ShapedTextId::none().to_pool_index(), None)
  assert_true(@layout.ShapedTextId::none().is_locus_compatible())

  // Boundary positive 31-bit pool indices (1 and 2147483647).
  let min_id = @layout.ShapedTextId::from_pool_index(1)
  assert_false(min_id.is_none())
  assert_eq(min_id.to_u64(), 1UL)
  assert_eq(min_id.to_pool_index(), Some(1))
  assert_true(min_id.is_locus_compatible())

  let max_id = @layout.ShapedTextId::from_pool_index(2147483647)
  assert_false(max_id.is_none())
  assert_eq(max_id.to_u64(), 2147483647UL)
  assert_eq(max_id.to_pool_index(), Some(2147483647))
  assert_true(max_id.is_locus_compatible())

  // Values above 2147483647UL remain supported as raw 64-bit handles.
  let over_31 = @layout.ShapedTextId::from_u64(2147483648UL)
  assert_eq(over_31.to_u64(), 2147483648UL)
  assert_eq(over_31.to_pool_index(), None)
  assert_false(over_31.is_locus_compatible())

  let u64_max = @layout.ShapedTextId::from_u64(0xFFFF_FFFF_FFFF_FFFFUL)
  assert_eq(u64_max.to_u64(), 0xFFFF_FFFF_FFFF_FFFFUL)
  assert_eq(u64_max.to_pool_index(), None)
  assert_false(u64_max.is_locus_compatible())

  // 8-byte wire format remains 100% backward-compatible for pool & raw 64-bit IDs.
  let node_id = @layout.LayoutNodeId::from_u64((1UL << 32) | 7UL)
  let ids : Array[@layout.ShapedTextId] = [
    @layout.ShapedTextId::none(),
    min_id,
    max_id,
    over_31,
    u64_max,
  ]
  let patches : Array[@layout.LayoutPatch] = []
  for i = 0; i < ids.length(); i = i + 1 {
    let frame = @layout.LayoutFrame::new(
      rect=@layout.Rect::new(0.0, 0.0, 100.0, 20.0),
      shaped_text_id=ids[i],
    )
    patches.push(
      @layout.LayoutPatch::Upsert(
        node_id~,
        user_tag=(i + 1).to_uint64(),
        frame~,
      ),
    )
  }
  let encoded = @layout.encode_patches(patches)
  // Header (16 bytes) + 5 Upsert records (152 bytes each; 8-byte aligned).
  assert_eq(encoded.length(), 16 + 5 * 152)
  assert_eq(@layout.decode_patches(encoded), patches)
}
