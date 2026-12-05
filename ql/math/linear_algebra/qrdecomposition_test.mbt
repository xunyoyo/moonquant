// Ported from QuantLib v1.44 ql/math/matrixutilities/qrdecomposition.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/qrdecomposition.cpp.

///|
test "qrDecomposition and qrSolve preserve orthogonality for a square matrix" {
  let a = Matrix::from_rows([[2.0, 1.0], [0.0, 1.0]])
  let q = Matrix::new(2, 2)
  let r = Matrix::new(2, 2)
  ignore(qrDecomposition(a, q, r))
  let identity = q * transpose(q)
  for i in 0..<2 {
    for j in 0..<2 {
      let expected = if i == j { 1.0 } else { 0.0 }
      assert_true((identity[(i, j)] - expected).abs() <= 1.0e-12)
    }
  }
  let solution = qrSolve(a, QlArray::from_buffer([3.0, 1.0]))
  assert_true((solution[0] - 1.0).abs() <= 1.0e-12)
  assert_true((solution[1] - 1.0).abs() <= 1.0e-12)
}
