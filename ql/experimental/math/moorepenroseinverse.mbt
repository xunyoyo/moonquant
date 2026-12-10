// Ported from QuantLib v1.44 ql/experimental/math/moorepenroseinverse.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Peter Caspers

///|
/// Computes the Moore-Penrose inverse by discarding singular values at or below tol.
pub fn moore_penrose_inverse(
  matrix : @linear_algebra.Matrix,
  tol~ : Double = @base.null(),
) -> @linear_algebra.Matrix raise @base.QlError {
  let svd = @linear_algebra.SVD::new(matrix)
  let singular = svd.singularValues()
  let threshold = if @base.is_null(tol) {
    matrix.rows().max(matrix.columns()).to_double() *
    @base.QL_EPSILON *
    singular[0].abs()
  } else {
    tol
  }
  // SVD returns thin factors, including for wide matrices.
  let rank_bound = singular.length()
  let reciprocal = @linear_algebra.Matrix::new(rank_bound, rank_bound)
  for i in 0..<rank_bound {
    if singular[i].abs() > threshold {
      reciprocal[(i, i)] = 1.0 / singular[i]
    }
  }
  svd
  .v()
  .mul_checked(reciprocal)
  .mul_checked(@linear_algebra.transpose(svd.u()))
}
