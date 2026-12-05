// Ported from QuantLib v1.44 `ql/math/array.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2009 StatPro Italia srl
// Copyright (C) 2004 Ferdinando Ametrano

///|
/// The C++ Array type is named QlArray here to preserve MoonBit's built-in Array[T].
struct QlArray {
  mut data : FixedArray[Double]
  mut size : Int32
}

///|
pub fn QlArray::new(
  size : Int32,
  fill~ : Double = 0.0,
  increment? : Double,
) -> QlArray raise @base.QlError {
  @base.ql_require(size >= 0, "array size must be nonnegative")
  let data = FixedArray::make(size, fill)
  if increment is Some(step) {
    // Match the source's rounding at each addition.
    for i = 0, value = fill; i < size; i = i + 1, value = value + step {
      data[i] = value
    }
  }
  { data, size, }
}

///|
pub fn QlArray::from_buffer(buffer : FixedArray[Double]) -> QlArray {
  { data: buffer.copy(), size: buffer.length(), }
}

///|
pub fn QlArray::from_iter(values : Iter[Double]) -> QlArray {
  let data = FixedArray::from_iter(values)
  { data, size: data.length(), }
}

///|
pub fn QlArray::length(self : QlArray) -> Int32 {
  self.size
}

///|
pub fn QlArray::is_empty(self : QlArray) -> Bool {
  self.size == 0
}

///|
pub fn QlArray::copy(self : QlArray) -> QlArray {
  let size = self.size
  let data = FixedArray::makei(size, i => self.data[i])
  { data, size, }
}

///|
/// Growth preserves the active prefix and initializes new elements to zero.
/// Shrinkage preserves the backing storage for iterators over retained elements.
pub fn QlArray::resize(
  self : QlArray,
  size : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(size >= 0, "array size must be nonnegative")
  if size > self.size {
    let data = FixedArray::make(size, 0.0)
    self.data.blit_to(data, len=self.size)
    self.data = data
  }
  self.size = size
}

///|
fn QlArray::index_in_bounds(self : QlArray, index : Int32) -> Bool {
  index >= 0 && index < self.size
}

///|
#alias("_[_]")
pub fn QlArray::at(self : QlArray, index : Int32) -> Double {
  if !self.index_in_bounds(index) {
    abort("array index out of bounds")
  }
  self.data[index]
}

///|
#alias("_[_]=_")
pub fn QlArray::set(self : QlArray, index : Int32, value : Double) -> Unit {
  if !self.index_in_bounds(index) {
    abort("array index out of bounds")
  }
  self.data[index] = value
}

///|
pub fn QlArray::get_checked(
  self : QlArray,
  index : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(self.index_in_bounds(index), "array index out of bounds")
  self.data[index]
}

///|
pub fn QlArray::set_checked(
  self : QlArray,
  index : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(self.index_in_bounds(index), "array index out of bounds")
  self.data[index] = value
}

///|
pub fn QlArray::front(self : QlArray) -> Double {
  self[0]
}

///|
pub fn QlArray::back(self : QlArray) -> Double {
  self[self.size - 1]
}

///|
fn QlArray::view(self : QlArray) -> ArrayView[Double] {
  // The logical size never exceeds the backing buffer length.
  self.data.unsafe_view(start=0, end=self.size)
}

///|
/// D0052 maps the C++ iterator pairs to value iterators. Use indexed writes.
pub fn QlArray::iter(self : QlArray) -> Iter[Double] {
  self.view().iter()
}

///|
pub fn QlArray::rev_iter(self : QlArray) -> Iter[Double] {
  self.view().rev_iter()
}

///|
pub impl Eq for QlArray with fn equal(self, other) {
  if self.size != other.size {
    return false
  }
  for i in 0..<self.size {
    if self.data[i] != other.data[i] {
      return false
    }
  }
  true
}

///|
fn QlArray::map_elements(
  self : QlArray,
  operation : (Double) -> Double,
) -> QlArray {
  let size = self.size
  let data = FixedArray::makei(size, i => operation(self.data[i]))
  { data, size, }
}

///|
fn QlArray::combine(
  self : QlArray,
  other : QlArray,
  operation : (Double, Double) -> Double,
) -> QlArray raise @base.QlError {
  @base.ql_require(self.length() == other.length(), "array sizes must match")
  let size = self.size
  let data = FixedArray::makei(size, i => operation(self.data[i], other.data[i]))
  { data, size, }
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
  self.map_elements(value => -value)
}

///|
pub fn QlArray::positive(self : QlArray) -> QlArray {
  self.copy()
}

///|
pub fn QlArray::add_scalar(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => x + value)
}

///|
pub fn QlArray::scalar_add(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => value + x)
}

///|
pub fn QlArray::sub_scalar(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => x - value)
}

///|
pub fn QlArray::scalar_sub(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => value - x)
}

///|
pub fn QlArray::mul_scalar(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => x * value)
}

///|
pub fn QlArray::scalar_mul(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => value * x)
}

///|
pub fn QlArray::div_scalar(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => x / value)
}

///|
pub fn QlArray::scalar_div(self : QlArray, value : Double) -> QlArray {
  self.map_elements(x => value / x)
}

///|
fn QlArray::combine_assign(
  self : QlArray,
  other : QlArray,
  operation : (Double, Double) -> Double,
) -> Unit raise @base.QlError {
  @base.ql_require(self.size == other.size, "array sizes must match")
  for i in 0..<self.size {
    self.data[i] = operation(self.data[i], other.data[i])
  }
}

///|
pub fn QlArray::add_assign(
  self : QlArray,
  other : QlArray,
) -> Unit raise @base.QlError {
  self.combine_assign(other, (a, b) => a + b)
}

///|
pub fn QlArray::sub_assign(
  self : QlArray,
  other : QlArray,
) -> Unit raise @base.QlError {
  self.combine_assign(other, (a, b) => a - b)
}

///|
pub fn QlArray::mul_assign(
  self : QlArray,
  other : QlArray,
) -> Unit raise @base.QlError {
  self.combine_assign(other, (a, b) => a * b)
}

///|
pub fn QlArray::div_assign(
  self : QlArray,
  other : QlArray,
) -> Unit raise @base.QlError {
  self.combine_assign(other, (a, b) => a / b)
}

///|
fn QlArray::map_assign(self : QlArray, operation : (Double) -> Double) -> Unit {
  for i in 0..<self.size {
    self.data[i] = operation(self.data[i])
  }
}

///|
pub fn QlArray::add_scalar_assign(self : QlArray, value : Double) -> Unit {
  self.map_assign(x => x + value)
}

///|
pub fn QlArray::sub_scalar_assign(self : QlArray, value : Double) -> Unit {
  self.map_assign(x => x - value)
}

///|
pub fn QlArray::mul_scalar_assign(self : QlArray, value : Double) -> Unit {
  self.map_assign(x => x * value)
}

///|
pub fn QlArray::div_scalar_assign(self : QlArray, value : Double) -> Unit {
  self.map_assign(x => x / value)
}

///|
fn QlArray::inner_product(self : QlArray, other : QlArray) -> Double {
  for i = 0, sum = 0.0; i < self.size; i = i + 1 {
    let product = self.data[i] * other.data[i]
    continue i + 1, sum + product
  } nobreak {
    sum
  }
}

///|
pub fn QlArray::dot_product(
  self : QlArray,
  other : QlArray,
) -> Double raise @base.QlError {
  @base.ql_require(
    self.size == other.size,
    "arrays with different sizes (" +
    self.size.to_string() +
    ", " +
    other.size.to_string() +
    ") cannot be multiplied",
  )
  self.inner_product(other)
}

///|
pub fn QlArray::norm2(self : QlArray) -> Double {
  self.inner_product(self).sqrt()
}

///|
pub fn QlArray::abs(self : QlArray) -> QlArray {
  self.map_elements(Double::abs)
}

///|
pub fn QlArray::exp(self : QlArray) -> QlArray {
  self.map_elements(@math.exp)
}

///|
pub fn QlArray::log(self : QlArray) -> QlArray {
  self.map_elements(@math.ln)
}

///|
pub fn QlArray::sqrt(self : QlArray) -> QlArray {
  self.map_elements(Double::sqrt)
}

///|
pub fn QlArray::pow(self : QlArray, exponent : Double) -> QlArray {
  self.map_elements(x => @math.pow(x, exponent))
}

///|
pub impl Show for QlArray with fn output(self, out) {
  out.write_iter(self.iter(), prefix="[ ", suffix=" ]", sep="; ")
}
