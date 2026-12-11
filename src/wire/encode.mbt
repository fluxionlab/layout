///|
const DEFAULT_INITIAL_CAPACITY : Int32 = 256

///|
fn count_patches(patches : Array[@geom.LayoutPatch]) -> (Int32, Int32) {
  let mut remove_count = 0
  let mut upsert_count = 0
  let n = patches.length()
  for i = 0; i < n; i = i + 1 {
    match patches[i] {
      @geom.LayoutPatch::Remove(..) => remove_count = remove_count + 1
      @geom.LayoutPatch::Upsert(..) => upsert_count = upsert_count + 1
    }
  }
  (remove_count, upsert_count)
}

///|
fn compute_encode_byte_length(
  remove_count : Int32,
  upsert_count : Int32,
) -> Int32 {
  let total_i64 = WIRE_HEADER_SIZE.to_int64() +
    remove_count.to_int64() * WIRE_REMOVE_RECORD_SIZE.to_int64() +
    upsert_count.to_int64() * WIRE_UPSERT_RECORD_SIZE.to_int64()
  if total_i64 > INT32_MAX_I64 {
    abort("wire frame byte length exceeds Int32::MAX")
  }
  total_i64.to_int()
}

///|
/// Shared single-kernel dual-cursor wire frame encoder.
///
/// Writes the 16-byte header followed by all `Remove` records and then all
/// `Upsert` records in a single pass over `patches` without allocating any
/// temporary sorting arrays, preserving input relative order within each
/// section.
fn write_frame_into(
  dst : FixedArray[Byte],
  patches : Array[@geom.LayoutPatch],
  remove_count : Int32,
  upsert_count : Int32,
) -> Int32 {
  dst.unsafe_write_uint32_le(HEADER_OFFSET_MAGIC, WIRE_MAGIC)
  dst.unsafe_write_uint16_le(HEADER_OFFSET_VERSION, WIRE_VERSION)
  dst.unsafe_write_uint16_le(HEADER_OFFSET_FLAGS, WIRE_HEADER_FLAGS_NONE)
  dst.unsafe_write_uint32_le(
    HEADER_OFFSET_REMOVE_COUNT,
    remove_count.reinterpret_as_uint(),
  )
  dst.unsafe_write_uint32_le(
    HEADER_OFFSET_UPSERT_COUNT,
    upsert_count.reinterpret_as_uint(),
  )

  let mut remove_off = WIRE_HEADER_SIZE
  let mut upsert_off = WIRE_HEADER_SIZE +
    remove_count * WIRE_REMOVE_RECORD_SIZE
  let n = patches.length()
  for i = 0; i < n; i = i + 1 {
    match patches[i] {
      @geom.LayoutPatch::Remove(node_id~, user_tag~) => {
        dst.unsafe_write_uint64_le(remove_off + REMOVE_OFFSET_USER_TAG, user_tag)
        dst.unsafe_write_uint64_le(
          remove_off + REMOVE_OFFSET_NODE_ID,
          node_id.to_u64(),
        )
        remove_off = remove_off + WIRE_REMOVE_RECORD_SIZE
      }
      @geom.LayoutPatch::Upsert(node_id~, user_tag~, frame~) => {
        let rect = frame.rect()
        let content = frame.content_size()
        let padding = frame.padding()
        let border = frame.border()
        let (record_flags, baseline_bits) = match frame.first_baseline() {
          Some(b) => (UPSERT_FLAG_HAS_FIRST_BASELINE, b.reinterpret_as_uint64())
          None => (0UL, 0UL)
        }
        dst.unsafe_write_uint64_le(upsert_off + UPSERT_OFFSET_USER_TAG, user_tag)
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_NODE_ID,
          node_id.to_u64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_SHAPED_TEXT_ID,
          frame.shaped_text_id().to_u64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_RECORD_FLAGS,
          record_flags,
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_RECT_X,
          rect.x().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_RECT_Y,
          rect.y().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_RECT_WIDTH,
          rect.width().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_RECT_HEIGHT,
          rect.height().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_CONTENT_WIDTH,
          content.width().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_CONTENT_HEIGHT,
          content.height().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_PADDING_TOP,
          padding.top().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_PADDING_RIGHT,
          padding.right().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_PADDING_BOTTOM,
          padding.bottom().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_PADDING_LEFT,
          padding.left().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_BORDER_TOP,
          border.top().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_BORDER_RIGHT,
          border.right().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_BORDER_BOTTOM,
          border.bottom().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_BORDER_LEFT,
          border.left().reinterpret_as_uint64(),
        )
        dst.unsafe_write_uint64_le(
          upsert_off + UPSERT_OFFSET_FIRST_BASELINE,
          baseline_bits,
        )
        upsert_off = upsert_off + WIRE_UPSERT_RECORD_SIZE
      }
    }
  }
  upsert_off
}

///|
/// Reusable flat binary wire encoder that retains its contiguous byte buffer
/// across frames to achieve zero steady-state reallocations.
pub struct WireEncoder {
  priv mut buf : FixedArray[Byte]
  priv mut len : Int32
  priv mut realloc_count : Int32
}

///|
/// Creates a `WireEncoder` pre-allocated with `initial_capacity` bytes
/// (negative values are clamped to `0`). `reallocation_count()` starts at `0`.
pub fn WireEncoder::new(
  initial_capacity? : Int32 = DEFAULT_INITIAL_CAPACITY,
) -> WireEncoder {
  let cap = if initial_capacity < 0 { 0 } else { initial_capacity }
  { buf: FixedArray::make(cap, b'\x00'), len: 0, realloc_count: 0 }
}

///|
fn WireEncoder::ensure_capacity(
  self : WireEncoder,
  required : Int32,
  preserve_len~ : Bool,
) -> Unit {
  if required <= self.buf.length() {
    return
  }
  let cur_cap = self.buf.length().to_int64()
  let req_i64 = required.to_int64()
  let mut next_cap = if cur_cap < DEFAULT_INITIAL_CAPACITY.to_int64() {
    DEFAULT_INITIAL_CAPACITY.to_int64()
  } else {
    cur_cap * 2L
  }
  while next_cap < req_i64 && next_cap < INT32_MAX_I64 {
    next_cap = next_cap * 2L
  }
  if next_cap > INT32_MAX_I64 {
    next_cap = INT32_MAX_I64
  }
  let next_buf = FixedArray::make(next_cap.to_int(), b'\x00')
  if preserve_len && self.len > 0 {
    self.buf.blit_to(next_buf, len=self.len)
  }
  self.buf = next_buf
  self.realloc_count = self.realloc_count + 1
}

///|
/// Ensures the internal backing buffer can hold at least `byte_capacity` bytes
/// without reallocating on subsequent encodes up to that size.
pub fn WireEncoder::reserve(self : WireEncoder, byte_capacity : Int32) -> Unit {
  if byte_capacity <= 0 {
    return
  }
  self.ensure_capacity(byte_capacity, preserve_len=true)
}

///|
/// Resets the current encoded frame length to `0` while keeping the backing
/// buffer allocation intact for reuse.
pub fn WireEncoder::reset(self : WireEncoder) -> Unit {
  self.len = 0
}

///|
/// Encodes `patches` into the internal reusable buffer and returns a zero-copy
/// `ArrayView[Byte]` valid for synchronous consumption before the next
/// `encode`/`reset` call.
pub fn WireEncoder::encode(
  self : WireEncoder,
  patches : Array[@geom.LayoutPatch],
) -> ArrayView[Byte] {
  let (remove_count, upsert_count) = count_patches(patches)
  let total_bytes = compute_encode_byte_length(remove_count, upsert_count)
  self.ensure_capacity(total_bytes, preserve_len=false)
  self.len = write_frame_into(self.buf, patches, remove_count, upsert_count)
  self.buf[0:self.len]
}

///|
/// Encodes `patches` into the internal reusable buffer and returns an
/// independent immutable `Bytes` snapshot of the encoded frame.
pub fn WireEncoder::encode_to_bytes(
  self : WireEncoder,
  patches : Array[@geom.LayoutPatch],
) -> Bytes {
  let view = self.encode(patches)
  Bytes::from_array(view)
}

///|
/// Returns a zero-copy view of the most recently encoded frame bytes.
pub fn WireEncoder::as_view(self : WireEncoder) -> ArrayView[Byte] {
  self.buf[0:self.len]
}

///|
/// Returns an independent immutable `Bytes` copy of the most recently encoded
/// frame bytes.
pub fn WireEncoder::to_bytes(self : WireEncoder) -> Bytes {
  Bytes::from_array(self.buf[0:self.len])
}

///|
/// Byte length of the most recently encoded frame (`0` before encoding or
/// after `reset()`).
pub fn WireEncoder::length(self : WireEncoder) -> Int32 {
  self.len
}

///|
/// Current backing buffer capacity in bytes.
pub fn WireEncoder::capacity(self : WireEncoder) -> Int32 {
  self.buf.length()
}

///|
/// Number of times the backing buffer has been reallocated since construction.
pub fn WireEncoder::reallocation_count(self : WireEncoder) -> Int32 {
  self.realloc_count
}

///|
/// One-shot convenience encoder producing an immutable `Bytes` frame identical
/// byte-for-byte to `WireEncoder::encode_to_bytes`.
pub fn encode_patches(patches : Array[@geom.LayoutPatch]) -> Bytes {
  let (remove_count, upsert_count) = count_patches(patches)
  let total_bytes = compute_encode_byte_length(remove_count, upsert_count)
  let dst = FixedArray::make(total_bytes, b'\x00')
  let written = write_frame_into(dst, patches, remove_count, upsert_count)
  Bytes::from_array(dst[0:written])
}
