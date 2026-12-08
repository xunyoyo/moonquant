// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuouspartialfloatinglookback.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuouspartialfloatinglookback.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2014 Francois Botha

///|
pub struct AnalyticContinuousPartialFloatingLookbackEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousPartialFloatingLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticContinuousPartialFloatingLookbackEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticContinuousPartialFloatingLookbackEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousPartialFloatingLookbackOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub fn AnalyticContinuousPartialFloatingLookbackEngine::calculate(
  self : AnalyticContinuousPartialFloatingLookbackEngine,
) -> Unit raise {
  let a = @valuation.GenericEngine::get_arguments(self.engine)
  let option_type = match a.payoff {
    Some(payoff) => @valuation.Payoff::floating_option_type(payoff)
    None => None
  }
  let option_type = match option_type {
    Some(option_type) => option_type
    None => @base.ql_fail("Non-floating payoff given")
  }
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying")
  let eta = match option_type {
    Call => 1.0
    Put => -1.0
  }
  let value = AnalyticContinuousPartialFloatingLookbackEngine::a_value(
    self, a, eta,
  )
  @valuation.GenericEngine::get_results(self.engine).instrument_results.set_values(
    value~,
  )
}

///|
fn AnalyticContinuousPartialFloatingLookbackEngine::a_value(
  self : AnalyticContinuousPartialFloatingLookbackEngine,
  a : @options.ContinuousPartialFloatingLookbackOptionArguments,
  eta : Double,
) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let exercise = a.exercise.unwrap()
  let residual = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(exercise),
  )
  let minmax = a.minmax.unwrap()
  let lambda = a.lambda.unwrap()
  let end_time = @processes.StochasticProcess1D::time(
    self.process,
    a.lookback_period_end.unwrap(),
  )
  let full_lookback_period = end_time == residual
  let carry_rate = @yield.YieldTermStructure::zero_rate(
      self.process.risk_free_rate().get(),
      residual,
      @curvebase.Continuous,
    ).rate() -
    @yield.YieldTermStructure::zero_rate(
      self.process.dividend_yield().get(),
      residual,
      @curvebase.Continuous,
    ).rate()
  let vol = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process.black_volatility().get(),
    residual,
    minmax,
  )
  let x = 2.0 * carry_rate / (vol * vol)
  let s = spot / minmax
  let ls = @core_math.ln(s)
  let deviation = vol * residual.sqrt()
  let d1 = ls / deviation + 0.5 * (x + 1.0) * deviation
  let d2 = d1 - deviation
  let (e1, e2) = if full_lookback_period {
    (0.0, 0.0)
  } else {
    let interval = residual - end_time
    let e1 = (carry_rate + vol * vol / 2.0) * interval / (vol * interval.sqrt())
    (e1, e1 - vol * interval.sqrt())
  }
  let sqrt_end = end_time.sqrt()
  let f1 = (ls + (carry_rate + vol * vol / 2.0) * end_time) / (vol * sqrt_end)
  let f2 = f1 - vol * sqrt_end
  let l1 = @core_math.ln(lambda) / vol
  let g1 = l1 / residual.sqrt()
  let normal = @distributions.CumulativeNormalDistribution::new()
  let n1 = normal.evaluate(eta * (d1 - g1))
  let n2 = normal.evaluate(eta * (d2 - g1))
  let (rho1, rho2, rho3) = if full_lookback_period {
    (1.0, 0.0, -1.0)
  } else {
    let fraction = end_time / residual
    (fraction.sqrt(), -(1.0 - fraction).sqrt(), -fraction.sqrt())
  }
  let b1 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(rho1)
  let b2 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(rho2)
  let b3 = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(rho3)
  let n3 = b1.call(
    eta * (-f1 + 2.0 * carry_rate * sqrt_end / vol),
    eta * (-d1 + x * deviation - g1),
  )
  let (n4, n5, n6, n7) = if full_lookback_period {
    (normal.evaluate(-eta * (d1 + g1)), 0.0, 0.0, 0.0)
  } else {
    let interval = residual - end_time
    let g2 = l1 / interval.sqrt()
    (
      b2.call(-eta * (d1 + g1), eta * (e1 + g2)),
      b2.call(-eta * (d1 - g1), eta * (e1 - g2)),
      b3.call(-eta * f2, eta * (d2 - g1)),
      normal.evaluate(eta * (e2 - g2)),
    )
  }
  let n8 = normal.evaluate(-eta * f1)
  let pow_s = @core_math.pow(s, -x)
  let pow_lambda = @core_math.pow(lambda, x)
  let risk_free_discount = @yield.YieldTermStructure::discount_time(
    self.process.risk_free_rate().get(),
    residual,
  )
  let dividend_discount = @yield.YieldTermStructure::discount_time(
    self.process.dividend_yield().get(),
    residual,
  )
  if full_lookback_period {
    eta *
    (
      spot * dividend_discount * n1 -
      lambda * minmax * risk_free_discount * n2 +
      spot *
      risk_free_discount *
      lambda /
      x *
      (pow_s * n3 - dividend_discount / risk_free_discount * pow_lambda * n4)
    )
  } else {
    eta *
    (
      spot * dividend_discount * n1 -
      lambda * minmax * risk_free_discount * n2 +
      spot *
      risk_free_discount *
      lambda /
      x *
      (pow_s * n3 - dividend_discount / risk_free_discount * pow_lambda * n4) +
      spot * dividend_discount * n5 +
      risk_free_discount * lambda * minmax * n6 -
      @core_math.exp(-carry_rate * (residual - end_time)) *
      dividend_discount *
      (1.0 + 0.5 * vol * vol / carry_rate) *
      lambda *
      spot *
      n7 *
      n8
    )
  }
}

///|
pub impl @observe.Observable for AnalyticContinuousPartialFloatingLookbackEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousPartialFloatingLookbackEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousPartialFloatingLookbackEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ContinuousPartialFloatingLookbackOptionEngine for AnalyticContinuousPartialFloatingLookbackEngine with fn core(
  self,
) {
  self.engine
}
