// Ported from QuantLib v1.44 ql/math/pascaltriangle.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// Cached Pascal triangle coefficients.
pub struct PascalTriangle(Unit)

///|
let pascal_coefficients : Ref[Array[Array[UInt64]]] = Ref([])

///|
pub fn PascalTriangle::get(order : Int32) -> Array[UInt64] raise @base.QlError {
  @base.ql_require(order >= 0, "Pascal order must be nonnegative")
  if pascal_coefficients.val.is_empty() {
    pascal_coefficients.val.push([1UL])
  }
  while pascal_coefficients.val.length() <= order {
    next_order()
  }
  pascal_coefficients.val[order].copy()
}

///|
fn next_order() -> Unit {
  let previous = pascal_coefficients.val[pascal_coefficients.val.length() - 1]
  let next = Array::make(previous.length() + 1, 1UL)
  for index in 1..<previous.length() {
    next[index] = previous[index - 1] + previous[index]
  }
  pascal_coefficients.val.push(next)
}
