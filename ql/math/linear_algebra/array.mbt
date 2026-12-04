// Ported from QuantLib v1.44 `ql/math/array.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2009 StatPro Italia srl
// Copyright (C) 2004 Ferdinando Ametrano

///|
struct QlArray(FixedArray[Double])

///|
pub fn QlArray::new(
  size : Int32,
  fill~ : Double = 0.0,
) -> QlArray raise @base.QlError {
  @base.ql_require(size >= 0, "array size must be nonnegative")
  QlArray(FixedArray::make(size, fill))
}

///|
pub fn QlArray::from_buffer(buffer : FixedArray[Double]) -> QlArray {
  QlArray(buffer.copy())
}

///|
pub fn QlArray::length(self : QlArray) -> Int32 {
  self.0.length()
}

///|
pub fn QlArray::copy(self : QlArray) -> QlArray {
  QlArray(self.0.copy())
}

///|
#alias("_[_]")
pub fn QlArray::at(self : QlArray, index : Int32) -> Double {
  self.0[index]
}

///|
#alias("_[_]=_")
pub fn QlArray::set(self : QlArray, index : Int32, value : Double) -> Unit {
  self.0[index] = value
}

///|
pub fn QlArray::get_checked(
  self : QlArray,
  index : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.length(),
    "array index out of bounds",
  )
  self[index]
}

///|
pub fn QlArray::set_checked(
  self : QlArray,
  index : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.length(),
    "array index out of bounds",
  )
  self[index] = value
}

///|
fn QlArray::combine(
  self : QlArray,
  other : QlArray,
  operation : (Double, Double) -> Double,
) -> QlArray raise @base.QlError {
  @base.ql_require(self.length() == other.length(), "array sizes must match")
  QlArray(self.0.mapi(fn(index, value) { operation(value, other[index]) }))
}

///|
/// Adds corresponding elements. Raises if the lengths differ.
pub fn QlArray::add_checked(
  self : QlArray,
  other : QlArray,
) -> QlArray raise @base.QlError {
  self.combine(other, fn(a, b) { a + b })
}

///|
/// Subtracts corresponding elements. Raises if the lengths differ.
pub fn QlArray::sub_checked(
  self : QlArray,
  other : QlArray,
) -> QlArray raise @base.QlError {
  self.combine(other, fn(a, b) { a - b })
}

///|
/// Multiplies corresponding elements. Raises if the lengths differ.
pub fn QlArray::mul_checked(
  self : QlArray,
  other : QlArray,
) -> QlArray raise @base.QlError {
  self.combine(other, fn(a, b) { a * b })
}

///|
/// Divides corresponding elements. Raises if the lengths differ.
pub fn QlArray::div_checked(
  self : QlArray,
  other : QlArray,
) -> QlArray raise @base.QlError {
  self.combine(other, fn(a, b) { a / b })
}

///|
pub impl Add for QlArray with fn add(self, other) {
  self.add_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Sub for QlArray with fn sub(self, other) {
  self.sub_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Mul for QlArray with fn mul(self, other) {
  self.mul_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Div for QlArray with fn div(self, other) {
  self.div_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Neg for QlArray with fn neg(self) {
  QlArray(self.0.map(fn(value) { -value }))
}
