///|
const DOUBLE_EXP_MASK : UInt64 = 0x7FF0_0000_0000_0000UL

///|
priv trait ByteSource {
  byte_len(Self) -> Int32
  byte_at(Self, Int32) -> Byte
}

///|
impl ByteSource for BytesView with byte_len(self) {
  self.length()
}

///|
impl ByteSource for BytesView with byte_at(self, idx) {
  self[idx]
}

///|
impl ByteSource for ArrayView[Byte] with byte_len(self) {
  self.length()
}

///|
impl ByteSource for ArrayView[Byte] with byte_at(self, idx) {
  self[idx]
}

///|
fn[S : ByteSource] read_u16_le(src : S, offset : Int32) -> UInt16 {
  let b0 = src.byte_at(offset).to_uint()
  let b1 = src.byte_at(offset + 1).to_uint()
  (b0 | (b1 << 8)).to_uint16()
}

///|
fn[S : ByteSource] read_u32_le(src : S, offset : Int32) -> UInt32 {
  let b0 = src.byte_at(offset).to_uint()
  let b1 = src.byte_at(offset + 1).to_uint()
  let b2 = src.byte_at(offset + 2).to_uint()
  let b3 = src.byte_at(offset + 3).to_uint()
  b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
}

///|
fn[S : ByteSource] read_i32_le(src : S, offset : Int32) -> Int32 {
  read_u32_le(src, offset).reinterpret_as_int()
}

///|
fn[S : ByteSource] read_u64_le(src : S, offset : Int32) -> UInt64 {
  let lo = read_u32_le(src, offset).to_uint64()
  let hi = read_u32_le(src, offset + 4).to_uint64()
  lo | (hi << 32)
}

///|
fn[S : ByteSource] read_finite_double_le(
  src : S,
  record_base : Int32,
  record_index : Int32,
  field_offset : Int32,
) -> Double raise WireError {
  let bits = read_u64_le(src, record_base + field_offset)
  if (bits & DOUBLE_EXP_MASK) == DOUBLE_EXP_MASK {
    raise NonFiniteFloat(record_index~, field_offset~, bits~)
  }
  let value = bits.reinterpret_as_double()
  match @geom.try_finite(value) {
    Some(clean) => clean
    None => raise NonFiniteFloat(record_index~, field_offset~, bits~)
  }
}

///|
fn[S : ByteSource] read_non_negative_double_le(
  src : S,
  record_base : Int32,
  record_index : Int32,
  field_offset : Int32,
) -> Double raise WireError {
  let value = read_finite_double_le(src, record_base, record_index, field_offset)
  if value < 0.0 {
    raise NegativeDimension(record_index~, field_offset~, value~)
  }
  value
}

///|
fn[S : ByteSource] decode_header_from(src : S) -> WireHeader raise WireError {
  let actual_len = src.byte_len()
  if actual_len < WIRE_HEADER_SIZE {
    raise Truncated(expected=WIRE_HEADER_SIZE, actual=actual_len)
  }
  let magic = read_u32_le(src, HEADER_OFFSET_MAGIC)
  if magic != WIRE_MAGIC {
    raise InvalidMagic(magic)
  }
  let version = read_u16_le(src, HEADER_OFFSET_VERSION)
  if version != WIRE_VERSION {
    raise UnsupportedVersion(version)
  }
  let flags = read_u16_le(src, HEADER_OFFSET_FLAGS)
  if flags != WIRE_HEADER_FLAGS_NONE {
    raise UnsupportedFlags(flags)
  }
  let remove_count = read_i32_le(src, HEADER_OFFSET_REMOVE_COUNT)
  let upsert_count = read_i32_le(src, HEADER_OFFSET_UPSERT_COUNT)
  let expected_byte_length = checked_frame_byte_length(
    remove_count, upsert_count,
  )
  { magic, version, flags, remove_count, upsert_count, expected_byte_length }
}

///|
fn[S : ByteSource] decode_patches_from(
  src : S,
) -> Array[@geom.LayoutPatch] raise WireError {
  let header = decode_header_from(src)
  let actual_len = src.byte_len()
  let expected = header.expected_byte_length
  if actual_len < expected {
    raise Truncated(expected~, actual=actual_len)
  }
  if actual_len > expected {
    raise TrailingBytes(expected~, actual=actual_len)
  }

  let total_records = header.remove_count + header.upsert_count
  let patches : Array[@geom.LayoutPatch] = Array(capacity=total_records)

  let mut remove_off = header.remove_section_offset()
  for i = 0; i < header.remove_count; i = i + 1 {
    let user_tag = read_u64_le(src, remove_off + REMOVE_OFFSET_USER_TAG)
    let node_id = @geom.LayoutNodeId::from_u64(
      read_u64_le(src, remove_off + REMOVE_OFFSET_NODE_ID),
    )
    patches.push(@geom.LayoutPatch::Remove(node_id~, user_tag~))
    remove_off = remove_off + WIRE_REMOVE_RECORD_SIZE
  }

  let unknown_flag_mask = UPSERT_FLAG_HAS_FIRST_BASELINE.lnot()
  let mut upsert_off = header.upsert_section_offset()
  for record_index = 0
      record_index < header.upsert_count
      record_index = record_index + 1 {
    let user_tag = read_u64_le(src, upsert_off + UPSERT_OFFSET_USER_TAG)
    let node_id = @geom.LayoutNodeId::from_u64(
      read_u64_le(src, upsert_off + UPSERT_OFFSET_NODE_ID),
    )
    let shaped_text_id = @geom.ShapedTextId::from_u64(
      read_u64_le(src, upsert_off + UPSERT_OFFSET_SHAPED_TEXT_ID),
    )
    let record_flags = read_u64_le(src, upsert_off + UPSERT_OFFSET_RECORD_FLAGS)
    if (record_flags & unknown_flag_mask) != 0UL {
      raise InvalidRecordFlags(record_index~, flags=record_flags)
    }

    let rx = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_RECT_X,
    )
    let ry = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_RECT_Y,
    )
    let rw = read_non_negative_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_RECT_WIDTH,
    )
    let rh = read_non_negative_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_RECT_HEIGHT,
    )
    let cw = read_non_negative_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_CONTENT_WIDTH,
    )
    let ch = read_non_negative_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_CONTENT_HEIGHT,
    )
    let pt = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_PADDING_TOP,
    )
    let pr = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_PADDING_RIGHT,
    )
    let pb = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_PADDING_BOTTOM,
    )
    let pl = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_PADDING_LEFT,
    )
    let bt = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_BORDER_TOP,
    )
    let br = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_BORDER_RIGHT,
    )
    let bb = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_BORDER_BOTTOM,
    )
    let bl = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_BORDER_LEFT,
    )
    let baseline_val = read_finite_double_le(
      src, upsert_off, record_index, UPSERT_OFFSET_FIRST_BASELINE,
    )
    let first_baseline = if (record_flags & UPSERT_FLAG_HAS_FIRST_BASELINE) !=
      0UL {
      Some(baseline_val)
    } else {
      None
    }

    let rect = match @geom.Rect::try_new(rx, ry, rw, rh) {
      Some(r) => r
      None =>
        raise NonFiniteFloat(
          record_index~,
          field_offset=UPSERT_OFFSET_RECT_X,
          bits=0UL,
        )
    }
    let content_size = match @geom.Size::try_new(cw, ch) {
      Some(s) => s
      None =>
        raise NonFiniteFloat(
          record_index~,
          field_offset=UPSERT_OFFSET_CONTENT_WIDTH,
          bits=0UL,
        )
    }
    let padding = match @geom.Edges::try_new(pt, pr, pb, pl) {
      Some(e) => e
      None =>
        raise NonFiniteFloat(
          record_index~,
          field_offset=UPSERT_OFFSET_PADDING_TOP,
          bits=0UL,
        )
    }
    let border = match @geom.Edges::try_new(bt, br, bb, bl) {
      Some(e) => e
      None =>
        raise NonFiniteFloat(
          record_index~,
          field_offset=UPSERT_OFFSET_BORDER_TOP,
          bits=0UL,
        )
    }
    let frame = @geom.LayoutFrame::new(
      rect~,
      content_size~,
      padding~,
      border~,
      first_baseline~,
      shaped_text_id~,
    )
    patches.push(@geom.LayoutPatch::Upsert(node_id~, user_tag~, frame~))
    upsert_off = upsert_off + WIRE_UPSERT_RECORD_SIZE
  }

  patches
}

///|
/// Decodes and validates the 16-byte wire frame header from `Bytes` without
/// rejecting trailing record payload bytes.
pub fn decode_header(data : Bytes) -> WireHeader raise WireError {
  decode_header_from(data[:])
}

///|
/// Decodes and validates the 16-byte wire frame header from a zero-copy
/// `BytesView` without rejecting trailing record payload bytes.
pub fn decode_header_view(data : BytesView) -> WireHeader raise WireError {
  decode_header_from(data)
}

///|
/// Decodes and validates the 16-byte wire frame header from a zero-copy
/// `ArrayView[Byte]` without rejecting trailing record payload bytes.
pub fn decode_header_array_view(
  data : ArrayView[Byte],
) -> WireHeader raise WireError {
  decode_header_from(data)
}

///|
/// Decodes a complete binary wire frame from `Bytes`.
pub fn decode_patches(
  data : Bytes,
) -> Array[@geom.LayoutPatch] raise WireError {
  decode_patches_from(data[:])
}

///|
/// Decodes a complete binary wire frame from a zero-copy `BytesView`.
pub fn decode_patches_view(
  data : BytesView,
) -> Array[@geom.LayoutPatch] raise WireError {
  decode_patches_from(data)
}

///|
/// Decodes a complete binary wire frame from a zero-copy `ArrayView[Byte]`.
pub fn decode_patches_array_view(
  data : ArrayView[Byte],
) -> Array[@geom.LayoutPatch] raise WireError {
  decode_patches_from(data)
}
