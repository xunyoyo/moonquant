// Ported from QuantLib v1.44 ql/pricingengines/basket/bjerksundstenslandspreadengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/bjerksundstenslandspreadengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
/// Bjerksund and Stensland's closed-form approximation for European spread options.
pub struct BjerksundStenslandSpreadEngine {
  priv base : SpreadBlackScholesVanillaEngineBase
}

///|
pub fn BjerksundStenslandSpreadEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
) -> Self raise @base.QlError {
  {
    base: SpreadBlackScholesVanillaEngineBase::new(
      process1, process2, correlation,
    ),
  }
}

///|
pub impl @observe.Observable for BjerksundStenslandSpreadEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl @valuation.AbstractPricingEngine for BjerksundStenslandSpreadEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BjerksundStenslandSpreadEngine with fn calculate(
  self,
) raise {
  SpreadBlackScholesVanillaEngine::calculate_from_arguments(self)
}

///|
pub impl @options.BasketOptionEngine for BjerksundStenslandSpreadEngine with fn core(
  self,
) {
  self.base.core
}

///|
pub impl SpreadBlackScholesVanillaEngine for BjerksundStenslandSpreadEngine with fn spread_base(
  self,
) {
  self.base
}

///|
pub impl SpreadBlackScholesVanillaEngine for BjerksundStenslandSpreadEngine with fn calculate_spread(
  self,
  f1,
  f2,
  strike,
  option_type,
  variance1,
  variance2,
  discount,
) raise {
  let cp = if option_type == @valuation.Call { 1.0 } else { -1.0 }
  let a = f2 + strike
  let b = f2 / a
  let rho = self.base.correlation
  let sigma1 = variance1.sqrt()
  let sigma2 = variance2.sqrt()
  let std_dev = (variance1 + b * b * variance2 - 2.0 * rho * b * sigma1 * sigma2).sqrt()
  let log_moneyness = @math.ln(f1 / a)
  let d1 = (
      log_moneyness +
      (0.5 * variance1 + 0.5 * b * b * variance2 - b * rho * sigma1 * sigma2)
    ) /
    std_dev
  let d2 = (
      log_moneyness +
      (
        -0.5 * variance1 +
        variance2 * b * (0.5 * b - 1.0) +
        rho * sigma1 * sigma2
      )
    ) /
    std_dev
  let d3 = (log_moneyness + (-0.5 * variance1 + 0.5 * b * b * variance2)) /
    std_dev
  let phi = @distributions.CumulativeNormalDistribution::new()
  discount *
  cp *
  (
    f1 * phi.evaluate(cp * d1) -
    f2 * phi.evaluate(cp * d2) -
    strike * phi.evaluate(cp * d3)
  )
}
