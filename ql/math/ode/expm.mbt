// Ported from QuantLib v1.44 ql/math/matrixutilities/expm.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/expm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Klaus Spanderen

///|
/// Returns the matrix exponential exp(t * matrix) by integrating y' = matrix * y
/// from each basis vector. The resulting vectors form the columns.
pub fn expm(
  matrix : @linear_algebra.Matrix,
  t~ : Double = 1.0,
  tol~ : Double = @base.QL_EPSILON,
) -> @linear_algebra.Matrix raise {
  let n = matrix.rows()
  @base.ql_require(n == matrix.columns(), "Expm expects a square matrix")

  let rk = AdaptiveRungeKutta::new(eps=tol)
  let coefficients = matrix.copy()
  let derivative : OdeFct[Double] = (_, y) => {
    let vector = @linear_algebra.QlArray::from_iter(y.iter())
    coefficients.mul_vector(vector).iter().to_array()
  }

  let result = @linear_algebra.Matrix::new(n, n)
  for column in 0..<n {
    let initial = Array::make(n, 0.0)
    initial[column] = 1.0
    let solution = rk.evaluate(derivative, initial[:], 0.0, t)
    for row, value in solution {
      result[(row, column)] = value
    }
  }
  result
}
