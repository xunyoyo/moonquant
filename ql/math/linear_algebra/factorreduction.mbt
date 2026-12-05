// Ported from QuantLib v1.44 ql/math/matrixutilities/factorreduction.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/factorreduction.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Jose Aparicio

///|
pub fn factor_reduction(
  matrix : Matrix,
  max_iters~ : Int32 = 25,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(
    matrix.rows() == matrix.columns(),
    "Input matrix is not square",
  )
  let work_matrix = matrix.copy()
  let n = matrix.columns()
  let mut previous = Array::make(n, 0.0)
  for col in 0..<n {
    let mut sum = 0.0
    for row in 0..<n {
      let value = matrix[(row, col)]
      sum = sum + value * value
    }
    previous[col] = ((sum - 1.0) / (n - 1).to_double()).sqrt()
  }
  let mut iteration = 0
  let mut distance = 0.0
  let mut continue_loop = true
  while continue_loop {
    for col in 0..<n {
      work_matrix.set((col, col), previous[col])
    }
    let decomposition = SymmetricSchurDecomposition::new(work_matrix)
    let eigenvalues = decomposition.eigenvalues()
    let mut max_index = 0
    for i in 1..<n {
      if eigenvalues[i] > eigenvalues[max_index] {
        max_index = i
      }
    }
    let next = Array::make(n, 0.0)
    let first_value = work_matrix[(max_index, 0)]
    let first_distance = ((first_value - previous[0]) / previous[0]).abs()
    distance = first_distance
    next[0] = first_value
    for col in 1..<n {
      let value = work_matrix[(max_index, col)]
      next[col] = value
      let d = ((value - previous[col]) / previous[col]).abs()
      if d > distance {
        distance = d
      }
    }
    previous = next
    if distance > 1.0e-6 && iteration < max_iters {
      iteration += 1
    } else {
      continue_loop = false
    }
  }
  @base.ql_require(
    iteration < max_iters,
    "convergence not reached after {iteration} iterations",
  )
  previous
}
