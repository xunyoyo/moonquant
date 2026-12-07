// Ported from QuantLib v1.44 ql/math/copulas/gaussiancopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/gaussiancopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Gaussian copula.
pub struct GaussianCopula {
  priv rho_ : Double
  priv bivariate_normal_cdf_ : @integrals.BivariateCumulativeNormalDistributionWe04DP
  priv inv_cum_normal_ : @distributions.InverseCumulativeNormal
}

///|
pub fn GaussianCopula::new(rho : Double) -> GaussianCopula raise @base.QlError {
  @base.ql_require(rho >= -1.0 && rho <= 1.0, "rho must be in [-1,1]")
  {
    rho_: rho,
    bivariate_normal_cdf_: @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
      rho,
    ),
    inv_cum_normal_: @distributions.InverseCumulativeNormal::new(),
  }
}

///|
pub fn GaussianCopula::call(
  self : GaussianCopula,
  x : Double,
  y : Double,
) -> Double raise {
  validate_probability_arguments(x, y)
  self.bivariate_normal_cdf_.call(
    self.inv_cum_normal_.evaluate(x),
    self.inv_cum_normal_.evaluate(y),
  )
}
