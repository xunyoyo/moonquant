// Ported from QuantLib v1.44 ql/pricingengines/basket/kirkengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/kirkengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Kirk's approximation for European spread options.
pub struct KirkEngine {
  priv base : SpreadBlackScholesVanillaEngineBase
}

///|
pub fn KirkEngine::new(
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
pub impl @observe.Observable for KirkEngine with fn node(self) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl @valuation.AbstractPricingEngine for KirkEngine with fn reset(self) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for KirkEngine with fn calculate(self) raise {
  SpreadBlackScholesVanillaEngine::calculate_from_arguments(self)
}

///|
pub impl @options.BasketOptionEngine for KirkEngine with fn core(self) {
  self.base.core
}

///|
pub impl SpreadBlackScholesVanillaEngine for KirkEngine with fn spread_base(
  self,
) {
  self.base
}

///|
pub impl SpreadBlackScholesVanillaEngine for KirkEngine with fn calculate_spread(
  self,
  f1,
  f2,
  strike,
  option_type,
  variance1,
  variance2,
  discount,
) raise {
  let denominator = f2 + strike
  let forward = f1 / denominator
  let weight = f2 / denominator
  let std_dev = (variance1 +
  variance2 * @ql_math.squared(weight) -
  2.0 * self.base.correlation * (variance1 * variance2).sqrt() * weight).sqrt()
  let black = @formulas.BlackCalculator::new(
    option_type,
    1.0,
    forward,
    std_dev,
    discount~,
  )
  denominator * black.value()
}
