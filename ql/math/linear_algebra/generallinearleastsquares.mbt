// Ported from QuantLib v1.44 ql/math/generallinearleastsquares.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dirk Eddelbuettel
// Copyright (C) 2006, 2009, 2010 Klaus Spanderen
// Copyright (C) 2010 Kakhkhor Abdijalilov
// Copyright (C) 2010 Slava Mazur

///|
/// General linear least-squares regression.
/// Array-valued accessors return independent copies, following K0033.
pub struct GeneralLinearLeastSquares {
  priv coefficients_ : QlArray
  priv error_ : QlArray
  priv residuals_ : QlArray
  priv standard_errors_ : QlArray
}

///|
pub fn[X] GeneralLinearLeastSquares::new(
  x : ArrayView[X],
  y : ArrayView[Double],
  basis : ArrayView[(X) -> Double raise],
) -> GeneralLinearLeastSquares raise {
  @base.ql_require(
    x.length() == y.length(),
    "sample set need to be of the same size",
  )
  let n = y.length()
  let m = basis.length()
  @base.ql_require(n >= m, "sample set is too small")

  let design = Matrix::new(n, m)
  for column, function in basis {
    for row, value in x {
      design.set((row, column), function(value))
    }
  }

  let svd = SVD::new(design)
  let right = svd.v()
  let left = svd.u()
  let singular_values = svd.singularValues()
  let threshold = n.to_double() * @base.QL_EPSILON * singular_values[0]
  let coefficients = QlArray::new(m)
  let error = QlArray::new(m)

  for i in 0..<m {
    let singular_value = singular_values[i]
    if singular_value > threshold {
      let mut projection = 0.0
      for row in 0..<n {
        projection = projection + left[(row, i)] * y[row]
      }
      let u = projection / singular_value
      for j in 0..<m {
        coefficients.set(j, coefficients[j] + u * right[(j, i)])
        error.set(
          j,
          error[j] +
          right[(j, i)] * right[(j, i)] / (singular_value * singular_value),
        )
      }
    }
  }

  for j in 0..<m {
    error.set(j, error[j].sqrt())
  }

  let fitted = design.mul_vector(coefficients)
  let residuals = QlArray::new(n)
  let mut chi_squared = 0.0
  for i in 0..<n {
    let residual = fitted[i] - y[i]
    residuals.set(i, residual)
    chi_squared = chi_squared + residual * residual
  }
  let denominator = (n.to_uint64() - 2UL).to_double()
  let multiplier = (chi_squared / denominator).sqrt()
  let standard_errors = QlArray::new(m)
  for i in 0..<m {
    standard_errors.set(i, error[i] * multiplier)
  }

  {
    coefficients_: coefficients,
    error_: error,
    residuals_: residuals,
    standard_errors_: standard_errors,
  }
}

///|
/// Builds the regression from bounded iterators, matching the C++ iterator
/// constructor. Each basis callback is evaluated once for every sample.
pub fn[X] GeneralLinearLeastSquares::from_iter(
  x : Iter[X],
  y : Iter[Double],
  basis : Iter[(X) -> Double raise],
) -> GeneralLinearLeastSquares raise {
  GeneralLinearLeastSquares::new(x.collect(), y.collect(), basis.collect())
}

///|
pub fn GeneralLinearLeastSquares::coefficients(
  self : GeneralLinearLeastSquares,
) -> QlArray {
  self.coefficients_.copy()
}

///|
pub fn GeneralLinearLeastSquares::residuals(
  self : GeneralLinearLeastSquares,
) -> QlArray {
  self.residuals_.copy()
}

///|
pub fn GeneralLinearLeastSquares::standardErrors(
  self : GeneralLinearLeastSquares,
) -> QlArray {
  self.standard_errors_.copy()
}

///|
pub fn GeneralLinearLeastSquares::error(
  self : GeneralLinearLeastSquares,
) -> QlArray {
  self.error_.copy()
}

///|
pub fn GeneralLinearLeastSquares::size(
  self : GeneralLinearLeastSquares,
) -> Int32 {
  self.residuals_.length()
}

///|
pub fn GeneralLinearLeastSquares::dim(
  self : GeneralLinearLeastSquares,
) -> Int32 {
  self.coefficients_.length()
}
