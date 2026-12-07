// Ported from QuantLib v1.44 ql/math/copulas/farliegumbelmorgensterncopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/farliegumbelmorgensterncopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Farlie-Gumbel-Morgenstern copula.
pub struct FarlieGumbelMorgensternCopula {
  priv theta_ : Double
}

///|
pub fn FarlieGumbelMorgensternCopula::new(
  theta : Double,
) -> FarlieGumbelMorgensternCopula raise @base.QlError {
  @base.ql_require(theta >= -1.0 && theta <= 1.0, "theta must be in [-1,1]")
  { theta_: theta, }
}

///|
pub fn FarlieGumbelMorgensternCopula::call(
  self : FarlieGumbelMorgensternCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  x * y + self.theta_ * x * y * (1.0 - x) * (1.0 - y)
}
