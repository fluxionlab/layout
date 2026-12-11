///|
test "whitebox: all header, Remove, and Upsert offsets satisfy 8-byte alignment and tight layout" {
  assert_eq(WIRE_HEADER_SIZE, 16)
  assert_eq(WIRE_HEADER_SIZE % 8, 0)
  assert_eq(WIRE_REMOVE_RECORD_SIZE, 16)
  assert_eq(WIRE_REMOVE_RECORD_SIZE % 8, 0)
  assert_eq(WIRE_UPSERT_RECORD_SIZE, 152)
  assert_eq(WIRE_UPSERT_RECORD_SIZE % 8, 0)

  // Header layout: 4 + 2 + 2 + 4 + 4 = 16 bytes
  assert_eq(HEADER_OFFSET_MAGIC, 0)
  assert_eq(HEADER_OFFSET_VERSION, 4)
  assert_eq(HEADER_OFFSET_FLAGS, 6)
  assert_eq(HEADER_OFFSET_REMOVE_COUNT, 8)
  assert_eq(HEADER_OFFSET_UPSERT_COUNT, 12)
  assert_eq(HEADER_OFFSET_UPSERT_COUNT + 4, WIRE_HEADER_SIZE)

  // Remove record: 2 x 8-byte fields
  let remove_offsets = [REMOVE_OFFSET_USER_TAG, REMOVE_OFFSET_NODE_ID]
  assert_eq(remove_offsets.length(), 2)
  for i = 0; i < remove_offsets.length(); i = i + 1 {
    let off = remove_offsets[i]
    assert_eq(off, i * 8)
    assert_eq(off % 8, 0)
  }
  assert_eq(
    remove_offsets[remove_offsets.length() - 1] + 8,
    WIRE_REMOVE_RECORD_SIZE,
  )

  // Upsert record: 19 x 8-byte fields
  let upsert_offsets = [
    UPSERT_OFFSET_USER_TAG,
    UPSERT_OFFSET_NODE_ID,
    UPSERT_OFFSET_SHAPED_TEXT_ID,
    UPSERT_OFFSET_RECORD_FLAGS,
    UPSERT_OFFSET_RECT_X,
    UPSERT_OFFSET_RECT_Y,
    UPSERT_OFFSET_RECT_WIDTH,
    UPSERT_OFFSET_RECT_HEIGHT,
    UPSERT_OFFSET_CONTENT_WIDTH,
    UPSERT_OFFSET_CONTENT_HEIGHT,
    UPSERT_OFFSET_PADDING_TOP,
    UPSERT_OFFSET_PADDING_RIGHT,
    UPSERT_OFFSET_PADDING_BOTTOM,
    UPSERT_OFFSET_PADDING_LEFT,
    UPSERT_OFFSET_BORDER_TOP,
    UPSERT_OFFSET_BORDER_RIGHT,
    UPSERT_OFFSET_BORDER_BOTTOM,
    UPSERT_OFFSET_BORDER_LEFT,
    UPSERT_OFFSET_FIRST_BASELINE,
  ]
  assert_eq(upsert_offsets.length(), 19)
  for i = 0; i < upsert_offsets.length(); i = i + 1 {
    let off = upsert_offsets[i]
    assert_eq(off, i * 8)
    assert_eq(off % 8, 0)
  }
  assert_eq(
    upsert_offsets[upsert_offsets.length() - 1] + 8,
    WIRE_UPSERT_RECORD_SIZE,
  )

  // Absolute offsets across multiple frame shapes
  let shapes = [(0, 0), (1, 0), (0, 1), (1, 1), (3, 5), (17, 11)]
  for s = 0; s < shapes.length(); s = s + 1 {
    let (rc, uc) = shapes[s]
    let total = checked_frame_byte_length(rc, uc)
    assert_eq(total % 8, 0)
    let rem_sec = WIRE_HEADER_SIZE
    let ups_sec = WIRE_HEADER_SIZE + rc * WIRE_REMOVE_RECORD_SIZE
    assert_eq(rem_sec % 8, 0)
    assert_eq(ups_sec % 8, 0)
    for r = 0; r < rc; r = r + 1 {
      let base = rem_sec + r * WIRE_REMOVE_RECORD_SIZE
      assert_eq(base % 8, 0)
      for f = 0; f < remove_offsets.length(); f = f + 1 {
        assert_eq((base + remove_offsets[f]) % 8, 0)
      }
    }
    for u = 0; u < uc; u = u + 1 {
      let base = ups_sec + u * WIRE_UPSERT_RECORD_SIZE
      assert_eq(base % 8, 0)
      for f = 0; f < upsert_offsets.length(); f = f + 1 {
        assert_eq((base + upsert_offsets[f]) % 8, 0)
      }
    }
    assert_eq(ups_sec + uc * WIRE_UPSERT_RECORD_SIZE, total)
  }
}

///|
test "whitebox: checked_frame_byte_length exact Int32 boundaries and overflow traps" {
  assert_eq(checked_frame_byte_length(0, 0), 16)
  assert_eq(checked_frame_byte_length(1, 0), 32)
  assert_eq(checked_frame_byte_length(0, 1), 168)
  assert_eq(checked_frame_byte_length(2, 3), 16 + 32 + 456)

  // Max valid remove_count with 0 upserts: 16 + 134_217_726 * 16 = 2_147_483_632 <= 2_147_483_647
  assert_eq(checked_frame_byte_length(134_217_726, 0), 2_147_483_632)
  // Next remove_count overflows Int32::MAX by 1 (2_147_483_648)
  let r1 : Result[Int32, WireError] = try
    Ok(checked_frame_byte_length(134_217_727, 0))
  catch {
    e => Err(e)
  }
  assert_eq(r1, Err(LengthOverflow(remove_count=134_217_727, upsert_count=0)))

  // Max valid upsert_count with 0 removes: 16 + 14_128_181 * 152 = 2_147_483_528 <= 2_147_483_647
  assert_eq(checked_frame_byte_length(0, 14_128_181), 2_147_483_528)
  // Next upsert_count overflows Int32::MAX (2_147_483_680)
  let r2 : Result[Int32, WireError] = try
    Ok(checked_frame_byte_length(0, 14_128_182))
  catch {
    e => Err(e)
  }
  assert_eq(r2, Err(LengthOverflow(remove_count=0, upsert_count=14_128_182)))

  // 32-bit wraparound trap: 0x1000_0000 * 16 wraps to 0 in Int32
  let r3 : Result[Int32, WireError] = try
    Ok(checked_frame_byte_length(268_435_456, 0))
  catch {
    e => Err(e)
  }
  assert_eq(r3, Err(LengthOverflow(remove_count=268_435_456, upsert_count=0)))

  // Negative counts rejected before overflow math
  let r4 : Result[Int32, WireError] = try
    Ok(checked_frame_byte_length(-1, 0))
  catch {
    e => Err(e)
  }
  assert_eq(r4, Err(NegativeCount(remove_count=-1, upsert_count=0)))
  let r5 : Result[Int32, WireError] = try
    Ok(checked_frame_byte_length(0, -2147483648))
  catch {
    e => Err(e)
  }
  assert_eq(r5, Err(NegativeCount(remove_count=0, upsert_count=-2147483648)))
}

///|
test "whitebox: ByteSource little-endian readers on BytesView and ArrayView[Byte] slices" {
  let raw : FixedArray[Byte] = FixedArray::make(24, b'\xAA')
  // Write known LE payload starting at offset 5 to test non-zero slice base
  raw.unsafe_write_uint16_le(5, (0x1234U).to_uint16())
  raw.unsafe_write_uint32_le(7, WIRE_MAGIC)
  raw.unsafe_write_uint32_le(11, (-42).reinterpret_as_uint())
  raw.unsafe_write_uint64_le(15, 0x0123_4567_89AB_CDEFUL)

  let av : ArrayView[Byte] = raw[5:23]
  assert_eq(read_u16_le(av, 0), (0x1234U).to_uint16())
  assert_eq(read_u32_le(av, 2), WIRE_MAGIC)
  assert_eq(read_i32_le(av, 6), -42)
  assert_eq(read_u64_le(av, 10), 0x0123_4567_89AB_CDEFUL)

  let bytes = Bytes::from_array(raw[0:24])
  let bv : BytesView = bytes[5:23]
  assert_eq(read_u16_le(bv, 0), (0x1234U).to_uint16())
  assert_eq(read_u32_le(bv, 2), WIRE_MAGIC)
  assert_eq(read_i32_le(bv, 6), -42)
  assert_eq(read_u64_le(bv, 10), 0x0123_4567_89AB_CDEFUL)
}

///|
test "whitebox: WireEncoder buffer clamping, reserve preservation, reset, and growth accounting" {
  let enc = WireEncoder::new(initial_capacity=-64)
  assert_eq(enc.capacity(), 0)
  assert_eq(enc.length(), 0)
  assert_eq(enc.reallocation_count(), 0)

  // Non-positive reserve is a no-op
  enc.reserve(0)
  enc.reserve(-10)
  assert_eq(enc.capacity(), 0)
  assert_eq(enc.reallocation_count(), 0)

  // Encode empty frame grows from 0 -> 256 (1 reallocation)
  let v0 = enc.encode([])
  assert_eq(v0.length(), WIRE_HEADER_SIZE)
  assert_eq(enc.length(), WIRE_HEADER_SIZE)
  assert_eq(enc.capacity(), DEFAULT_INITIAL_CAPACITY)
  assert_eq(enc.reallocation_count(), 1)
  let snap0 = enc.to_bytes()

  // Calling reserve larger than capacity preserves existing encoded bytes in as_view()
  enc.reserve(1024)
  assert_true(enc.capacity() >= 1024)
  assert_eq(enc.length(), WIRE_HEADER_SIZE)
  assert_eq(enc.reallocation_count(), 2)
  assert_eq(enc.to_bytes(), snap0)
  assert_eq(decode_patches_array_view(enc.as_view()), [])

  // reset clears length without shrinking capacity or reallocating
  let cap_before_reset = enc.capacity()
  enc.reset()
  assert_eq(enc.length(), 0)
  assert_eq(enc.as_view().length(), 0)
  assert_eq(enc.capacity(), cap_before_reset)
  assert_eq(enc.reallocation_count(), 2)
}
