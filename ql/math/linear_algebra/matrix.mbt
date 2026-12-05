// Ported from QuantLib v1.44 ql/math/matrix.hpp.
// Ported from QuantLib v1.44 ql/math/matrix.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2015 Michael von den Driesch
// Copyright (C) 2007, 2008 Klaus Spanderen

///|
struct Matrix {
  mut rows : Int32
  mut columns : Int32
  mut buffer : FixedArray[Double]
}

///|
pub impl Default for Matrix with fn default() {
  { rows: 0, columns: 0, buffer: FixedArray::make(0, 0.0), }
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
/// Fills a matrix in row-major order. A short input leaves the tail zeroed.
pub fn Matrix::from_iter(
  rows : Int32,
  columns : Int32,
  values : Iter[Double],
) -> Matrix raise @base.QlError {
  let result = Matrix::new(rows, columns)
  for i, value in values {
    @base.ql_require(i < result.buffer.length(), "too many matrix elements")
    result.buffer[i] = value
  }
  result
}

///|
pub fn Matrix::from_rows(
  values : ArrayView[Array[Double]],
) -> Matrix raise @base.QlError {
  let columns = if values.is_empty() { 0 } else { values[0].length() }
  let result = Matrix::new(values.length(), columns)
  for i, row in values {
    @base.ql_require(
      row.length() == columns,
      "a matrix needs the same number of elements for each row",
    )
    for j, value in row {
      result.buffer[i * columns + j] = value
    }
  }
  result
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
pub fn Matrix::size1(self : Matrix) -> Int32 {
  self.rows
}

///|
pub fn Matrix::size2(self : Matrix) -> Int32 {
  self.columns
}

///|
pub fn Matrix::is_empty(self : Matrix) -> Bool {
  self.buffer.length() == 0
}

///|
pub fn Matrix::copy(self : Matrix) -> Matrix {
  { rows: self.rows, columns: self.columns, buffer: self.buffer.copy(), }
}

///|
/// Replaces this matrix with an independent copy of the source.
pub fn Matrix::assign(self : Matrix, other : Matrix) -> Unit {
  self.swap(other.copy())
}

///|
pub fn Matrix::swap(self : Matrix, other : Matrix) -> Unit {
  let { rows, columns, buffer, } = self
  self.rows = other.rows
  self.columns = other.columns
  self.buffer = other.buffer
  other.rows = rows
  other.columns = columns
  other.buffer = buffer
}

///|
/// Checked writable row view corresponding to QuantLib's at(Size).
/// The view retains its buffer and slice when the matrix swaps storage.
pub fn Matrix::row(
  self : Matrix,
  row : Int32,
) -> MutArrayView[Double] raise @base.QlError {
  @base.ql_require(row >= 0 && row < self.rows, "matrix access out of range")
  let start = row * self.columns
  self.buffer.mut_view(start~, end=start + self.columns)
}

///|
/// D0061 maps endpoint pairs to bounded iterators. Each iterator captures the
/// buffer and its range at creation. Element writes to that buffer are visible
/// during traversal, and swapping or replacing matrix storage preserves the
/// iterator's original buffer and range.
pub fn Matrix::iter(self : Matrix) -> Iter[Double] {
  self.buffer.iter()
}

///|
pub fn Matrix::rev_iter(self : Matrix) -> Iter[Double] {
  self.buffer.exact_view().rev_iter()
}

///|
pub fn Matrix::row_iter(
  self : Matrix,
  row : Int32,
) -> Iter[Double] raise @base.QlError {
  self.row(row).iter()
}

///|
pub fn Matrix::row_rev_iter(
  self : Matrix,
  row : Int32,
) -> Iter[Double] raise @base.QlError {
  self.row(row).rev_iter()
}

///|
fn matrix_strided_iter(
  buffer : FixedArray[Double],
  offset : Int32,
  stride : Int32,
  count : Int32,
  reverse~ : Bool = false,
) -> Iter[Double] {
  let mut index = 0
  Iter(
    fn() {
      if index == count {
        None
      } else {
        let position = if reverse { count - index - 1 } else { index }
        index += 1
        Some(buffer[offset + position * stride])
      }
    },
    size_hint=count,
  )
}

///|
pub fn Matrix::column_iter(
  self : Matrix,
  column : Int32,
) -> Iter[Double] raise @base.QlError {
  @base.ql_require(
    column >= 0 && column < self.columns,
    "matrix column index out of bounds",
  )
  matrix_strided_iter(self.buffer, column, self.columns, self.rows)
}

///|
pub fn Matrix::column_rev_iter(
  self : Matrix,
  column : Int32,
) -> Iter[Double] raise @base.QlError {
  @base.ql_require(
    column >= 0 && column < self.columns,
    "matrix column index out of bounds",
  )
  matrix_strided_iter(
    self.buffer,
    column,
    self.columns,
    self.rows,
    reverse=true,
  )
}

///|
pub fn Matrix::diagonal_iter(self : Matrix) -> Iter[Double] {
  let count = self.rows.min(self.columns)
  let stride = if count > 1 { self.columns + 1 } else { 1 }
  matrix_strided_iter(self.buffer, 0, stride, count)
}

///|
pub fn Matrix::diagonal(self : Matrix) -> QlArray {
  QlArray::from_iter(self.diagonal_iter())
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
fn Matrix::combine_assign(
  self : Matrix,
  other : Matrix,
  operation : (Double, Double) -> Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.rows == other.rows && self.columns == other.columns,
    "matrix shapes must match",
  )
  for i in 0..<self.buffer.length() {
    self.buffer[i] = operation(self.buffer[i], other.buffer[i])
  }
}

///|
pub fn Matrix::add_assign(
  self : Matrix,
  other : Matrix,
) -> Unit raise @base.QlError {
  self.combine_assign(other, (a, b) => a + b)
}

///|
pub fn Matrix::sub_assign(
  self : Matrix,
  other : Matrix,
) -> Unit raise @base.QlError {
  self.combine_assign(other, (a, b) => a - b)
}

///|
fn Matrix::map_elements(
  self : Matrix,
  operation : (Double) -> Double,
) -> Matrix {
  {
    rows: self.rows,
    columns: self.columns,
    buffer: self.buffer.map(operation),
  }
}

///|
pub fn Matrix::mul_scalar(self : Matrix, scalar : Double) -> Matrix {
  self.map_elements(value => value * scalar)
}

///|
pub fn Matrix::scalar_mul(self : Matrix, scalar : Double) -> Matrix {
  self.map_elements(value => scalar * value)
}

///|
pub fn Matrix::div_scalar(self : Matrix, scalar : Double) -> Matrix {
  self.map_elements(value => value / scalar)
}

///|
pub fn Matrix::mul_scalar_assign(self : Matrix, scalar : Double) -> Unit {
  for i in 0..<self.buffer.length() {
    self.buffer[i] = self.buffer[i] * scalar
  }
}

///|
pub fn Matrix::div_scalar_assign(self : Matrix, scalar : Double) -> Unit {
  for i in 0..<self.buffer.length() {
    self.buffer[i] = self.buffer[i] / scalar
  }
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
/// Computes the matrix times a column vector.
pub fn Matrix::mul_vector(
  self : Matrix,
  vector : QlArray,
) -> QlArray raise @base.QlError {
  @base.ql_require(
    self.columns == vector.length(),
    "incompatible matrix and vector product shapes",
  )
  let result = QlArray::new(self.rows)
  for row in 0..<self.rows {
    let mut total = 0.0
    for column in 0..<self.columns {
      total += vector[column] * self.buffer[row * self.columns + column]
    }
    result[row] = total
  }
  result
}

///|
/// Computes a row vector times the matrix.
pub fn Matrix::vector_mul(
  self : Matrix,
  vector : QlArray,
) -> QlArray raise @base.QlError {
  @base.ql_require(
    vector.length() == self.rows,
    "incompatible vector and matrix product shapes",
  )
  let result = QlArray::new(self.columns)
  for column in 0..<self.columns {
    let mut total = 0.0
    for row in 0..<self.rows {
      total += vector[row] * self.buffer[row * self.columns + column]
    }
    result[column] = total
  }
  result
}

///|
pub impl Eq for Matrix with fn equal(self, other) {
  self.rows == other.rows &&
  self.columns == other.columns &&
  self.buffer == other.buffer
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
  self.map_elements(value => -value)
}

///|
pub impl Show for Matrix with fn output(self, out) {
  for row in 0..<self.rows {
    out.write_string("| ")
    for column in 0..<self.columns {
      Show::output(self.buffer[row * self.columns + column], out)
      out.write_char(' ')
    }
    out.write_string("|\n")
  }
}

///|
pub fn transpose(matrix : Matrix) -> Matrix {
  let rows = matrix.rows
  let columns = matrix.columns
  let buffer = FixedArray::makei(matrix.buffer.length(), index => {
    matrix.buffer[index % rows * columns + index / rows]
  })
  { rows: columns, columns: rows, buffer, }
}

///|
pub fn outer_product(
  first : QlArray,
  second : QlArray,
) -> Matrix raise @base.QlError {
  @base.ql_require(!first.is_empty(), "null first vector")
  @base.ql_require(!second.is_empty(), "null second vector")
  let result = Matrix::new(first.length(), second.length())
  for i in 0..<first.length() {
    for j in 0..<second.length() {
      result.buffer[i * result.columns + j] = second[j] * first[i]
    }
  }
  result
}

///|
pub fn outer_product_from_iter(
  first : Iter[Double],
  second : Iter[Double],
) -> Matrix raise @base.QlError {
  let left = QlArray::from_iter(first)
  @base.ql_require(!left.is_empty(), "null first vector")
  outer_product(left, QlArray::from_iter(second))
}

///|
pub fn swap(first : Matrix, second : Matrix) -> Unit {
  first.swap(second)
}

///|
fn Matrix::swap_rows(self : Matrix, first : Int32, second : Int32) -> Unit {
  for j in 0..<self.columns {
    let a = first * self.columns + j
    let b = second * self.columns + j
    let value = self.buffer[a]
    self.buffer[a] = self.buffer[b]
    self.buffer[b] = value
  }
}

///|
/// LU factorization with partial pivoting. The strictly lower triangle stores
/// the unit-lower multipliers. The pivot array records each row interchange.
fn matrix_lu(matrix : Matrix) -> (Matrix, FixedArray[Int32], Bool) {
  let lu = matrix.copy()
  let n = lu.rows
  let pivots = FixedArray::make(n, 0)
  let mut singular = false
  for k in 0..<n {
    let mut pivot = k
    let mut largest = 0.0
    for i in k..<n {
      let magnitude = lu[(i, k)].abs()
      if magnitude > largest {
        pivot = i
        largest = magnitude
      }
    }
    if lu[(pivot, k)] != 0.0 {
      if pivot != k {
        lu.swap_rows(k, pivot)
      }
      let reciprocal = 1.0 / lu[(k, k)]
      for i in (k + 1)..<n {
        lu[(i, k)] = lu[(i, k)] * reciprocal
      }
    } else {
      singular = true
    }
    pivots[k] = pivot
    for i in (k + 1)..<n {
      let multiplier = lu[(i, k)]
      for j in (k + 1)..<n {
        lu[(i, j)] = lu[(i, j)] - multiplier * lu[(k, j)]
      }
    }
  }
  (lu, pivots, singular)
}

///|
pub fn determinant(matrix : Matrix) -> Double raise @base.QlError {
  @base.ql_require(matrix.rows == matrix.columns, "matrix is not square")
  let (lu, pivots, _) = matrix_lu(matrix)
  let mut result = 1.0
  for i in 0..<lu.rows {
    let value = lu[(i, i)]
    result *= if pivots[i] == i { value } else { -value }
  }
  result
}

///|
pub fn inverse(matrix : Matrix) -> Matrix raise @base.QlError {
  @base.ql_require(matrix.rows == matrix.columns, "matrix is not square")
  let (lu, pivots, singular) = matrix_lu(matrix)
  @base.ql_require(!singular, "singular matrix given")
  let n = lu.rows
  let result = Matrix::new(n, n)
  for i in 0..<n {
    result[(i, i)] = 1.0
  }
  for i in 0..<n {
    let pivot = pivots[i]
    if pivot != i {
      result.swap_rows(i, pivot)
    }
  }
  // Solve L * Y = P and U * X = Y against all columns of the identity.
  for k in 0..<n {
    for j in 0..<n {
      let value = result[(k, j)]
      if value != 0.0 {
        for i in (k + 1)..<n {
          result[(i, j)] = result[(i, j)] - lu[(i, k)] * value
        }
      }
    }
  }
  for k in (n - 1)>=..0 {
    for j in 0..<n {
      let value = result[(k, j)] / lu[(k, k)]
      result[(k, j)] = value
      if value != 0.0 {
        for i in 0..<k {
          result[(i, j)] = result[(i, j)] - lu[(i, k)] * value
        }
      }
    }
  }
  result
}
