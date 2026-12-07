// Ported from QuantLib v1.44 ql/math/copulas/claytoncopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/claytoncopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Clayton copula.
pub struct ClaytonCopula {
  priv theta_ : Double
}

///|
pub fn ClaytonCopula::new(theta : Double) -> ClaytonCopula raise @base.QlError {
  @base.ql_require(theta >= -1.0, "theta must be greater or equal to -1")
  @base.ql_require(theta != 0.0, "theta must be different from 0")
  { theta_: theta, }
}

///|
pub fn ClaytonCopula::call(
  self : ClaytonCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  let value = @math.pow(
    @math.pow(x, -self.theta_) + @math.pow(y, -self.theta_) - 1.0,
    -1.0 / self.theta_,
  )
  if value > 0.0 {
    value
  } else {
    0.0
  }
}
