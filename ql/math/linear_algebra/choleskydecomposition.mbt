// Ported from QuantLib v1.44 ql/math/matrixutilities/choleskydecomposition.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/choleskydecomposition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2016 Peter Caspers
// Copyright (C) 2024 Klaus Spanderen

///|
pub fn cholesky_decomposition(
  input : Matrix,
  flexible~ : Bool = false,
) -> Matrix raise @base.QlError {
  let size = input.rows()
  @base.ql_require(
    size == input.columns(),
    "input matrix is not a square matrix",
  )
  let result = Matrix::new(size, size)
  for i in 0..<size {
    for j in i..<size {
      let mut sum = input[(i, j)]
      for k in 0..<i {
        sum = sum - result[(i, k)] * result[(j, k)]
      }
      if i == j {
        @base.ql_require(
          flexible || sum > 0.0,
          "input matrix is not positive definite",
        )
        result.set((i, i), if sum > 0.0 { sum.sqrt() } else { 0.0 })
      } else {
        result.set(
          (j, i),
          if @ql_math.close_enough(result[(i, i)], 0.0) {
            0.0
          } else {
            sum / result[(i, i)]
          },
        )
      }
    }
  }
  result
}

///|
pub fn cholesky_solve_for(
  lower : Matrix,
  b : QlArray,
) -> QlArray raise @base.QlError {
  let n = b.length()
  @base.ql_require(
    lower.columns() == n && lower.rows() == n,
    "Size of input matrix and vector does not match.",
  )
  let x = QlArray::new(n)
  for i in 0..<n {
    let mut value = b[i]
    for j in 0..<i {
      value = value - lower[(i, j)] * x[j]
    }
    x.set(i, value / lower[(i, i)])
  }
  for i = n - 1; i >= 0; i = i - 1 {
    let mut value = x[i]
    for j in (i + 1)..<n {
      value = value - lower[(j, i)] * x[j]
    }
    x.set(i, value / lower[(i, i)])
  }
  x
}
