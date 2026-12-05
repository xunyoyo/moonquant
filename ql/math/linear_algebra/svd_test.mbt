///|
test "SVD returns sorted singular values and independent factors" {
  let tall = @linear_algebra.Matrix::from_rows([
    [2.0, 0.0],
    [0.0, -3.0],
    [0.0, 0.0],
  ])
  let decomposition = @linear_algebra.SVD::new(tall)
  let u = decomposition.u()
  let v = decomposition.v()
  let reconstructed = u * decomposition.s() * @linear_algebra.transpose(v)
  assert_true(reconstructed == tall)
  let singular_values = decomposition.singularValues()
  assert_eq(singular_values.iter().collect(), [3.0, 2.0])
  singular_values[0] = 0.0
  u[(0, 1)] = 0.0
  v[(0, 1)] = 0.0
  tall[(0, 0)] = 0.0
  assert_eq(decomposition.rank(), 2)
  assert_eq(decomposition.norm2(), 3.0)
  assert_eq(decomposition.cond(), 1.5)
  let rhs = @linear_algebra.QlArray::from_buffer([2.0, -3.0, 4.0])
  let solution = decomposition.solveFor(rhs)
  assert_true((solution[0] - 1.0).abs() < 1.0e-12)
  assert_true((solution[1] - 1.0).abs() < 1.0e-12)
}

///|
test "SVD reconstructs dense square and wide matrices with orthonormal factors" {
  let square = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 3.0],
    [4.0, 5.0, 6.0],
    [7.0, 8.0, 9.0],
  ])
  let wide = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 3.0, 4.0],
    [4.0, 5.0, 6.0, 7.0],
    [7.0, 8.0, 9.0, 10.0],
  ])
  for matrix in [square, wide] {
    let decomposition = @linear_algebra.SVD::new(matrix)
    let u = decomposition.u()
    let v = decomposition.v()
    assert_eq(decomposition.rank(), 2)
    assert_eq(u.rows(), matrix.rows())
    assert_eq(v.rows(), matrix.columns())
    let reconstructed = u * decomposition.s() * @linear_algebra.transpose(v)
    for i in 0..<matrix.rows() {
      for j in 0..<matrix.columns() {
        assert_true((reconstructed[(i, j)] - matrix[(i, j)]).abs() < 1.0e-12)
      }
    }
    for factor in [u, v] {
      let gram = @linear_algebra.transpose(factor) * factor
      for i in 0..<gram.rows() {
        for j in 0..<gram.columns() {
          let expected = if i == j { 1.0 } else { 0.0 }
          assert_true((gram[(i, j)] - expected).abs() < 1.0e-12)
        }
      }
    }
  }
}

///|
test "SVD solves a rank-deficient wide system with minimum norm" {
  let input = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 3.0],
    [2.0, 4.0, 6.0],
  ])
  let decomposition = @linear_algebra.SVD::new(input)
  assert_eq(decomposition.rank(), 1)
  let rhs = @linear_algebra.QlArray::from_buffer([1.0, 2.0])
  let solution = decomposition.solveFor(rhs)
  assert_eq(solution.length(), 3)
  for i, value in solution.iter() {
    let expected = (i + 1).to_double() / 14.0
    assert_true((value - expected).abs() < 1.0e-12)
  }
}

///|
test "SVD reports a requirement error for empty matrices" {
  let input = @linear_algebra.Matrix::new(2, 0)
  let result = Ok(@linear_algebra.SVD::new(input)) catch { error => Err(error) }
  assert_true(result is Err(@base.Requirement(_)))
}
