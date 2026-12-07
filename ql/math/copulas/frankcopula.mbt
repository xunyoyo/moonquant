// Ported from QuantLib v1.44 ql/math/copulas/frankcopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/frankcopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Frank copula.
pub struct FrankCopula {
  priv theta_ : Double
}

///|
pub fn FrankCopula::new(theta : Double) -> FrankCopula raise @base.QlError {
  @base.ql_require(theta != 0.0, "theta must be different from 0")
  { theta_: theta, }
}

///|
pub fn FrankCopula::call(
  self : FrankCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  -1.0 /
  self.theta_ *
  @math.ln(
    1.0 +
    (@math.exp(-self.theta_ * x) - 1.0) *
    (@math.exp(-self.theta_ * y) - 1.0) /
    (@math.exp(-self.theta_) - 1.0),
  )
}
