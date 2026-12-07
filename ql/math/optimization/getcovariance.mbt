// Ported from QuantLib v1.44 ql/math/matrixutilities/getcovariance.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/getcovariance.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2009 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2004, 2007, 2009 Ferdinando Ametrano

///|
/// Covariance matrix decomposition into variances, standard deviations, and
/// a correlation matrix. The lower symmetric part of the input is used.
pub struct CovarianceDecomposition {
  priv variances_ : @linear_algebra.QlArray
  priv std_devs_ : @linear_algebra.QlArray
  priv correlation_matrix_ : @linear_algebra.Matrix
}

///|
pub fn CovarianceDecomposition::new(
  covariance_matrix : @linear_algebra.Matrix,
  tolerance~ : Double = 1.0e-12,
) -> CovarianceDecomposition raise @base.QlError {
  let size = covariance_matrix.rows()
  @base.ql_require(
    size == covariance_matrix.columns(),
    "input covariance matrix must be square, it is [{size}x{size}]",
  )
  let variances = covariance_matrix.diagonal()
  let standard_deviations = @linear_algebra.QlArray::new(size)
  let correlation_matrix = @linear_algebra.Matrix::new(size, size)
  for i in 0..<size {
    standard_deviations.set(i, variances[i].sqrt())
    correlation_matrix.set((i, i), 1.0)
    for j in 0..<i {
      @base.ql_require(
        (covariance_matrix[(i, j)] - covariance_matrix[(j, i)]).abs() <=
        tolerance,
        "invalid covariance matrix:\nc[{i}, {j}] = {covariance_matrix[(i, j)]}\nc[{j}, {i}] = {covariance_matrix[(j, i)]}",
      )
      let correlation = covariance_matrix[(i, j)] /
        (standard_deviations[i] * standard_deviations[j])
      correlation_matrix.set((i, j), correlation)
      correlation_matrix.set((j, i), correlation)
    }
  }
  {
    variances_: variances,
    std_devs_: standard_deviations,
    correlation_matrix_: correlation_matrix,
  }
}

///|
pub fn CovarianceDecomposition::variances(
  self : CovarianceDecomposition,
) -> @linear_algebra.QlArray {
  self.variances_.copy()
}

///|
pub fn CovarianceDecomposition::standardDeviations(
  self : CovarianceDecomposition,
) -> @linear_algebra.QlArray {
  self.std_devs_.copy()
}

///|
pub fn CovarianceDecomposition::correlationMatrix(
  self : CovarianceDecomposition,
) -> @linear_algebra.Matrix {
  self.correlation_matrix_.copy()
}

///|
/// Builds a covariance matrix from standard deviations and correlations.
/// Only the symmetric average of off-diagonal correlation entries is used.
pub fn getCovariance(
  standard_deviations : @linear_algebra.QlArray,
  correlation : @linear_algebra.Matrix,
  tolerance~ : Double = 1.0e-12,
) -> @linear_algebra.Matrix raise @base.QlError {
  let size = standard_deviations.length()
  @base.ql_require(
    correlation.rows() == size,
    "dimension mismatch between volatilities ({size}) and correlation rows ({correlation.rows()})",
  )
  @base.ql_require(
    correlation.columns() == size,
    "correlation matrix is not square: {size} rows and {correlation.columns()} columns",
  )
  let covariance = @linear_algebra.Matrix::new(size, size)
  for i in 0..<size {
    for j in 0..<i {
      @base.ql_require(
        (correlation[(i, j)] - correlation[(j, i)]).abs() <= tolerance,
        "correlation matrix not symmetric:\nc[{i},{j}] = {correlation[(i, j)]}\nc[{j},{i}] = {correlation[(j, i)]}",
      )
      let covariance_value = standard_deviations[i] *
        standard_deviations[j] *
        0.5 *
        (correlation[(i, j)] + correlation[(j, i)])
      covariance.set((i, j), covariance_value)
      covariance.set((j, i), covariance_value)
    }
    @base.ql_require(
      (correlation[(i, i)] - 1.0).abs() <= tolerance,
      "invalid correlation matrix, diagonal element of row {i} is {correlation[(i, i)]} instead of 1.0",
    )
    covariance.set((i, i), standard_deviations[i] * standard_deviations[i])
  }
  covariance
}
