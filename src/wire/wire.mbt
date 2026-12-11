///|
/// Little-endian binary protocol magic `"FLAY"` (`0x59414C46`) for single-FFI
/// `LayoutPatch` batch transport across Native (`macOS`/`Win`/`iOS`/`Android`).
pub const WIRE_MAGIC : UInt = 0x59414C46

///|
pub const WIRE_VERSION : Int32 = 1

///|
/// 16-byte header size (`4 * 4` bytes, naturally 8-byte aligned so following
/// `UInt64` `user_tag` and `Double` `f64` coordinates never incur C struct
/// padding drift).
pub const WIRE_HEADER_BYTES : Int32 = 16

///|
/// Per-patch record byte sizes (8-byte multiples):
/// - `Remove`: `opcode(4) + pad(4) + user_tag(8)` = 16 bytes
/// - `Upsert`: `opcode(4) + shaped_text_id(4) + user_tag(8) + 8 * f64(64)` = 80 bytes
pub const WIRE_REMOVE_RECORD_BYTES : Int32 = 16

///|
pub const WIRE_UPSERT_RECORD_BYTES : Int32 = 80

///|
/// Exact 16-byte 8-byte-aligned header of a serialized `LayoutPatch` buffer.
#derive(Eq, Debug)
pub struct WireFrameHeader {
  magic : UInt
  version : Int32
  patch_count : Int32
  byte_length : Int32
}

///|
pub fn WireFrameHeader::for_patches(
  patches : Array[@geom.LayoutPatch],
) -> WireFrameHeader {
  let mut bytes = WIRE_HEADER_BYTES
  for i = 0; i < patches.length(); i = i + 1 {
    bytes += match patches[i] {
      Remove(..) => WIRE_REMOVE_RECORD_BYTES
      Upsert(..) => WIRE_UPSERT_RECORD_BYTES
    }
  }
  {
    magic: WIRE_MAGIC,
    version: WIRE_VERSION,
    patch_count: patches.length(),
    byte_length: bytes,
  }
}
