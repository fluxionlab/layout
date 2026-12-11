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
fn copy_bytes_to_fixed(b : Bytes) -> FixedArray[Byte] {
  let n = b.length()
  let arr = FixedArray::make(n, b'\x00')
  for i = 0; i < n; i = i + 1 {
    arr[i] = b[i]
  }
  arr
}

///|
fn fixed_to_bytes(arr : FixedArray[Byte]) -> Bytes {
  Bytes::from_array(arr[0:arr.length()])
}

///|
fn assert_bytes_eq_view(b : Bytes, v : ArrayView[Byte]) -> Unit raise {
  assert_eq(b.length(), v.length())
  for i = 0; i < b.length(); i = i + 1 {
    assert_eq(b[i], v[i])
  }
}

///|
fn read_le_u16_from_bytes(b : Bytes, off : Int32) -> UInt16 {
  let b0 = b[off].to_uint()
  let b1 = b[off + 1].to_uint()
  (b0 | (b1 << 8)).to_uint16()
}

///|
fn read_le_u32_from_bytes(b : Bytes, off : Int32) -> UInt32 {
  let b0 = b[off].to_uint()
  let b1 = b[off + 1].to_uint()
  let b2 = b[off + 2].to_uint()
  let b3 = b[off + 3].to_uint()
  b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
}

///|
fn read_le_u64_from_bytes(b : Bytes, off : Int32) -> UInt64 {
  let lo = read_le_u32_from_bytes(b, off).to_uint64()
  let hi = read_le_u32_from_bytes(b, off + 4).to_uint64()
  lo | (hi << 32)
}

///|
fn assert_frame_bit_exact(
  actual : @geom.LayoutFrame,
  expected : @geom.LayoutFrame,
) -> Unit raise {
  assert_eq(actual, expected)
  assert_eq(
    actual.rect().x().reinterpret_as_uint64(),
    expected.rect().x().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.rect().y().reinterpret_as_uint64(),
    expected.rect().y().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.rect().width().reinterpret_as_uint64(),
    expected.rect().width().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.rect().height().reinterpret_as_uint64(),
    expected.rect().height().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.content_size().width().reinterpret_as_uint64(),
    expected.content_size().width().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.content_size().height().reinterpret_as_uint64(),
    expected.content_size().height().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.padding().top().reinterpret_as_uint64(),
    expected.padding().top().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.padding().right().reinterpret_as_uint64(),
    expected.padding().right().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.padding().bottom().reinterpret_as_uint64(),
    expected.padding().bottom().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.padding().left().reinterpret_as_uint64(),
    expected.padding().left().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.border().top().reinterpret_as_uint64(),
    expected.border().top().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.border().right().reinterpret_as_uint64(),
    expected.border().right().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.border().bottom().reinterpret_as_uint64(),
    expected.border().bottom().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.border().left().reinterpret_as_uint64(),
    expected.border().left().reinterpret_as_uint64(),
  )
  assert_eq(
    actual.shaped_text_id().to_u64(),
    expected.shaped_text_id().to_u64(),
  )
  match (actual.first_baseline(), expected.first_baseline()) {
    (Some(a), Some(e)) =>
      assert_eq(a.reinterpret_as_uint64(), e.reinterpret_as_uint64())
    (None, None) => ()
    _ => fail("first_baseline presence mismatch")
  }
}

///|
fn assert_patches_bit_exact(
  actual : Array[@geom.LayoutPatch],
  expected : Array[@geom.LayoutPatch],
) -> Unit raise {
  assert_eq(actual.length(), expected.length())
  for i = 0; i < actual.length(); i = i + 1 {
    match (actual[i], expected[i]) {
      (
        @geom.LayoutPatch::Remove(node_id=an, user_tag=at),
        @geom.LayoutPatch::Remove(node_id=en, user_tag=et),
      ) => {
        assert_eq(an.to_u64(), en.to_u64())
        assert_eq(at, et)
      }
      (
        @geom.LayoutPatch::Upsert(node_id=an, user_tag=at, frame=af),
        @geom.LayoutPatch::Upsert(node_id=en, user_tag=et, frame=ef),
      ) => {
        assert_eq(an.to_u64(), en.to_u64())
        assert_eq(at, et)
        assert_frame_bit_exact(af, ef)
      }
      _ => fail("patch variant mismatch at index " + i.to_string())
    }
  }
}

///|
fn assert_all_decoders_err(
  raw : FixedArray[Byte],
  check : (@wire.WireError) -> Bool,
  label : String,
) -> Unit raise {
  let bytes = fixed_to_bytes(raw)
  let r_bytes : Result[Array[@geom.LayoutPatch], @wire.WireError] = try
    Ok(@wire.decode_patches(bytes))
  catch {
    e => Err(e)
  }
  let r_view : Result[Array[@geom.LayoutPatch], @wire.WireError] = try
    Ok(@wire.decode_patches_view(bytes[:]))
  catch {
    e => Err(e)
  }
  let r_arr_view : Result[Array[@geom.LayoutPatch], @wire.WireError] = try
    Ok(@wire.decode_patches_array_view(raw[0:raw.length()]))
  catch {
    e => Err(e)
  }
  match (r_bytes, r_view, r_arr_view) {
    (Err(e1), Err(e2), Err(e3)) => {
      assert_eq(e1, e2)
      assert_eq(e1, e3)
      assert_debug_non_empty(e1)
      if !check(e1) {
        fail(
          "unexpected WireError for " +
          label +
          ": " +
          Debug::to_repr(e1).to_string(),
        )
      }
    }
    _ => fail("expected Err from all three patch decoders for " + label)
  }
}

///|
fn assert_all_header_decoders_err(
  raw : FixedArray[Byte],
  check : (@wire.WireError) -> Bool,
  label : String,
) -> Unit raise {
  let bytes = fixed_to_bytes(raw)
  let r_bytes : Result[@wire.WireHeader, @wire.WireError] = try
    Ok(@wire.decode_header(bytes))
  catch {
    e => Err(e)
  }
  let r_view : Result[@wire.WireHeader, @wire.WireError] = try
    Ok(@wire.decode_header_view(bytes[:]))
  catch {
    e => Err(e)
  }
  let r_arr_view : Result[@wire.WireHeader, @wire.WireError] = try
    Ok(@wire.decode_header_array_view(raw[0:raw.length()]))
  catch {
    e => Err(e)
  }
  match (r_bytes, r_view, r_arr_view) {
    (Err(e1), Err(e2), Err(e3)) => {
      assert_eq(e1, e2)
      assert_eq(e1, e3)
      assert_debug_non_empty(e1)
      if !check(e1) {
        fail(
          "unexpected WireError for " +
          label +
          ": " +
          Debug::to_repr(e1).to_string(),
        )
      }
    }
    _ => fail("expected Err from all three header decoders for " + label)
  }
}

///|
fn make_sample_frame(seed : Int32, with_baseline : Bool) -> @geom.LayoutFrame {
  let d = seed.to_double()
  let rect = @geom.Rect::new(
    10.0 + d * 1.25,
    -20.5 + d * 0.5,
    100.0 + d * 2.0,
    40.0 + d * 0.75,
  )
  let content_size = @geom.Size::new(120.25 + d, 80.5 + d * 0.25)
  let padding = @geom.Edges::new(1.0, 2.0, 3.0, 4.0)
  let border = @geom.Edges::new(0.5, 1.5, 2.5, 3.5)
  let first_baseline = if with_baseline { Some(14.75 + d) } else { None }
  let shaped_text_id = if seed % 2 == 0 {
    @geom.ShapedTextId::none()
  } else {
    @geom.ShapedTextId::from_u64(0x1000_0000_0000_0000UL + seed.to_uint64())
  }
  @geom.LayoutFrame::new(
    rect~,
    content_size~,
    padding~,
    border~,
    first_baseline~,
    shaped_text_id~,
  )
}

///|
test "REQ-01: blackbox 8-byte natural alignment, raw little-endian bytes, and WireHeader inspection" {
  // Verify every exported size & field offset satisfies 8-byte natural alignment
  assert_eq(@wire.WIRE_HEADER_SIZE % 8, 0)
  assert_eq(@wire.WIRE_REMOVE_RECORD_SIZE % 8, 0)
  assert_eq(@wire.WIRE_UPSERT_RECORD_SIZE % 8, 0)

  let remove_offsets = [
    @wire.REMOVE_OFFSET_USER_TAG,
    @wire.REMOVE_OFFSET_NODE_ID,
  ]
  for i = 0; i < remove_offsets.length(); i = i + 1 {
    assert_eq(remove_offsets[i] % 8, 0)
  }

  let upsert_offsets = [
    @wire.UPSERT_OFFSET_USER_TAG,
    @wire.UPSERT_OFFSET_NODE_ID,
    @wire.UPSERT_OFFSET_SHAPED_TEXT_ID,
    @wire.UPSERT_OFFSET_RECORD_FLAGS,
    @wire.UPSERT_OFFSET_RECT_X,
    @wire.UPSERT_OFFSET_RECT_Y,
    @wire.UPSERT_OFFSET_RECT_WIDTH,
    @wire.UPSERT_OFFSET_RECT_HEIGHT,
    @wire.UPSERT_OFFSET_CONTENT_WIDTH,
    @wire.UPSERT_OFFSET_CONTENT_HEIGHT,
    @wire.UPSERT_OFFSET_PADDING_TOP,
    @wire.UPSERT_OFFSET_PADDING_RIGHT,
    @wire.UPSERT_OFFSET_PADDING_BOTTOM,
    @wire.UPSERT_OFFSET_PADDING_LEFT,
    @wire.UPSERT_OFFSET_BORDER_TOP,
    @wire.UPSERT_OFFSET_BORDER_RIGHT,
    @wire.UPSERT_OFFSET_BORDER_BOTTOM,
    @wire.UPSERT_OFFSET_BORDER_LEFT,
    @wire.UPSERT_OFFSET_FIRST_BASELINE,
  ]
  assert_eq(upsert_offsets.length(), 19)
  for i = 0; i < upsert_offsets.length(); i = i + 1 {
    assert_eq(upsert_offsets[i] % 8, 0)
  }

  let alloc = @geom.NodeIdAllocator::new()
  let n0 = alloc.allocate()
  let n1 = alloc.allocate()
  let _ = alloc.free(n0)
  let n0_gen2 = alloc.allocate()
  let n2 = alloc.allocate()

  let f0 = @geom.LayoutFrame::new(
    rect=@geom.Rect::new(12.5, -34.25, 200.0, 88.75),
    content_size=@geom.Size::new(250.5, 100.125),
    padding=@geom.Edges::new(1.0, 2.0, 3.0, 4.0),
    border=@geom.Edges::new(5.0, 6.0, 7.0, 8.0),
    first_baseline=Some(18.5),
    shaped_text_id=@geom.ShapedTextId::from_u64(0xCAFE_BABE_DEAD_BEEFUL),
  )
  let f1 = @geom.LayoutFrame::new(
    rect=@geom.Rect::new(0.0, 0.0, 10.0, 20.0),
    content_size=@geom.Size::new(10.0, 20.0),
    padding=@geom.Edges::zero(),
    border=@geom.Edges::zero(),
    first_baseline=None,
    shaped_text_id=@geom.ShapedTextId::none(),
  )

  // Interleaved input: U0, R0, U1, R1 -> encoded as R0, R1, U0, U1
  let patches : Array[@geom.LayoutPatch] = [
    @geom.LayoutPatch::Upsert(
      node_id=n0_gen2,
      user_tag=0x1122_3344_5566_7788UL,
      frame=f0,
    ),
    @geom.LayoutPatch::Remove(node_id=n1, user_tag=0x8000_0000_0000_0001UL),
    @geom.LayoutPatch::Upsert(
      node_id=n2,
      user_tag=0xFFFF_FFFF_FFFF_FFFFUL,
      frame=f1,
    ),
    @geom.LayoutPatch::Remove(node_id=n0, user_tag=0x0102_0304_0506_0708UL),
  ]

  let bytes = @wire.encode_patches(patches)
  let expected_len = @wire.WIRE_HEADER_SIZE +
    2 * @wire.WIRE_REMOVE_RECORD_SIZE +
    2 * @wire.WIRE_UPSERT_RECORD_SIZE
  assert_eq(bytes.length(), expected_len)
  assert_eq(bytes.length() % 8, 0)

  // Raw little-endian header bytes: magic "FXLW"
  assert_eq(bytes[0], b'F')
  assert_eq(bytes[1], b'X')
  assert_eq(bytes[2], b'L')
  assert_eq(bytes[3], b'W')
  assert_eq(
    read_le_u32_from_bytes(bytes, @wire.HEADER_OFFSET_MAGIC),
    @wire.WIRE_MAGIC,
  )
  assert_eq(
    read_le_u16_from_bytes(bytes, @wire.HEADER_OFFSET_VERSION),
    @wire.WIRE_VERSION,
  )
  assert_eq(
    read_le_u16_from_bytes(bytes, @wire.HEADER_OFFSET_FLAGS),
    @wire.WIRE_HEADER_FLAGS_NONE,
  )
  assert_eq(
    read_le_u32_from_bytes(bytes, @wire.HEADER_OFFSET_REMOVE_COUNT),
    2U,
  )
  assert_eq(
    read_le_u32_from_bytes(bytes, @wire.HEADER_OFFSET_UPSERT_COUNT),
    2U,
  )

  // WireHeader inspection accepts both full frames and 16-byte header slices
  let h_full = @wire.decode_header(bytes)
  let h_view = @wire.decode_header_view(bytes[0:16])
  let raw_arr = copy_bytes_to_fixed(bytes)
  let h_arr = @wire.decode_header_array_view(raw_arr[0:raw_arr.length()])
  assert_eq(h_full, h_view)
  assert_eq(h_full, h_arr)
  assert_eq(hash_of(h_full), hash_of(h_view))
  assert_debug_non_empty(h_full)
  assert_eq(h_full.magic(), @wire.WIRE_MAGIC)
  assert_eq(h_full.version(), @wire.WIRE_VERSION)
  assert_eq(h_full.flags(), @wire.WIRE_HEADER_FLAGS_NONE)
  assert_eq(h_full.remove_count(), 2)
  assert_eq(h_full.upsert_count(), 2)
  assert_eq(h_full.expected_byte_length(), expected_len)
  assert_eq(h_full.remove_section_offset(), 16)
  assert_eq(h_full.upsert_section_offset(), 48)
  assert_eq(h_full.remove_section_offset() % 8, 0)
  assert_eq(h_full.upsert_section_offset() % 8, 0)

  // Verify raw Remove records at offsets 16 and 32
  let r0_base = h_full.remove_section_offset()
  let r1_base = r0_base + @wire.WIRE_REMOVE_RECORD_SIZE
  assert_eq((r0_base + @wire.REMOVE_OFFSET_USER_TAG) % 8, 0)
  assert_eq((r0_base + @wire.REMOVE_OFFSET_NODE_ID) % 8, 0)
  assert_eq(
    read_le_u64_from_bytes(bytes, r0_base + @wire.REMOVE_OFFSET_USER_TAG),
    0x8000_0000_0000_0001UL,
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, r0_base + @wire.REMOVE_OFFSET_NODE_ID),
    n1.to_u64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, r1_base + @wire.REMOVE_OFFSET_USER_TAG),
    0x0102_0304_0506_0708UL,
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, r1_base + @wire.REMOVE_OFFSET_NODE_ID),
    n0.to_u64(),
  )

  // Verify raw Upsert record 0 at offset 48 (all 19 fields)
  let u0_base = h_full.upsert_section_offset()
  for i = 0; i < upsert_offsets.length(); i = i + 1 {
    assert_eq((u0_base + upsert_offsets[i]) % 8, 0)
  }
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_USER_TAG),
    0x1122_3344_5566_7788UL,
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_NODE_ID),
    n0_gen2.to_u64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_SHAPED_TEXT_ID),
    0xCAFE_BABE_DEAD_BEEFUL,
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_RECORD_FLAGS),
    @wire.UPSERT_FLAG_HAS_FIRST_BASELINE,
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_RECT_X),
    (12.5 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_RECT_Y),
    (-34.25 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_RECT_WIDTH),
    (200.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_RECT_HEIGHT),
    (88.75 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_CONTENT_WIDTH),
    (250.5 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_CONTENT_HEIGHT),
    (100.125 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_PADDING_TOP),
    (1.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_PADDING_RIGHT),
    (2.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_PADDING_BOTTOM),
    (3.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_PADDING_LEFT),
    (4.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_BORDER_TOP),
    (5.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_BORDER_RIGHT),
    (6.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_BORDER_BOTTOM),
    (7.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_BORDER_LEFT),
    (8.0 : Double).reinterpret_as_uint64(),
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u0_base + @wire.UPSERT_OFFSET_FIRST_BASELINE),
    (18.5 : Double).reinterpret_as_uint64(),
  )

  // Verify raw Upsert record 1 at offset 200 has flags = 0UL and baseline slot = 0UL (+0.0)
  let u1_base = u0_base + @wire.WIRE_UPSERT_RECORD_SIZE
  assert_eq(u1_base, 200)
  assert_eq(u1_base % 8, 0)
  assert_eq(
    read_le_u64_from_bytes(bytes, u1_base + @wire.UPSERT_OFFSET_RECORD_FLAGS),
    0UL,
  )
  assert_eq(
    read_le_u64_from_bytes(bytes, u1_base + @wire.UPSERT_OFFSET_FIRST_BASELINE),
    0UL,
  )
}

///|
test "REQ-01 & REQ-04: bit-exact lossless roundtrip for empty, single-kind, interleaved, extreme IEEE-754, high-gen IDs, and sliced views" {
  // 1. Empty frame
  let empty_bytes = @wire.encode_patches([])
  assert_eq(empty_bytes.length(), @wire.WIRE_HEADER_SIZE)
  assert_eq(@wire.decode_patches(empty_bytes), [])
  assert_eq(@wire.decode_patches_view(empty_bytes[:]), [])
  let empty_arr = copy_bytes_to_fixed(empty_bytes)
  assert_eq(
    @wire.decode_patches_array_view(empty_arr[0:empty_arr.length()]),
    [],
  )

  // 2. Remove-only frame with invalid, zero, all-ones, and high-generation handles
  let alloc = @geom.NodeIdAllocator::new()
  let mut high_gen = alloc.allocate()
  for _i = 0; _i < 12; _i = _i + 1 {
    let _ = alloc.free(high_gen)
    high_gen = alloc.allocate()
  }
  assert_eq(high_gen.generation(), 13)
  let remove_only : Array[@geom.LayoutPatch] = [
    @geom.LayoutPatch::Remove(
      node_id=@geom.LayoutNodeId::invalid(),
      user_tag=0UL,
    ),
    @geom.LayoutPatch::Remove(
      node_id=@geom.LayoutNodeId::from_u64(0UL),
      user_tag=1UL,
    ),
    @geom.LayoutPatch::Remove(
      node_id=@geom.LayoutNodeId::from_u64(0xFFFF_FFFF_FFFF_FFFFUL),
      user_tag=0xFFFF_FFFF_FFFF_FFFFUL,
    ),
    @geom.LayoutPatch::Remove(
      node_id=high_gen,
      user_tag=0x8000_0000_0000_0001UL,
    ),
  ]
  let rem_bytes = @wire.encode_patches(remove_only)
  assert_patches_bit_exact(@wire.decode_patches(rem_bytes), remove_only)

  // 3. Extreme IEEE-754 bit patterns: large coordinates, subnormals, min normal, DBL_MAX, baselines
  let min_subnormal = (0x0000_0000_0000_0001UL).reinterpret_as_double() // 5.0e-324
  let max_subnormal = (0x000F_FFFF_FFFF_FFFFUL).reinterpret_as_double()
  let min_normal = (0x0010_0000_0000_0000UL).reinterpret_as_double()
  let dbl_max = (0x7FEF_FFFF_FFFF_FFFFUL).reinterpret_as_double()
  let neg_dbl_max = (0xFFEF_FFFF_FFFF_FFFFUL).reinterpret_as_double()
  let neg_min_subnormal = (0x8000_0000_0000_0001UL).reinterpret_as_double()

  let frame_large = @geom.LayoutFrame::new(
    rect=@geom.Rect::new(
      1.0e7 + 0.125,
      -1.0e7 - 0.375,
      1.0e7 + 0.0625,
      dbl_max,
    ),
    content_size=@geom.Size::new(1.0e12 + 0.25, min_subnormal),
    padding=@geom.Edges::new(
      min_subnormal,
      max_subnormal,
      min_normal,
      neg_min_subnormal,
    ),
    border=@geom.Edges::new(-12.5, 0.0, dbl_max, neg_dbl_max),
    first_baseline=Some(1.0e7 + 0.125),
    shaped_text_id=@geom.ShapedTextId::from_u64(0xFFFF_FFFF_FFFF_FFFFUL),
  )
  let frame_baseline_zero = @geom.LayoutFrame::new(
    rect=@geom.Rect::new(0.0, 0.0, min_subnormal, min_normal),
    content_size=@geom.Size::new(max_subnormal, dbl_max),
    padding=@geom.Edges::new(-0.0625, -1.0e7 - 0.375, 0.0, 5.0e-324),
    border=@geom.Edges::zero(),
    first_baseline=Some(0.0),
    shaped_text_id=@geom.ShapedTextId::from_u64(1UL),
  )
  let frame_baseline_neg = @geom.LayoutFrame::new(
    rect=@geom.Rect::new(neg_dbl_max, min_subnormal, 0.0, 0.0),
    content_size=@geom.Size::zero(),
    padding=@geom.Edges::zero(),
    border=@geom.Edges::zero(),
    first_baseline=Some(-12.5),
    shaped_text_id=@geom.ShapedTextId::none(),
  )
  let frame_baseline_none = @geom.LayoutFrame::new(
    rect=@geom.Rect::new(-5.0e-324, 5.0e-324, 42.125, 99.875),
    content_size=@geom.Size::new(42.125, 99.875),
    padding=@geom.Edges::uniform(8.25),
    border=@geom.Edges::xy(1.5, 2.5),
    first_baseline=None,
    shaped_text_id=@geom.ShapedTextId::from_u64(0x8000_0000_0000_0001UL),
  )

  let u0 = @geom.LayoutPatch::Upsert(
    node_id=@geom.LayoutNodeId::from_u64(0x7FFF_FFFF_0000_0042UL),
    user_tag=0xFFFF_FFFF_FFFF_FFFFUL,
    frame=frame_large,
  )
  let u1 = @geom.LayoutPatch::Upsert(
    node_id=high_gen,
    user_tag=0x8000_0000_0000_0001UL,
    frame=frame_baseline_zero,
  )
  let u2 = @geom.LayoutPatch::Upsert(
    node_id=@geom.LayoutNodeId::invalid(),
    user_tag=0UL,
    frame=frame_baseline_neg,
  )
  let u3 = @geom.LayoutPatch::Upsert(
    node_id=alloc.allocate(),
    user_tag=0x0123_4567_89AB_CDEFUL,
    frame=frame_baseline_none,
  )
  let r0 = @geom.LayoutPatch::Remove(
    node_id=alloc.allocate(),
    user_tag=0xAAAA_BBBB_CCCC_DDDDUL,
  )
  let r1 = @geom.LayoutPatch::Remove(
    node_id=@geom.LayoutNodeId::invalid(),
    user_tag=0x0000_0000_0000_0001UL,
  )

  // Upsert-only roundtrip
  let upsert_only = [u0, u1, u2, u3]
  assert_patches_bit_exact(
    @wire.decode_patches(@wire.encode_patches(upsert_only)),
    upsert_only,
  )

  // Interleaved input -> Remove-first, Upsert-second, preserving relative order
  let interleaved = [u0, r0, u1, u2, r1, u3]
  let expected_ordered = [r0, r1, u0, u1, u2, u3]
  let encoded = @wire.encode_patches(interleaved)
  assert_patches_bit_exact(@wire.decode_patches(encoded), expected_ordered)

  // Non-zero sub-slice decoding via BytesView and ArrayView[Byte]
  let prefix_len = 13
  let suffix_len = 7
  let padded = FixedArray::make(
    prefix_len + encoded.length() + suffix_len,
    b'\xEE',
  )
  for i = 0; i < encoded.length(); i = i + 1 {
    padded[prefix_len + i] = encoded[i]
  }
  let padded_bytes = fixed_to_bytes(padded)
  let bv = padded_bytes[prefix_len:prefix_len + encoded.length()]
  let av = padded[prefix_len:prefix_len + encoded.length()]
  assert_patches_bit_exact(@wire.decode_patches_view(bv), expected_ordered)
  assert_patches_bit_exact(
    @wire.decode_patches_array_view(av),
    expected_ordered,
  )
  let hb = @wire.decode_header_view(bv)
  let ha = @wire.decode_header_array_view(av)
  assert_eq(hb, ha)
  assert_eq(hb.remove_count(), 2)
  assert_eq(hb.upsert_count(), 4)
}

///|
test "REQ-02 & C-02: WireEncoder 1,000 steady-state frames zero reallocation, growth negative control, and Bytes snapshot independence" {
  // 1. Negative control: prove reallocation_count genuinely tracks buffer growth
  let enc = @wire.WireEncoder::new(initial_capacity=32)
  assert_eq(enc.capacity(), 32)
  assert_eq(enc.reallocation_count(), 0)

  let alloc = @geom.NodeIdAllocator::new()
  let ids : Array[@geom.LayoutNodeId] = []
  for _i = 0; _i < 16; _i = _i + 1 {
    ids.push(alloc.allocate())
  }

  // Fits exactly in 32 bytes (16 header + 16 remove) -> 0 reallocations
  let one_remove = [@geom.LayoutPatch::Remove(node_id=ids[0], user_tag=1UL)]
  let v_rem = enc.encode(one_remove)
  assert_eq(v_rem.length(), 32)
  assert_eq(enc.reallocation_count(), 0)

  // 1 Upsert needs 168 bytes > 32 -> exactly +1 reallocation
  let one_upsert = [
    @geom.LayoutPatch::Upsert(
      node_id=ids[1],
      user_tag=2UL,
      frame=make_sample_frame(1, true),
    ),
  ]
  let snap_one = enc.encode_to_bytes(one_upsert)
  assert_eq(enc.length(), 168)
  assert_eq(enc.reallocation_count(), 1)
  assert_true(enc.capacity() >= 168)
  assert_eq(snap_one, @wire.encode_patches(one_upsert))

  // Peak frame: 4 removes + 10 upserts = 16 + 64 + 1520 = 1600 bytes -> +1 reallocation
  let peak_patches : Array[@geom.LayoutPatch] = []
  for i = 0; i < 10; i = i + 1 {
    if i < 4 {
      peak_patches.push(
        @geom.LayoutPatch::Remove(
          node_id=ids[i],
          user_tag=(i + 1).to_uint64(),
        ),
      )
    }
    peak_patches.push(
      @geom.LayoutPatch::Upsert(
        node_id=ids[i + 4],
        user_tag=(100 + i).to_uint64(),
        frame=make_sample_frame(i, i % 2 == 0),
      ),
    )
  }
  let snap_peak = enc.encode_to_bytes(peak_patches)
  assert_eq(enc.length(), 1600)
  assert_eq(enc.reallocation_count(), 2)
  assert_true(enc.capacity() >= 1600)

  // Verify snapshot independence (N-02): snap_one is untouched after buffer overwrite
  assert_eq(snap_one, @wire.encode_patches(one_upsert))
  assert_patches_bit_exact(@wire.decode_patches(snap_one), one_upsert)
  let snap_peak_copy = enc.to_bytes()
  assert_eq(snap_peak_copy, snap_peak)

  // 2. Positive steady-state test: 1,000 consecutive frames with strictly 0 reallocations
  let steady_realloc_baseline = enc.reallocation_count()
  let steady_capacity_baseline = enc.capacity()
  for frame_idx = 0; frame_idx < 1000; frame_idx = frame_idx + 1 {
    let mode = frame_idx % 5
    let batch : Array[@geom.LayoutPatch] = []
    if mode == 0 {
      // Empty frame
      ()
    } else if mode == 1 {
      // Remove-only frame (1..4 removes)
      let rc = frame_idx % 4 + 1
      for j = 0; j < rc; j = j + 1 {
        batch.push(
          @geom.LayoutPatch::Remove(
            node_id=ids[j],
            user_tag=(frame_idx * 10 + j).to_uint64(),
          ),
        )
      }
    } else if mode == 2 {
      // Upsert-only frame (1..6 upserts)
      let uc = frame_idx % 6 + 1
      for j = 0; j < uc; j = j + 1 {
        batch.push(
          @geom.LayoutPatch::Upsert(
            node_id=ids[j],
            user_tag=(frame_idx * 100 + j).to_uint64(),
            frame=make_sample_frame(frame_idx + j, (frame_idx + j) % 2 == 0),
          ),
        )
      }
    } else if mode == 3 {
      // Interleaved mixed frame
      for j = 0; j < 4; j = j + 1 {
        batch.push(
          @geom.LayoutPatch::Upsert(
            node_id=ids[j + 4],
            user_tag=(frame_idx * 1000 + j).to_uint64(),
            frame=make_sample_frame(frame_idx - j, j % 2 == 1),
          ),
        )
        batch.push(
          @geom.LayoutPatch::Remove(
            node_id=ids[j],
            user_tag=(frame_idx * 1000 + 50 + j).to_uint64(),
          ),
        )
      }
    } else {
      // Full peak-size frame (4 removes + 10 upserts = 1600 bytes)
      for j = 0; j < 10; j = j + 1 {
        batch.push(
          @geom.LayoutPatch::Upsert(
            node_id=ids[j + 4],
            user_tag=(frame_idx * 10000 + j).to_uint64(),
            frame=make_sample_frame(frame_idx + j, j % 3 == 0),
          ),
        )
        if j < 4 {
          batch.push(
            @geom.LayoutPatch::Remove(
              node_id=ids[j],
              user_tag=(frame_idx * 10000 + 500 + j).to_uint64(),
            ),
          )
        }
      }
    }

    if frame_idx % 100 == 0 {
      enc.reset()
      assert_eq(enc.length(), 0)
    }
    let view = enc.encode(batch)
    let one_shot = @wire.encode_patches(batch)
    assert_eq(enc.reallocation_count(), steady_realloc_baseline)
    assert_eq(enc.capacity(), steady_capacity_baseline)
    assert_eq(enc.length(), one_shot.length())
    assert_bytes_eq_view(one_shot, view)
    assert_bytes_eq_view(one_shot, enc.as_view())

    // Verify decode equivalence across sampled and boundary frames
    if frame_idx < 15 || frame_idx % 97 == 0 || frame_idx == 999 {
      let decoded_view = @wire.decode_patches_array_view(view)
      let decoded_one_shot = @wire.decode_patches(one_shot)
      assert_patches_bit_exact(decoded_view, decoded_one_shot)
    }
  }

  // Final check: snap_peak and snap_peak_copy remain untouched after 1,000 overwrites
  assert_eq(snap_peak, @wire.encode_patches(peak_patches))
  assert_eq(snap_peak_copy, snap_peak)
  assert_eq(enc.reallocation_count() - steady_realloc_baseline, 0)
}

///|
test "REQ-03 & C-01: malformed header, truncation, trailing bytes, negative counts, and length overflow" {
  // 1. Header truncation: 0, 1, 7, 15 bytes
  let trunc_lens = [0, 1, 7, 15]
  for i = 0; i < trunc_lens.length(); i = i + 1 {
    let n = trunc_lens[i]
    let arr = FixedArray::make(n, b'\x00')
    let check = fn(e : @wire.WireError) {
      match e {
        @wire.Truncated(expected=16, actual~) => actual == n
        _ => false
      }
    }
    assert_all_decoders_err(arr, check, "header truncated")
    assert_all_header_decoders_err(arr, check, "header truncated")
  }

  let valid_empty = @wire.encode_patches([])

  // 2. Invalid magic (zero, byte-swapped, bit-flipped)
  let bad_magics = [0U, 0x46584C57U, @wire.WIRE_MAGIC ^ 1U]
  for i = 0; i < bad_magics.length(); i = i + 1 {
    let m = bad_magics[i]
    let arr = copy_bytes_to_fixed(valid_empty)
    arr.unsafe_write_uint32_le(@wire.HEADER_OFFSET_MAGIC, m)
    let check = fn(e : @wire.WireError) {
      match e {
        @wire.InvalidMagic(actual) => actual == m
        _ => false
      }
    }
    assert_all_decoders_err(arr, check, "invalid magic")
    assert_all_header_decoders_err(arr, check, "invalid magic")
  }

  // 3. Unsupported version (0, 2, 65535)
  let bad_versions : Array[UInt16] = [
    (0U).to_uint16(),
    (2U).to_uint16(),
    (65535U).to_uint16(),
  ]
  for i = 0; i < bad_versions.length(); i = i + 1 {
    let v = bad_versions[i]
    let arr = copy_bytes_to_fixed(valid_empty)
    arr.unsafe_write_uint16_le(@wire.HEADER_OFFSET_VERSION, v)
    let check = fn(e : @wire.WireError) {
      match e {
        @wire.UnsupportedVersion(actual) => actual == v
        _ => false
      }
    }
    assert_all_decoders_err(arr, check, "unsupported version")
    assert_all_header_decoders_err(arr, check, "unsupported version")
  }

  // 4. Unsupported header flags (1, 0x8000, 0xFFFF)
  let bad_flags : Array[UInt16] = [
    (1U).to_uint16(),
    (0x8000U).to_uint16(),
    (0xFFFFU).to_uint16(),
  ]
  for i = 0; i < bad_flags.length(); i = i + 1 {
    let f = bad_flags[i]
    let arr = copy_bytes_to_fixed(valid_empty)
    arr.unsafe_write_uint16_le(@wire.HEADER_OFFSET_FLAGS, f)
    let check = fn(e : @wire.WireError) {
      match e {
        @wire.UnsupportedFlags(actual) => actual == f
        _ => false
      }
    }
    assert_all_decoders_err(arr, check, "unsupported flags")
    assert_all_header_decoders_err(arr, check, "unsupported flags")
  }

  // 5. Negative counts
  let neg_pairs = [(-1, 0), (0, -1), (-1, -1), (-2147483648, 0), (0, -2147483648)]
  for i = 0; i < neg_pairs.length(); i = i + 1 {
    let (rc, uc) = neg_pairs[i]
    let arr = copy_bytes_to_fixed(valid_empty)
    arr.unsafe_write_uint32_le(
      @wire.HEADER_OFFSET_REMOVE_COUNT,
      rc.reinterpret_as_uint(),
    )
    arr.unsafe_write_uint32_le(
      @wire.HEADER_OFFSET_UPSERT_COUNT,
      uc.reinterpret_as_uint(),
    )
    let check = fn(e : @wire.WireError) {
      match e {
        @wire.NegativeCount(remove_count~, upsert_count~) =>
          remove_count == rc && upsert_count == uc
        _ => false
      }
    }
    assert_all_decoders_err(arr, check, "negative count")
    assert_all_header_decoders_err(arr, check, "negative count")
  }

  // 6. Multiplication & addition Int32 overflow traps
  let overflow_pairs = [
    (268_435_456, 0), // 0x1000_0000 * 16 wraps to 0 in Int32
    (134_217_727, 0), // 16 + 134_217_727 * 16 = 2_147_483_648
    (134_217_726, 1), // addition overflow across sections
    (0, 14_128_182), // exact upsert boundary overflow
    (0, 16_777_216), // 0x0100_0000 * 152 overflow
    (2_147_483_647, 2_147_483_647), // both Int32::MAX
  ]
  for i = 0; i < overflow_pairs.length(); i = i + 1 {
    let (rc, uc) = overflow_pairs[i]
    let arr = copy_bytes_to_fixed(valid_empty)
    arr.unsafe_write_uint32_le(
      @wire.HEADER_OFFSET_REMOVE_COUNT,
      rc.reinterpret_as_uint(),
    )
    arr.unsafe_write_uint32_le(
      @wire.HEADER_OFFSET_UPSERT_COUNT,
      uc.reinterpret_as_uint(),
    )
    let check = fn(e : @wire.WireError) {
      match e {
        @wire.LengthOverflow(remove_count~, upsert_count~) =>
          remove_count == rc && upsert_count == uc
        _ => false
      }
    }
    assert_all_decoders_err(arr, check, "length overflow")
    assert_all_header_decoders_err(arr, check, "length overflow")
  }

  // 7. Record payload truncation (Remove & Upsert sections)
  let valid_mixed = @wire.encode_patches([
    @geom.LayoutPatch::Remove(
      node_id=@geom.LayoutNodeId::from_u64(1UL),
      user_tag=10UL,
    ),
    @geom.LayoutPatch::Upsert(
      node_id=@geom.LayoutNodeId::from_u64(2UL),
      user_tag=20UL,
      frame=make_sample_frame(0, true),
    ),
  ])
  let expected_mixed_len = valid_mixed.length() // 16 + 16 + 152 = 184
  assert_eq(expected_mixed_len, 184)
  let cut_lens = [16, 24, 31, 32, 183]
  for i = 0; i < cut_lens.length(); i = i + 1 {
    let cut = cut_lens[i]
    let arr = FixedArray::make(cut, b'\x00')
    for j = 0; j < cut; j = j + 1 {
      arr[j] = valid_mixed[j]
    }
    assert_all_decoders_err(
      arr,
      fn(e) {
        match e {
          @wire.Truncated(expected~, actual~) =>
            expected == expected_mixed_len && actual == cut
          _ => false
        }
      },
      "payload truncated",
    )
  }

  // 8. Trailing garbage bytes (1 byte and 8 bytes on empty and mixed frames)
  let extra_counts = [1, 8]
  for i = 0; i < extra_counts.length(); i = i + 1 {
    let extra = extra_counts[i]
    let arr_empty = FixedArray::make(valid_empty.length() + extra, b'\xFF')
    for j = 0; j < valid_empty.length(); j = j + 1 {
      arr_empty[j] = valid_empty[j]
    }
    let exp_e = valid_empty.length()
    assert_all_decoders_err(
      arr_empty,
      fn(e) {
        match e {
          @wire.TrailingBytes(expected~, actual~) =>
            expected == exp_e && actual == exp_e + extra
          _ => false
        }
      },
      "empty trailing bytes",
    )

    let arr_mixed = FixedArray::make(valid_mixed.length() + extra, b'\x55')
    for j = 0; j < valid_mixed.length(); j = j + 1 {
      arr_mixed[j] = valid_mixed[j]
    }
    let exp_m = valid_mixed.length()
    assert_all_decoders_err(
      arr_mixed,
      fn(e) {
        match e {
          @wire.TrailingBytes(expected~, actual~) =>
            expected == exp_m && actual == exp_m + extra
          _ => false
        }
      },
      "mixed trailing bytes",
    )
  }
}

///|
test "REQ-03 & C-01: invalid record flags, all 15 Double slots NaN/Inf injection, negative dimensions, and -0.0 normalization" {
  // Build a frame with 1 Remove + 2 Upserts (record 0 has baseline=Some, record 1 has baseline=None)
  let base_bytes = @wire.encode_patches([
    @geom.LayoutPatch::Remove(
      node_id=@geom.LayoutNodeId::from_u64(0x1_0000_0000UL),
      user_tag=99UL,
    ),
    @geom.LayoutPatch::Upsert(
      node_id=@geom.LayoutNodeId::from_u64(0x1_0000_0001UL),
      user_tag=100UL,
      frame=make_sample_frame(2, true),
    ),
    @geom.LayoutPatch::Upsert(
      node_id=@geom.LayoutNodeId::from_u64(0x1_0000_0002UL),
      user_tag=101UL,
      frame=make_sample_frame(3, false),
    ),
  ])
  let u0_base = @wire.WIRE_HEADER_SIZE + @wire.WIRE_REMOVE_RECORD_SIZE // 32
  let u1_base = u0_base + @wire.WIRE_UPSERT_RECORD_SIZE // 184

  // 1. Invalid Upsert record_flags on record 0 and record 1
  let bad_rec_flags = [
    2UL, 3UL, 0x8000_0000_0000_0000UL, 0xFFFF_FFFF_FFFF_FFFEUL, 0xFFFF_FFFF_FFFF_FFFFUL,
  ]
  for i = 0; i < bad_rec_flags.length(); i = i + 1 {
    let f = bad_rec_flags[i]
    let arr0 = copy_bytes_to_fixed(base_bytes)
    arr0.unsafe_write_uint64_le(u0_base + @wire.UPSERT_OFFSET_RECORD_FLAGS, f)
    assert_all_decoders_err(
      arr0,
      fn(e) {
        match e {
          @wire.InvalidRecordFlags(record_index=0, flags~) => flags == f
          _ => false
        }
      },
      "invalid record flags rec 0",
    )

    let arr1 = copy_bytes_to_fixed(base_bytes)
    arr1.unsafe_write_uint64_le(u1_base + @wire.UPSERT_OFFSET_RECORD_FLAGS, f)
    assert_all_decoders_err(
      arr1,
      fn(e) {
        match e {
          @wire.InvalidRecordFlags(record_index=1, flags~) => flags == f
          _ => false
        }
      },
      "invalid record flags rec 1",
    )
  }

  // 2. Inject +Inf, -Inf, +qNaN, +sNaN, -qNaN, -sNaN into ALL 15 Double slots
  let all_double_offsets = [
    @wire.UPSERT_OFFSET_RECT_X,
    @wire.UPSERT_OFFSET_RECT_Y,
    @wire.UPSERT_OFFSET_RECT_WIDTH,
    @wire.UPSERT_OFFSET_RECT_HEIGHT,
    @wire.UPSERT_OFFSET_CONTENT_WIDTH,
    @wire.UPSERT_OFFSET_CONTENT_HEIGHT,
    @wire.UPSERT_OFFSET_PADDING_TOP,
    @wire.UPSERT_OFFSET_PADDING_RIGHT,
    @wire.UPSERT_OFFSET_PADDING_BOTTOM,
    @wire.UPSERT_OFFSET_PADDING_LEFT,
    @wire.UPSERT_OFFSET_BORDER_TOP,
    @wire.UPSERT_OFFSET_BORDER_RIGHT,
    @wire.UPSERT_OFFSET_BORDER_BOTTOM,
    @wire.UPSERT_OFFSET_BORDER_LEFT,
    @wire.UPSERT_OFFSET_FIRST_BASELINE,
  ]
  assert_eq(all_double_offsets.length(), 15)

  let non_finite_patterns = [
    0x7FF0_0000_0000_0000UL, // +Inf
    0xFFF0_0000_0000_0000UL, // -Inf
    0x7FF8_0000_0000_0000UL, // +qNaN
    0x7FF0_0000_0000_0001UL, // +sNaN (payload = 1)
    0xFFF8_1234_5678_9ABCUL, // -qNaN with payload
    0xFFF0_0000_0000_0001UL, // -sNaN (payload = 1)
  ]

  // Check every one of the 15 slots on record 0 (has_first_baseline == true)
  for s = 0; s < all_double_offsets.length(); s = s + 1 {
    let field_off = all_double_offsets[s]
    for p = 0; p < non_finite_patterns.length(); p = p + 1 {
      let expected_bits = non_finite_patterns[p]
      let arr = copy_bytes_to_fixed(base_bytes)
      arr.unsafe_write_uint64_le(u0_base + field_off, expected_bits)
      assert_all_decoders_err(
        arr,
        fn(e) {
          match e {
            @wire.NonFiniteFloat(record_index=0, field_offset~, bits~) =>
              field_offset == field_off && bits == expected_bits
            _ => false
          }
        },
        "non-finite rec 0",
      )
    }
  }

  // Explicitly verify record 1 (has_first_baseline == false) ALSO rejects all 6
  // non-finite patterns in the first_baseline slot (and in rect.x)
  for p = 0; p < non_finite_patterns.length(); p = p + 1 {
    let expected_bits = non_finite_patterns[p]
    let arr_bl = copy_bytes_to_fixed(base_bytes)
    arr_bl.unsafe_write_uint64_le(
      u1_base + @wire.UPSERT_OFFSET_FIRST_BASELINE,
      expected_bits,
    )
    assert_all_decoders_err(
      arr_bl,
      fn(e) {
        match e {
          @wire.NonFiniteFloat(record_index=1, field_offset~, bits~) =>
            field_offset == @wire.UPSERT_OFFSET_FIRST_BASELINE &&
            bits == expected_bits
          _ => false
        }
      },
      "non-finite rec 1 unused baseline slot",
    )

    let arr_rx = copy_bytes_to_fixed(base_bytes)
    arr_rx.unsafe_write_uint64_le(
      u1_base + @wire.UPSERT_OFFSET_RECT_X,
      expected_bits,
    )
    assert_all_decoders_err(
      arr_rx,
      fn(e) {
        match e {
          @wire.NonFiniteFloat(record_index=1, field_offset~, bits~) =>
            field_offset == @wire.UPSERT_OFFSET_RECT_X &&
            bits == expected_bits
          _ => false
        }
      },
      "non-finite rec 1 rect.x",
    )
  }

  // 3. Negative dimensions in rect.width, rect.height, content_size.width, content_size.height
  let dim_offsets = [
    @wire.UPSERT_OFFSET_RECT_WIDTH,
    @wire.UPSERT_OFFSET_RECT_HEIGHT,
    @wire.UPSERT_OFFSET_CONTENT_WIDTH,
    @wire.UPSERT_OFFSET_CONTENT_HEIGHT,
  ]
  let neg_values : Array[Double] = [
    -1.0,
    -0.0001,
    (0x8000_0000_0000_0001UL).reinterpret_as_double(), // -5.0e-324
  ]
  for d = 0; d < dim_offsets.length(); d = d + 1 {
    let field_off = dim_offsets[d]
    for v = 0; v < neg_values.length(); v = v + 1 {
      let neg = neg_values[v]
      let arr0 = copy_bytes_to_fixed(base_bytes)
      arr0.unsafe_write_uint64_le(
        u0_base + field_off,
        neg.reinterpret_as_uint64(),
      )
      assert_all_decoders_err(
        arr0,
        fn(e) {
          match e {
            @wire.NegativeDimension(record_index=0, field_offset~, value~) =>
              field_offset == field_off &&
              value.reinterpret_as_uint64() == neg.reinterpret_as_uint64()
            _ => false
          }
        },
        "negative dim rec 0",
      )

      let arr1 = copy_bytes_to_fixed(base_bytes)
      arr1.unsafe_write_uint64_le(
        u1_base + field_off,
        neg.reinterpret_as_uint64(),
      )
      assert_all_decoders_err(
        arr1,
        fn(e) {
          match e {
            @wire.NegativeDimension(record_index=1, field_offset~, value~) =>
              field_offset == field_off &&
              value.reinterpret_as_uint64() == neg.reinterpret_as_uint64()
            _ => false
          }
        },
        "negative dim rec 1",
      )
    }
  }

  // 4. Raw -0.0 (0x8000_0000_0000_0000UL) across all 15 Double slots (N-03):
  //    must NOT be rejected as NegativeDimension and must normalize to +0.0 (0UL)
  let neg_zero_bits = 0x8000_0000_0000_0000UL
  let arr_nz = copy_bytes_to_fixed(base_bytes)
  for s = 0; s < all_double_offsets.length(); s = s + 1 {
    arr_nz.unsafe_write_uint64_le(u0_base + all_double_offsets[s], neg_zero_bits)
  }
  let decoded_nz = @wire.decode_patches(fixed_to_bytes(arr_nz))
  match decoded_nz[1] {
    @geom.LayoutPatch::Upsert(frame~, ..) => {
      assert_eq(frame.rect().x().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.rect().y().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.rect().width().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.rect().height().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.content_size().width().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.content_size().height().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.padding().top().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.padding().right().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.padding().bottom().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.padding().left().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.border().top().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.border().right().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.border().bottom().reinterpret_as_uint64(), 0UL)
      assert_eq(frame.border().left().reinterpret_as_uint64(), 0UL)
      match frame.first_baseline() {
        Some(bl) => assert_eq(bl.reinterpret_as_uint64(), 0UL)
        None => fail("expected Some(0.0) for first_baseline")
      }
    }
    _ => fail("expected Upsert at index 1")
  }
}
