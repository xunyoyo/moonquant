// Ported from QuantLib v1.44 ql/math/matrixutilities/sparsematrix.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
pub struct SparseMatrix {
  rows : Int32
  columns : Int32
  values : Map[(Int32, Int32), Double]
}

///|
pub type SparseMatrixReference = SparseMatrix

///|
pub fn SparseMatrix::new(
  rows : Int32,
  columns : Int32,
) -> SparseMatrix raise @base.QlError {
  @base.ql_require(
    rows >= 0 && columns >= 0,
    "sparse matrix dimensions must be nonnegative",
  )
  { rows, columns, values: Map([]), }
}

///|
pub fn SparseMatrix::set(
  self : SparseMatrix,
  row : Int32,
  column : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    row >= 0 && row < self.rows && column >= 0 && column < self.columns,
    "sparse matrix index out of range",
  )
  if value == 0.0 {
    self.values.remove((row, column))
  } else {
    self.values[(row, column)] = value
  }
}

///|
pub fn prod(matrix : SparseMatrix, x : QlArray) -> QlArray raise @base.QlError {
  @base.ql_require(
    x.length() == matrix.columns,
    "vectors and sparse matrices with different sizes",
  )
  let result = QlArray::new(x.length())
  for (row, column), value in matrix.values {
    result.set(row, result[row] + value * x[column])
  }
  result
}
