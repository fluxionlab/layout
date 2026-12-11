///|
/// Sanitizes a `Double` to a finite value with `-0.0` normalized to `+0.0`.
/// Non-finite inputs (`NaN`, `+Inf`, `-Inf`) are mapped to `0.0`.
pub fn sanitize_finite(v : Double) -> Double {
  if v.is_nan() || v.is_inf() || v == 0.0 {
    0.0
  } else {
    v
  }
}

///|
/// Sanitizes a `Double` to a finite non-negative value (`>= 0.0`) with `-0.0`
/// normalized to `+0.0`. Non-finite or negative inputs are mapped to `0.0`.
pub fn sanitize_non_negative(v : Double) -> Double {
  if v.is_nan() || v.is_inf() || v <= 0.0 {
    0.0
  } else {
    v
  }
}

///|
/// Returns `Some(v)` if `v` is finite (normalizing `-0.0` to `+0.0`),
/// or `None` for `NaN`, `+Inf`, and `-Inf`.
pub fn try_finite(v : Double) -> Double? {
  if v.is_nan() || v.is_inf() {
    None
  } else if v == 0.0 {
    Some(0.0)
  } else {
    Some(v)
  }
}

///|
/// Returns `Some(v)` if `v` is finite and strictly positive (`> 0.0`),
/// or `None` otherwise.
pub fn try_positive_finite(v : Double) -> Double? {
  if v.is_nan() || v.is_inf() || v <= 0.0 {
    None
  } else {
    Some(v)
  }
}
