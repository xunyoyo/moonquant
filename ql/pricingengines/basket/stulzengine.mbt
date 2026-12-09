// Ported from QuantLib v1.44 ql/pricingengines/basket/stulzengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/stulzengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2004 Neil Firth
// Copyright (C) 2007 StatPro Italia srl

///|
fn euro_two_asset_min_basket_call(
  forward1 : Double,
  forward2 : Double,
  strike : Double,
  discount : Double,
  variance1 : Double,
  variance2 : Double,
  correlation : Double,
) -> Double raise {
  let std_dev1 = variance1.sqrt()
  let std_dev2 = variance2.sqrt()
  let variance = variance1 + variance2 - 2.0 * correlation * std_dev1 * std_dev2
  let std_dev = variance.sqrt()
  let mod_rho1 = (correlation * std_dev2 - std_dev1) / std_dev
  let mod_rho2 = (correlation * std_dev1 - std_dev2) / std_dev
  let d1 = (@math.ln(forward1 / forward2) + 0.5 * variance) / std_dev
  let (alpha, beta, gamma) = if strike != 0.0 {
    let biv = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
      correlation,
    )
    let biv_mod1 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
      mod_rho1,
    )
    let biv_mod2 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
      mod_rho2,
    )
    let d1_1 = (@math.ln(forward1 / strike) + 0.5 * variance1) / std_dev1
    let d1_2 = (@math.ln(forward2 / strike) + 0.5 * variance2) / std_dev2
    (
      biv_mod1.call(d1_1, -d1),
      biv_mod2.call(d1_2, d1 - std_dev),
      biv.call(d1_1 - std_dev1, d1_2 - std_dev2),
    )
  } else {
    let cumulative = @distributions.CumulativeNormalDistribution::new()
    (cumulative.evaluate(-d1), cumulative.evaluate(d1 - std_dev), 1.0)
  }
  discount * (forward1 * alpha + forward2 * beta - strike * gamma)
}

///|
fn euro_two_asset_max_basket_call(
  forward1 : Double,
  forward2 : Double,
  strike : Double,
  discount : Double,
  variance1 : Double,
  variance2 : Double,
  correlation : Double,
) -> Double raise {
  let black1 = @formulas.black_formula(
      @valuation.Call,
      strike,
      forward1,
      variance1.sqrt(),
    ) *
    discount
  let black2 = @formulas.black_formula(
      @valuation.Call,
      strike,
      forward2,
      variance2.sqrt(),
    ) *
    discount
  black1 +
  black2 -
  euro_two_asset_min_basket_call(
    forward1, forward2, strike, discount, variance1, variance2, correlation,
  )
}

///|
/// Closed-form engine for European options on the minimum or maximum of two assets.
pub struct StulzEngine {
  core : @valuation.GenericEngine[
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  process1 : @equity.GeneralizedBlackScholesProcess
  process2 : @equity.GeneralizedBlackScholesProcess
  correlation : Double
}

///|
pub fn StulzEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
) -> StulzEngine raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @options.BasketOptionArguments::new(),
    @instruments.MultiAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process1),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process2),
  )
  { core, process1, process2, correlation, }
}

///|
pub impl @observe.Observable for StulzEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for StulzEngine with fn reset(self) {
  @valuation.PricingEngineResults::reset(
    @valuation.GenericEngine::get_results(self.core),
  )
}

///|
pub impl @valuation.AbstractPricingEngine for StulzEngine with fn calculate(
  self,
) raise {
  let args = self.core.get_arguments()
  let exercise = basket_exercise(args)
  // Mirrors the cast in stulzengine.cpp:116 (D0246, K0053).
  let european_exercise = exercise.as_european_exercise()
  @base.ql_require(european_exercise is Some(_), "not an European Option")
  let payoff = match args.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("unknown basket type")
  }
  // Check the underlying payoff type through D0232 and K0056.
  let minimum = @options.as_min_basket_payoff(payoff)
  let maximum = if minimum is None {
    @options.as_max_basket_payoff(payoff)
  } else {
    None
  }
  @base.ql_require(
    minimum is Some(_) || maximum is Some(_),
    "unknown basket type",
  )
  let basket_payoff = match minimum {
    Some(value) => @options.BasketPayoff::base_payoff(value)
    None => @options.BasketPayoff::base_payoff(maximum.unwrap())
  }
  let payoff = @instruments.as_plain_vanilla_payoff(basket_payoff)
  @base.ql_require(payoff is Some(_), "non-plain payoff given")
  let payoff = payoff.unwrap()
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let maturity = @valuation.Exercise::last_date(european_exercise.unwrap())
  let variance1 = @equityfx.BlackVolTermStructure::black_variance(
    self.process1.black_volatility().get(),
    maturity,
    strike,
  )
  let variance2 = @equityfx.BlackVolTermStructure::black_variance(
    self.process2.black_volatility().get(),
    maturity,
    strike,
  )
  let discount = @yield.YieldTermStructure::discount(
    self.process1.risk_free_rate().get(),
    maturity,
  )
  let dividend_discount1 = @yield.YieldTermStructure::discount(
    self.process1.dividend_yield().get(),
    maturity,
  )
  let dividend_discount2 = @yield.YieldTermStructure::discount(
    self.process2.dividend_yield().get(),
    maturity,
  )
  let spot1 = self.process1.state_variable().get().value()
  let spot2 = self.process2.state_variable().get().value()
  let forward1 = spot1 * dividend_discount1 / discount
  let forward2 = spot2 * dividend_discount2 / discount
  let is_maximum = maximum is Some(_)
  let value = match option_type {
    @valuation.Call =>
      if is_maximum {
        euro_two_asset_max_basket_call(
          forward1,
          forward2,
          strike,
          discount,
          variance1,
          variance2,
          self.correlation,
        )
      } else {
        euro_two_asset_min_basket_call(
          forward1,
          forward2,
          strike,
          discount,
          variance1,
          variance2,
          self.correlation,
        )
      }
    @valuation.Put => {
      let call0 = if is_maximum {
        euro_two_asset_max_basket_call(
          forward1,
          forward2,
          0.0,
          discount,
          variance1,
          variance2,
          self.correlation,
        )
      } else {
        euro_two_asset_min_basket_call(
          forward1,
          forward2,
          0.0,
          discount,
          variance1,
          variance2,
          self.correlation,
        )
      }
      let call_k = if is_maximum {
        euro_two_asset_max_basket_call(
          forward1,
          forward2,
          strike,
          discount,
          variance1,
          variance2,
          self.correlation,
        )
      } else {
        euro_two_asset_min_basket_call(
          forward1,
          forward2,
          strike,
          discount,
          variance1,
          variance2,
          self.correlation,
        )
      }
      strike * discount - call0 + call_k
    }
  }
  @valuation.InstrumentEngineResults::instrument_results(
    @valuation.GenericEngine::get_results(self.core),
  ).set_values(value~)
}

///|
pub impl @options.BasketOptionEngine for StulzEngine with fn core(self) {
  self.core
}
