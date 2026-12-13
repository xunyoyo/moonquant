// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/bsmrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/bsmrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Risk-neutral terminal distribution of the Black-Scholes-Merton log price.
pub struct BSMRNDCalculator {
  priv process : &FdmBlackScholesProcess
}

///|
pub fn BSMRNDCalculator::new(process : &FdmBlackScholesProcess) -> Self {
  { process, }
}

///|
fn BSMRNDCalculator::distribution_params(
  self : BSMRNDCalculator,
  x : Double,
  t : Double,
) -> (Double, Double) raise @base.QlError {
  let process = self.process
  let std_dev = process.black_volatility().get().black_vol_time(t, @math.exp(x)) *
    t.sqrt()
  let spot = FdmBlackScholesProcess::x0(process)
  let dividend_discount = process.dividend_yield().get().discount_time(t)
  let risk_free_discount = process.risk_free_rate().get().discount_time(t)
  let mean = @math.ln(spot) -
    0.5 * std_dev * std_dev +
    @math.ln(dividend_discount / risk_free_discount)
  (mean, std_dev)
}

///|
/// Evaluates the density at log price `x`.
pub fn BSMRNDCalculator::pdf(
  self : BSMRNDCalculator,
  x : Double,
  t : Double,
) -> Double raise @base.QlError {
  let (mean, std_dev) = self.distribution_params(x, t)
  @distributions.NormalDistribution::new(average=mean, sigma=std_dev).evaluate(
    x,
  )
}

///|
/// Evaluates the cumulative probability at log price `x`.
pub fn BSMRNDCalculator::cdf(
  self : BSMRNDCalculator,
  x : Double,
  t : Double,
) -> Double raise @base.QlError {
  let (mean, std_dev) = self.distribution_params(x, t)
  @distributions.CumulativeNormalDistribution::new(average=mean, sigma=std_dev).evaluate(
    x,
  )
}

///|
/// Returns the log-price quantile for probability `q`.
pub fn BSMRNDCalculator::invcdf(
  self : BSMRNDCalculator,
  q : Double,
  t : Double,
) -> Double raise @base.QlError {
  // QuantLib v1.44 passes the probability to distributionParams, which samples
  // volatility at exp(q) before passing q to the inverse normal distribution.
  let (mean, std_dev) = self.distribution_params(q, t)
  @distributions.InverseCumulativeNormal::new(average=mean, sigma=std_dev).evaluate(
    q,
  )
}

///|
pub impl @densities.RiskNeutralDensityCalculator for BSMRNDCalculator with fn pdf(
  self,
  x,
  t,
) raise {
  self.pdf(x, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for BSMRNDCalculator with fn cdf(
  self,
  x,
  t,
) raise {
  self.cdf(x, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for BSMRNDCalculator with fn invcdf(
  self,
  q,
  t,
) raise {
  self.invcdf(q, t)
}
