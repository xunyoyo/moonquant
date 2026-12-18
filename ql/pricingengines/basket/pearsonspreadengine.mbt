// Ported from QuantLib v1.44 ql/pricingengines/basket/pearsonspreadengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/pearsonspreadengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Yassine Idyiahia

///|
/// Pearson's one dimensional integration engine for European spread options.
pub struct PearsonSpreadEngine {
  priv base : SpreadBlackScholesVanillaEngineBase
  priv integration_tolerance : Double
  priv max_integration_iterations : Int32
  priv n_std : Double
}

///|
pub fn PearsonSpreadEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
  integration_tolerance~ : Double = 1.0e-10,
  max_integration_iterations~ : Int32 = 10000,
  n_std~ : Double = 8.0,
) -> Self raise @base.QlError {
  {
    base: SpreadBlackScholesVanillaEngineBase::new(
      process1, process2, correlation,
    ),
    integration_tolerance,
    max_integration_iterations,
    n_std,
  }
}

///|
pub impl @observe.Observable for PearsonSpreadEngine with fn node(self) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl @valuation.AbstractPricingEngine for PearsonSpreadEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for PearsonSpreadEngine with fn calculate(
  self,
) raise {
  SpreadBlackScholesVanillaEngine::calculate_from_arguments(self)
}

///|
pub impl @options.BasketOptionEngine for PearsonSpreadEngine with fn core(self) {
  self.base.core
}

///|
pub impl SpreadBlackScholesVanillaEngine for PearsonSpreadEngine with fn spread_base(
  self,
) {
  self.base
}

///|
pub impl SpreadBlackScholesVanillaEngine for PearsonSpreadEngine with fn calculate_spread(
  self,
  f1,
  f2,
  strike,
  option_type,
  variance1,
  variance2,
  discount,
) raise {
  let sigma1 = variance1.sqrt()
  let sigma2 = variance2.sqrt()
  let rho = self.base.correlation
  let sigma1_cond = sigma1 * (1.0 - rho * rho).max(0.0).sqrt()
  let normal = @distributions.NormalDistribution::new()
  let integrand = fn(z) raise {
    let f2z = f2 * @math.exp(-0.5 * variance2 + sigma2 * z)
    let effective_strike = f2z + strike
    let f1_cond = f1 * @math.exp(rho * sigma1 * z - 0.5 * rho * rho * variance1)
    let conditional_value = if effective_strike <= 0.0 {
      (f1_cond - effective_strike).max(0.0)
    } else {
      @formulas.BlackCalculator::new(
        option_type, effective_strike, f1_cond, sigma1_cond,
      ).value()
    }
    // NormalDistribution.evaluate is the standard normal density φ(z), matching QuantLib NormalDistribution::operator().
    normal.evaluate(z) * conditional_value
  }
  let integrator = @integrals.GaussLobattoIntegral::new(
    self.max_integration_iterations,
    self.integration_tolerance,
  )
  discount *
  @integrals.Integrator::call(integrator, integrand, -self.n_std, self.n_std)
}
