// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuouspartialfixedlookback.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuouspartialfixedlookback.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2014 Francois Botha

///|
pub struct AnalyticContinuousPartialFixedLookbackEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousPartialFixedLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticContinuousPartialFixedLookbackEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticContinuousPartialFixedLookbackEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousPartialFixedLookbackOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub fn AnalyticContinuousPartialFixedLookbackEngine::calculate(
  self : AnalyticContinuousPartialFixedLookbackEngine,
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
  let strike = payoff.strike()
  @base.ql_require(
    @processes.StochasticProcess1D::x0(self.process) > 0.0,
    "negative or null underlying",
  )
  let eta = match @instruments.TypePayoff::option_type(payoff) {
    Call => {
      @base.ql_require(strike >= 0.0, "Strike must be positive or null")
      1.0
    }
    Put => {
      @base.ql_require(strike > 0.0, "Strike must be positive")
      -1.0
    }
  }
  let value = AnalyticContinuousPartialFixedLookbackEngine::partial_fixed_lookback_value(
    self, a, strike, eta,
  )
  @valuation.GenericEngine::get_results(self.engine).instrument_results.set_values(
    value~,
  )
}

///|
fn AnalyticContinuousPartialFixedLookbackEngine::partial_fixed_lookback_value(
  self : AnalyticContinuousPartialFixedLookbackEngine,
  a : @options.ContinuousPartialFixedLookbackOptionArguments,
  strike : Double,
  eta : Double,
) -> Double raise {
  let exercise = a.exercise.unwrap()
  let residual = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(exercise),
  )
  let start_date = a.lookback_period_start.unwrap()
  let start = @processes.StochasticProcess1D::time(self.process, start_date)
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let vol = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process.black_volatility().get(),
    residual,
    strike,
  )
  let rf = self.process.risk_free_rate().get()
  let div = self.process.dividend_yield().get()
  let r = @yield.YieldTermStructure::zero_rate(
    rf,
    residual,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::zero_rate(
    div,
    residual,
    @curvebase.Continuous,
  ).rate()
  let dr = @yield.YieldTermStructure::discount_time(rf, residual)
  let dq = @yield.YieldTermStructure::discount_time(div, residual)
  let carry = r - q
  let x = 2.0 * carry / (vol * vol)
  let s = spot / strike
  let ls = @core_math.ln(s)
  let dev = vol * residual.sqrt()
  let d1 = ls / dev + 0.5 * (x + 1.0) * dev
  let d2 = d1 - dev
  let different = start != residual
  let e1 = if different {
    (carry + vol * vol / 2.0) *
    (residual - start) /
    (vol * (residual - start).sqrt())
  } else {
    0.0
  }
  let e2 = if different { e1 - vol * (residual - start).sqrt() } else { 0.0 }
  let sqrt_start = start.sqrt()
  let f1 = (ls + (carry + vol * vol / 2.0) * start) / (vol * sqrt_start)
  let f2 = f1 - vol * sqrt_start
  let normal = @distributions.CumulativeNormalDistribution::new()
  let n1 = normal.evaluate(eta * d1)
  let n2 = normal.evaluate(eta * d2)
  let rho = if different { -(start / residual).sqrt() } else { -1.0 }
  let rho2 = if different { (1.0 - start / residual).sqrt() } else { 0.0 }
  let rho3 = -rho2
  let b1 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(rho)
  let b2 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(rho2)
  let b3 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(rho3)
  let n3 = b1.call(
    eta * (d1 - x * dev),
    eta * (-f1 + 2.0 * carry * sqrt_start / vol),
  )
  let n4 = b2.call(eta * e1, eta * d1)
  let n5 = b3.call(-eta * e1, eta * d1)
  let n6 = b1.call(eta * f2, -eta * d2)
  let n7 = normal.evaluate(eta * f1)
  let n8 = normal.evaluate(-eta * e2)
  let pow_s = @core_math.pow(s, -x)
  let carry_discount = @core_math.exp(-carry * (residual - start))
  eta *
  (
    spot * dq * n1 -
    strike * dr * n2 +
    spot * dr / x * (-pow_s * n3 + dq / dr * n4) -
    spot * dq * n5 -
    strike * dr * n6 +
    carry_discount * dq * (1.0 - 0.5 * vol * vol / carry) * spot * n7 * n8
  )
}

///|
pub impl @observe.Observable for AnalyticContinuousPartialFixedLookbackEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousPartialFixedLookbackEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousPartialFixedLookbackEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|

///|
pub impl @options.ContinuousPartialFixedLookbackOptionEngine for AnalyticContinuousPartialFixedLookbackEngine with fn core(
  self,
) {
  self.engine
}
