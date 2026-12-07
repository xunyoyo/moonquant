// Ported from QuantLib v1.44 ql/math/copulas/gumbelcopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/gumbelcopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Gumbel copula.
pub struct GumbelCopula {
  priv theta_ : Double
}

///|
pub fn GumbelCopula::new(theta : Double) -> GumbelCopula raise @base.QlError {
  @base.ql_require(theta >= 1.0, "theta must be greater or equal to 1")
  { theta_: theta, }
}

///|
pub fn GumbelCopula::call(
  self : GumbelCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  @math.exp(
    -@math.pow(
      @math.pow(-@math.ln(x), self.theta_) +
      @math.pow(-@math.ln(y), self.theta_),
      1.0 / self.theta_,
    ),
  )
}
