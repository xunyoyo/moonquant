// Ported from QuantLib v1.44 ql/math/copulas/huslerreisscopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/huslerreisscopula.cpp.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Husler-Reiss copula.
pub struct HuslerReissCopula {
  priv theta_ : Double
  priv cum_normal_ : @distributions.CumulativeNormalDistribution
}

///|
pub fn HuslerReissCopula::new(
  theta : Double,
) -> HuslerReissCopula raise @base.QlError {
  @base.ql_require(theta >= 0.0, "theta must be greater or equal to 0")
  {
    theta_: theta,
    cum_normal_: @distributions.CumulativeNormalDistribution::new(),
  }
}

///|
pub fn HuslerReissCopula::call(
  self : HuslerReissCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  @math.pow(
    x,
    self.cum_normal_.evaluate(
      1.0 / self.theta_ +
      0.5 * self.theta_ * @math.ln(@math.ln(x) / @math.ln(y)),
    ),
  ) *
  @math.pow(
    y,
    self.cum_normal_.evaluate(
      1.0 / self.theta_ +
      0.5 * self.theta_ * @math.ln(@math.ln(y) / @math.ln(x)),
    ),
  )
}
