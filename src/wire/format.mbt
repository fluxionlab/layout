///|
/// Little-endian ASCII magic `"FXLW"` (`b'F'`, `b'X'`, `b'L'`, `b'W'`).
pub const WIRE_MAGIC : UInt32 = 0x574C5846U

///|
/// Current binary wire protocol version (`1`).
pub const WIRE_VERSION : UInt16 = 1

///|
/// Reserved frame header flags value (must be `0` in version 1).
pub const WIRE_HEADER_FLAGS_NONE : UInt16 = 0

///|
/// Fixed frame header size in bytes (`16`, naturally 8-byte aligned).
pub const WIRE_HEADER_SIZE : Int32 = 16

///|
/// Fixed `Remove` record stride in bytes (`16 = 2 * 8`, naturally 8-byte aligned).
pub const WIRE_REMOVE_RECORD_SIZE : Int32 = 16

///|
/// Fixed `Upsert` record stride in bytes (`152 = 19 * 8`, naturally 8-byte aligned).
pub const WIRE_UPSERT_RECORD_SIZE : Int32 = 152

///|
/// Header field offsets relative to buffer start (bytes).
pub const HEADER_OFFSET_MAGIC : Int32 = 0

///|
pub const HEADER_OFFSET_VERSION : Int32 = 4

///|
pub const HEADER_OFFSET_FLAGS : Int32 = 6

///|
pub const HEADER_OFFSET_REMOVE_COUNT : Int32 = 8

///|
pub const HEADER_OFFSET_UPSERT_COUNT : Int32 = 12

///|
/// `Remove` record field offsets relative to record start (all `% 8 == 0`).
pub const REMOVE_OFFSET_USER_TAG : Int32 = 0

///|
pub const REMOVE_OFFSET_NODE_ID : Int32 = 8

///|
/// `Upsert` record flag bit indicating `first_baseline` is `Some(...)`.
pub const UPSERT_FLAG_HAS_FIRST_BASELINE : UInt64 = 1UL

///|
/// `Upsert` record field offsets relative to record start (all 19 fields `% 8 == 0`).
pub const UPSERT_OFFSET_USER_TAG : Int32 = 0

///|
pub const UPSERT_OFFSET_NODE_ID : Int32 = 8

///|
pub const UPSERT_OFFSET_SHAPED_TEXT_ID : Int32 = 16

///|
pub const UPSERT_OFFSET_RECORD_FLAGS : Int32 = 24

///|
pub const UPSERT_OFFSET_RECT_X : Int32 = 32

///|
pub const UPSERT_OFFSET_RECT_Y : Int32 = 40

///|
pub const UPSERT_OFFSET_RECT_WIDTH : Int32 = 48

///|
pub const UPSERT_OFFSET_RECT_HEIGHT : Int32 = 56

///|
pub const UPSERT_OFFSET_CONTENT_WIDTH : Int32 = 64

///|
pub const UPSERT_OFFSET_CONTENT_HEIGHT : Int32 = 72

///|
pub const UPSERT_OFFSET_PADDING_TOP : Int32 = 80

///|
pub const UPSERT_OFFSET_PADDING_RIGHT : Int32 = 88

///|
pub const UPSERT_OFFSET_PADDING_BOTTOM : Int32 = 96

///|
pub const UPSERT_OFFSET_PADDING_LEFT : Int32 = 104

///|
pub const UPSERT_OFFSET_BORDER_TOP : Int32 = 112

///|
pub const UPSERT_OFFSET_BORDER_RIGHT : Int32 = 120

///|
pub const UPSERT_OFFSET_BORDER_BOTTOM : Int32 = 128

///|
pub const UPSERT_OFFSET_BORDER_LEFT : Int32 = 136

///|
pub const UPSERT_OFFSET_FIRST_BASELINE : Int32 = 144

///|
const INT32_MAX_I64 : Int64 = 2147483647L

///|
/// Computes the total wire frame byte length for `(remove_count, upsert_count)`
/// using 64-bit arithmetic to prevent 32-bit multiplication or addition wraparound.
pub fn checked_frame_byte_length(
  remove_count : Int32,
  upsert_count : Int32,
) -> Int32 raise WireError {
  if remove_count < 0 || upsert_count < 0 {
    raise NegativeCount(remove_count~, upsert_count~)
  }
  let expected_i64 = WIRE_HEADER_SIZE.to_int64() +
    remove_count.to_int64() * WIRE_REMOVE_RECORD_SIZE.to_int64() +
    upsert_count.to_int64() * WIRE_UPSERT_RECORD_SIZE.to_int64()
  if expected_i64 > INT32_MAX_I64 {
    raise LengthOverflow(remove_count~, upsert_count~)
  }
  expected_i64.to_int()
}

///|
/// Validated 16-byte binary wire frame header.
#derive(Eq, Hash, Debug)
pub struct WireHeader {
  priv magic : UInt32
  priv version : UInt16
  priv flags : UInt16
  priv remove_count : Int32
  priv upsert_count : Int32
  priv expected_byte_length : Int32
}

///|
pub fn WireHeader::magic(self : WireHeader) -> UInt32 {
  self.magic
}

///|
pub fn WireHeader::version(self : WireHeader) -> UInt16 {
  self.version
}

///|
pub fn WireHeader::flags(self : WireHeader) -> UInt16 {
  self.flags
}

///|
pub fn WireHeader::remove_count(self : WireHeader) -> Int32 {
  self.remove_count
}

///|
pub fn WireHeader::upsert_count(self : WireHeader) -> Int32 {
  self.upsert_count
}

///|
/// Expected total byte length of the complete wire frame (header + records).
pub fn WireHeader::expected_byte_length(self : WireHeader) -> Int32 {
  self.expected_byte_length
}

///|
/// Byte offset where the `Remove` record section begins (always `16`).
pub fn WireHeader::remove_section_offset(self : WireHeader) -> Int32 {
  ignore(self)
  WIRE_HEADER_SIZE
}

///|
/// Byte offset where the `Upsert` record section begins
/// (`16 + remove_count * 16`, always a multiple of `8`).
pub fn WireHeader::upsert_section_offset(self : WireHeader) -> Int32 {
  WIRE_HEADER_SIZE + self.remove_count * WIRE_REMOVE_RECORD_SIZE
}
