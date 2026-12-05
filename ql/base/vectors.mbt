// Ported from QuantLib v1.44 `ql/utilities/vectors.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 StatPro Italia srl

///|
/// Returns the indexed element, the final element when the index is in range,
/// the final element for an out-of-range index, or the default when empty.
/// The default has type T. C++ permits an independent default type U and casts
/// it only for an empty vector. Callers convert explicitly at the call site
/// (D0041), for example by using `0.0` or `integer.to_double()` for Double.
pub fn[T] get(values : ArrayView[T], index : Size, default_value : T) -> T {
  if values.length() == 0 {
    default_value
  } else if index >= 0 && index < values.length() {
    values[index]
  } else {
    values[values.length() - 1]
  }
}
