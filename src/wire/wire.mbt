///|
/// Little-endian binary protocol magic `"FLAY"` (`0x59414C46`) for single-FFI
/// `LayoutPatch` batch transport across Native (`macOS`/`Win`/`iOS`/`Android`).
pub const WIRE_MAGIC : UInt = 0x59414C46

///|
pub const WIRE_VERSION : Int32 = 1

///|
/// Summary header of a serialized `LayoutPatch` frame buffer.
#derive(Eq, Debug)
pub struct WireFrameHeader {
  magic : UInt
  version : Int32
  patch_count : Int32
}

///|
pub fn WireFrameHeader::for_patches(
  patches : Array[@geom.LayoutPatch],
) -> WireFrameHeader {
  {
    magic: WIRE_MAGIC,
    version: WIRE_VERSION,
    patch_count: patches.length().reinterpret_as_uint().reinterpret_as_int(),
  }
}
