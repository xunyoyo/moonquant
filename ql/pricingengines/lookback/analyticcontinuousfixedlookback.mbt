// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuousfixedlookback.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuousfixedlookback.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct AnalyticContinuousFixedLookbackEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousFixedLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticContinuousFixedLookbackEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticContinuousFixedLookbackEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousFixedLookbackOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub fn AnalyticContinuousFixedLookbackEngine::calculate(
  self : AnalyticContinuousFixedLookbackEngine,
) -> Unit raise {
  let a = @valuation.GenericEngine::get_arguments(self.engine)
  let payoff = match a.payoff {
    Some(p) => @instruments.as_striked_type_payoff(p)
    None => None
  }
  let payoff = match payoff {
    Some(p) if p.payoff_kind() == @instruments.PlainVanilla => p
    _ => @base.ql_fail("Non-plain payoff given")
  }
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying")
  let strike = payoff.strike()
  let minmax = a.minmax.unwrap_or(0.0)
  let result = match @instruments.TypePayoff::option_type(payoff) {
    Call => {
      @base.ql_require(strike >= 0.0, "Strike must be positive or null")
      if strike <= minmax {
        AnalyticContinuousFixedLookbackEngine::fixed_lookback_a(
          self, 1.0, spot, strike, minmax, a,
        ) +
        AnalyticContinuousFixedLookbackEngine::risk_discount(self, a) *
        (minmax - strike)
      } else {
        AnalyticContinuousFixedLookbackEngine::fixed_lookback_a(
          self, 1.0, spot, strike, strike, a,
        )
      }
    }
    Put => {
      @base.ql_require(strike > 0.0, "Strike must be positive")
      if strike >= minmax {
        AnalyticContinuousFixedLookbackEngine::fixed_lookback_a(
          self, -1.0, spot, strike, minmax, a,
        ) -
        AnalyticContinuousFixedLookbackEngine::risk_discount(self, a) *
        (minmax - strike)
      } else {
        AnalyticContinuousFixedLookbackEngine::fixed_lookback_a(
          self, -1.0, spot, strike, strike, a,
        )
      }
    }
  }
  @valuation.GenericEngine::get_results(self.engine).instrument_results.set_values(
    value=result,
  )
}

///|
fn AnalyticContinuousFixedLookbackEngine::fixed_lookback_a(
  self : AnalyticContinuousFixedLookbackEngine,
  eta : Double,
  spot : Double,
  strike : Double,
  level : Double,
  a : @options.ContinuousFixedLookbackOptionArguments,
) -> Double raise {
  let t = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(a.exercise.unwrap()),
  )
  let vol = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process.black_volatility().get(),
    t,
    strike,
  )
  let r = @yield.YieldTermStructure::zero_rate(
    self.process.risk_free_rate().get(),
    t,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::zero_rate(
    self.process.dividend_yield().get(),
    t,
    @curvebase.Continuous,
  ).rate()
  let dr = @yield.YieldTermStructure::discount_time(
    self.process.risk_free_rate().get(),
    t,
  )
  let dq = @yield.YieldTermStructure::discount_time(
    self.process.dividend_yield().get(),
    t,
  )
  let dev = vol * t.sqrt()
  let lambda = 2.0 * (r - q) / (vol * vol)
  let s = spot / level
  let d1 = @core_math.ln(s) / dev + 0.5 * (lambda + 1.0) * dev
  let n = @distributions.CumulativeNormalDistribution::new()
  let n1 = n.evaluate(eta * d1)
  let n2 = n.evaluate(eta * (d1 - dev))
  let n3 = n.evaluate(eta * (d1 - lambda * dev))
  let n4 = n.evaluate(eta * d1)
  eta *
  (
    spot * dq * n1 -
    level * dr * n2 -
    spot * dr * (@core_math.pow(s, -lambda) * n3 - dq * n4 / dr) / lambda
  )
}

///|
fn AnalyticContinuousFixedLookbackEngine::risk_discount(
  self : AnalyticContinuousFixedLookbackEngine,
  a : @options.ContinuousFixedLookbackOptionArguments,
) -> Double raise {
  let t = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(a.exercise.unwrap()),
  )
  @yield.YieldTermStructure::discount_time(
    self.process.risk_free_rate().get(),
    t,
  )
}

///|
pub impl @observe.Observable for AnalyticContinuousFixedLookbackEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousFixedLookbackEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousFixedLookbackEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|

///|
pub impl @options.ContinuousFixedLookbackOptionEngine for AnalyticContinuousFixedLookbackEngine with fn core(
  self,
) {
  self.engine
}
