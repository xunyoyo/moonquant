// Ported from QuantLib v1.44 ql/math/matrixutilities/tapcorrelations.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/tapcorrelations.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud

///|
pub fn triangular_angles_parametrization(
  angles : @linear_algebra.QlArray,
  matrix_size : Int32,
  rank : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  @base.ql_require(
    (rank - 1) * (2 * matrix_size - rank) == 2 * angles.length(),
    "rank-1) * (matrixSize - rank/2) == angles.size()",
  )
  let matrix = @linear_algebra.Matrix::new(matrix_size, matrix_size)
  matrix[(0, 0)] = 1.0
  for j in 1..<matrix_size {
    matrix[(0, j)] = 0.0
  }
  let mut k = 0
  for i in 1..<matrix.rows() {
    let mut sin_product = 1.0
    let bound = if i < rank - 1 { i } else { rank - 1 }
    for j in 0..<bound {
      matrix[(i, j)] = @core_math.cos(angles[k]) * sin_product
      sin_product *= @core_math.sin(angles[k])
      k += 1
    }
    matrix[(i, bound)] = sin_product
    for j in (bound + 1)..<matrix.rows() {
      matrix[(i, j)] = 0.0
    }
  }
  matrix
}

///|
pub fn lmm_triangular_angles_parametrization(
  angles : @linear_algebra.QlArray,
  matrix_size : Int32,
  _rank : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let matrix = @linear_algebra.Matrix::new(matrix_size, matrix_size)
  for i in 0..<matrix.rows() {
    let (cos_phi, sin_phi) = if i > 0 {
      (@core_math.cos(angles[i - 1]), @core_math.sin(angles[i - 1]))
    } else {
      (1.0, 0.0)
    }
    for j in 0..<i {
      matrix[(i, j)] = sin_phi * matrix[(i - 1, j)]
    }
    matrix[(i, i)] = cos_phi
    for j in (i + 1)..<matrix.rows() {
      matrix[(i, j)] = 0.0
    }
  }
  matrix
}

///|
pub fn triangular_angles_parametrization_unconstrained(
  x : @linear_algebra.QlArray,
  matrix_size : Int32,
  rank : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let angles = @linear_algebra.QlArray::new(x.length())
  for i in 0..<x.length() {
    angles[i] = @base.M_PI * 0.5 - @core_math.atan(x[i])
  }
  triangular_angles_parametrization(angles, matrix_size, rank)
}

///|
pub fn lmm_triangular_angles_parametrization_unconstrained(
  x : @linear_algebra.QlArray,
  matrix_size : Int32,
  rank : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let angles = @linear_algebra.QlArray::new(x.length())
  for i in 0..<x.length() {
    angles[i] = @base.M_PI * 0.5 - @core_math.atan(x[i])
  }
  lmm_triangular_angles_parametrization(angles, matrix_size, rank)
}

///|
pub fn triangular_angles_parametrization_rank_three(
  alpha : Double,
  t0 : Double,
  epsilon : Double,
  nb_rows : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let matrix = @linear_algebra.Matrix::new(nb_rows, 3)
  for i in 0..<matrix.rows() {
    let t = t0 * (1.0 - @core_math.exp(epsilon * i.to_double()))
    let phi = @core_math.atan(alpha * t)
    matrix[(i, 0)] = @core_math.cos(t) * @core_math.cos(phi)
    matrix[(i, 1)] = @core_math.sin(t) * @core_math.cos(phi)
    matrix[(i, 2)] = -@core_math.sin(phi)
  }
  matrix
}

///|
pub fn triangular_angles_parametrization_rank_three_vectorial(
  parameters : @linear_algebra.QlArray,
  nb_rows : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  @base.ql_require(
    parameters.length() == 3,
    "the parameter array must contain exactly 3 values",
  )
  triangular_angles_parametrization_rank_three(
    parameters[0],
    parameters[1],
    parameters[2],
    nb_rows,
  )
}

///|
pub struct FrobeniusCostFunction {
  priv target : @linear_algebra.Matrix
  priv parametrization : (@linear_algebra.QlArray, Int32, Int32) -> @linear_algebra.Matrix raise
  priv matrix_size : Int32
  priv rank : Int32
}

///|
pub fn FrobeniusCostFunction::new(
  target : @linear_algebra.Matrix,
  parametrization : (@linear_algebra.QlArray, Int32, Int32) -> @linear_algebra.Matrix raise,
  matrix_size : Int32,
  rank : Int32,
) -> FrobeniusCostFunction {
  FrobeniusCostFunction::{
    target: target.copy(),
    parametrization,
    matrix_size,
    rank,
  }
}

///|
pub fn FrobeniusCostFunction::values(
  self : FrobeniusCostFunction,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  let result = @linear_algebra.QlArray::new(
    self.target.rows() * (self.target.columns() - 1) / 2,
  )
  let pseudo_root = (self.parametrization)(x, self.matrix_size, self.rank)
  let differences = pseudo_root
    .mul_checked(@linear_algebra.transpose(pseudo_root))
    .sub_checked(self.target)
  let mut k = 0
  for i in 0..<self.target.rows() {
    for j in 0..<i {
      result[k] = differences[(i, j)]
      k += 1
    }
  }
  result
}

///|
pub fn FrobeniusCostFunction::value(
  self : FrobeniusCostFunction,
  x : @linear_algebra.QlArray,
) -> Double raise {
  let residuals = self.values(x)
  residuals.dot_product(residuals)
}

///|
pub impl CostFunction for FrobeniusCostFunction with fn value(self, x) {
  self.value(x)
}

///|
pub impl CostFunction for FrobeniusCostFunction with fn values(self, x) {
  self.values(x)
}
