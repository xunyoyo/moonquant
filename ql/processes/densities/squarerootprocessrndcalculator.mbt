// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/squarerootprocessrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/squarerootprocessrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Risk-neutral terminal density of a square-root process.
pub struct SquareRootProcessRNDCalculator {
  priv v0 : Double
  priv kappa : Double
  priv theta : Double
  priv d : Double
  priv df : Double
}

///|
pub fn SquareRootProcessRNDCalculator::new(
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
) -> SquareRootProcessRNDCalculator {
  let d = 4.0 * kappa / (sigma * sigma)
  { v0, kappa, theta, d, df: d * theta, }
}

///|
fn SquareRootProcessRNDCalculator::transition_parameters(
  self : SquareRootProcessRNDCalculator,
  t : Double,
) -> (Double, Double) {
  let e = @math.exp(-self.kappa * t)
  let k = self.d / (1.0 - e)
  (k, k * self.v0 * e)
}

///|
pub impl RiskNeutralDensityCalculator for SquareRootProcessRNDCalculator with fn pdf(
  self,
  v,
  t,
) {
  let (k, ncp) = self.transition_parameters(t)
  @distributions.noncentral_chi_square_pdf(self.df, ncp, v * k) * k
}

///|
pub impl RiskNeutralDensityCalculator for SquareRootProcessRNDCalculator with fn cdf(
  self,
  v,
  t,
) {
  let (k, ncp) = self.transition_parameters(t)
  @distributions.noncentral_chi_square_cdf(self.df, ncp, v * k)
}

///|
pub impl RiskNeutralDensityCalculator for SquareRootProcessRNDCalculator with fn invcdf(
  self,
  q,
  t,
) {
  let (k, ncp) = self.transition_parameters(t)
  @distributions.noncentral_chi_square_quantile(self.df, ncp, q) / k
}

///|
pub extend SquareRootProcessRNDCalculator with RiskNeutralDensityCalculator::{
  pdf,
  cdf,
  invcdf,
}

///|
pub fn SquareRootProcessRNDCalculator::stationary_pdf(
  self : SquareRootProcessRNDCalculator,
  v : Double,
) -> Double raise @base.QlError {
  let alpha = 0.5 * self.df
  let beta = alpha / self.theta
  @math.pow(beta, alpha) *
  @math.pow(v, alpha - 1.0) *
  @math.exp(-beta * v - @distributions.GammaFunction::new().log_value(alpha))
}

///|
pub fn SquareRootProcessRNDCalculator::stationary_cdf(
  self : SquareRootProcessRNDCalculator,
  v : Double,
) -> Double raise @base.QlError {
  let alpha = 0.5 * self.df
  let beta = alpha / self.theta
  @distributions.incomplete_gamma_function(alpha, beta * v)
}

///|
pub fn SquareRootProcessRNDCalculator::stationary_invcdf(
  self : SquareRootProcessRNDCalculator,
  q : Double,
) -> Double raise @base.QlError {
  let alpha = 0.5 * self.df
  let beta = alpha / self.theta
  @distributions.gamma_p_inv(alpha, q) / beta
}
