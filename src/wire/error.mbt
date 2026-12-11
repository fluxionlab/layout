///|
/// Strongly-typed decoding and framing errors for the binary wire protocol.
///
/// Constructors are read-only outside this package so external callers can
/// pattern-match every variant while being unable to forge malformed values
/// (such as injecting `NaN` into `NegativeDimension`).
#derive(Eq, Debug)
pub suberror WireError {
  InvalidMagic(UInt32)
  UnsupportedVersion(UInt16)
  UnsupportedFlags(UInt16)
  NegativeCount(remove_count~ : Int32, upsert_count~ : Int32)
  LengthOverflow(remove_count~ : Int32, upsert_count~ : Int32)
  Truncated(expected~ : Int32, actual~ : Int32)
  TrailingBytes(expected~ : Int32, actual~ : Int32)
  InvalidRecordFlags(record_index~ : Int32, flags~ : UInt64)
  NonFiniteFloat(record_index~ : Int32, field_offset~ : Int32, bits~ : UInt64)
  NegativeDimension(
    record_index~ : Int32,
    field_offset~ : Int32,
    value~ : Double
  )
}
