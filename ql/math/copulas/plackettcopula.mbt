// Ported from QuantLib v1.44 ql/math/copulas/plackettcopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/plackettcopula.cpp.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Plackett copula.
pub struct PlackettCopula {
  priv theta_ : Double
}

///|
pub fn PlackettCopula::new(
  theta : Double,
) -> PlackettCopula raise @base.QlError {
  @base.ql_require(theta >= 0.0, "theta must be greater or equal to 0")
  @base.ql_require(theta != 1.0, "theta must be different from 1")
  { theta_: theta, }
}

///|
pub fn PlackettCopula::call(
  self : PlackettCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  let theta_minus_one = self.theta_ - 1.0
  let sum_term = 1.0 + theta_minus_one * (x + y)
  (
    sum_term -
    (@math.pow(sum_term, 2.0) - 4.0 * x * y * self.theta_ * theta_minus_one).sqrt()
  ) /
  (2.0 * theta_minus_one)
}
