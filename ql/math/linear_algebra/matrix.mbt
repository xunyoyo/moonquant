// Ported from QuantLib v1.44 `ql/math/matrix.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2015 Michael von den Driesch

///|
struct Matrix {
  rows : Int32
  columns : Int32
  buffer : FixedArray[Double]
}

///|
pub fn Matrix::new(
  rows : Int32,
  columns : Int32,
  fill~ : Double = 0.0,
) -> Matrix raise @base.QlError {
  @base.ql_require(
    rows >= 0 && columns >= 0,
    "matrix dimensions must be nonnegative",
  )
  @base.ql_require(
    rows.to_int64() * columns.to_int64() <= 2147483647L,
    "matrix size exceeds the index range",
  )
  { rows, columns, buffer: FixedArray::make(rows * columns, fill), }
}

///|
pub fn Matrix::rows(self : Matrix) -> Int32 {
  self.rows
}

///|
pub fn Matrix::columns(self : Matrix) -> Int32 {
  self.columns
}

///|
pub fn Matrix::copy(self : Matrix) -> Matrix {
  { rows: self.rows, columns: self.columns, buffer: self.buffer.copy(), }
}

///|
fn Matrix::contains(self : Matrix, row : Int32, column : Int32) -> Bool {
  row >= 0 && row < self.rows && column >= 0 && column < self.columns
}

///|
#alias("_[_]")
pub fn Matrix::at(self : Matrix, index : (Int32, Int32)) -> Double {
  let (row, column) = index
  if !self.contains(row, column) {
    abort("matrix index out of bounds")
  }
  self.buffer[row * self.columns + column]
}

///|
#alias("_[_]=_")
pub fn Matrix::set(
  self : Matrix,
  index : (Int32, Int32),
  value : Double,
) -> Unit {
  let (row, column) = index
  if !self.contains(row, column) {
    abort("matrix index out of bounds")
  }
  self.buffer[row * self.columns + column] = value
}

///|
pub fn Matrix::get_checked(
  self : Matrix,
  row : Int32,
  column : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(self.contains(row, column), "matrix index out of bounds")
  self.buffer[row * self.columns + column]
}

///|
pub fn Matrix::set_checked(
  self : Matrix,
  row : Int32,
  column : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(self.contains(row, column), "matrix index out of bounds")
  self.buffer[row * self.columns + column] = value
}

///|
fn Matrix::combine(
  self : Matrix,
  other : Matrix,
  operation : (Double, Double) -> Double,
) -> Matrix raise @base.QlError {
  @base.ql_require(
    self.rows == other.rows && self.columns == other.columns,
    "matrix shapes must match",
  )
  let buffer = self.buffer.mapi(fn(index, value) {
    operation(value, other.buffer[index])
  })
  { rows: self.rows, columns: self.columns, buffer, }
}

///|
/// Adds corresponding entries. Raises if the shapes differ.
pub fn Matrix::add_checked(
  self : Matrix,
  other : Matrix,
) -> Matrix raise @base.QlError {
  self.combine(other, fn(a, b) { a + b })
}

///|
/// Subtracts corresponding entries. Raises if the shapes differ.
pub fn Matrix::sub_checked(
  self : Matrix,
  other : Matrix,
) -> Matrix raise @base.QlError {
  self.combine(other, fn(a, b) { a - b })
}

///|
/// Multiplies matrices. Raises if the inner dimensions differ or the result
/// exceeds the supported matrix size.
pub fn Matrix::mul_checked(
  self : Matrix,
  other : Matrix,
) -> Matrix raise @base.QlError {
  @base.ql_require(
    self.columns == other.rows,
    "incompatible matrix product shapes",
  )
  let result = Matrix::new(self.rows, other.columns)
  for index in 0..<result.buffer.length() {
    let row = index / other.columns
    let column = index % other.columns
    let mut total = 0.0
    for inner in 0..<self.columns {
      total += self.buffer[row * self.columns + inner] *
        other.buffer[inner * other.columns + column]
    }
    result.buffer[index] = total
  }
  result
}

///|
pub impl Add for Matrix with fn add(self, other) {
  self.add_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Sub for Matrix with fn sub(self, other) {
  self.sub_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Mul for Matrix with fn mul(self, other) {
  self.mul_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Neg for Matrix with fn neg(self) {
  {
    rows: self.rows,
    columns: self.columns,
    buffer: self.buffer.map(fn(value) { -value }),
  }
}
