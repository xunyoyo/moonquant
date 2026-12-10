// Ported from QuantLib v1.44 ql/pricingengines/vanilla/jumpdiffusionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/jumpdiffusionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Jump-diffusion engine for European vanilla options.
pub struct JumpDiffusionEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.Merton76Process
  priv relative_accuracy : Double
  priv max_iterations : Int32
}

///|
pub fn JumpDiffusionEngine::new(
  process : @equity.Merton76Process,
  relative_accuracy~ : Double = 1.0e-4,
  max_iterations~ : Int32 = 100,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, relative_accuracy, max_iterations, }
}

///|
pub fn JumpDiffusionEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non-striked payoff given")
  }

  let volatility = self.process.black_volatility().get()
  let risk_free = self.process.risk_free_rate().get()
  let expiry = exercise.last_date()
  let strike = payoff.strike()
  let variance = volatility.black_variance(expiry, strike)
  let vol_day_counter = @curvebase.TermStructure::day_counter(volatility)
  let vol_reference_date = @curvebase.TermStructure::reference_date(volatility)
  let t = vol_day_counter.year_fraction(vol_reference_date, expiry)
  let risk_free_discount = risk_free.discount(expiry)
  let risk_free_rate = -@math.ln(risk_free_discount) / t
  let rate_reference_date = @curvebase.TermStructure::reference_date(risk_free)

  let jump_volatility = self.process.log_jump_volatility().get().value()
  let jump_variance = jump_volatility * jump_volatility
  let mean_log_jump = self.process.log_mean_jump().get().value()
  let mu_plus_half_square_vol = mean_log_jump + 0.5 * jump_variance
  let k = @math.exp(mu_plus_half_square_vol) - 1.0
  let jump_intensity = self.process.jump_intensity().get().value()
  let poisson_rate = (k + 1.0) * jump_intensity
  let poisson = @distributions.PoissonDistribution::new(poisson_rate * t)

  let state_variable = self.process.state_variable()
  let dividend_yield = self.process.dividend_yield()
  let risk_free_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let volatility_curve : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let initial_rate = @yield.FlatForward::with_rate(
    rate_reference_date, risk_free_rate, vol_day_counter,
  )
  let initial_volatility = @equityfx.BlackConstantVol::new(
    @curvebase.TermStructure::reference_date(volatility),
    @curvebase.TermStructure::calendar(volatility),
    0.0,
    vol_day_counter,
  )
  risk_free_curve.link_to(Some(initial_rate))
  volatility_curve.link_to(Some(initial_volatility))
  let black_scholes_process = @equity.GeneralizedBlackScholesProcess::new(
    state_variable, dividend_yield, risk_free_curve, volatility_curve,
  )
  let base_pricer = AnalyticEuropeanEngine::new(black_scholes_process)
  let base_arguments = @instruments.OneAssetOptionEngine::core(base_pricer).get_arguments()
  base_arguments.set_payoff(arguments.payoff)
  base_arguments.set_exercise(arguments.exercise)
  let base_results = @instruments.OneAssetOptionEngine::core(base_pricer).get_results()

  results.instrument_results.set_values(value=0.0)
  results.greeks.set_delta(Some(0.0))
  results.greeks.set_gamma(Some(0.0))
  results.greeks.set_theta(Some(0.0))
  results.greeks.set_vega(Some(0.0))
  results.greeks.set_rho(Some(0.0))
  results.greeks.set_dividend_rho(Some(0.0))

  let mut last_contribution = 1.0
  let mut i = 0
  let floor_poisson_rate = poisson_rate * t
  while (last_contribution > self.relative_accuracy && i < self.max_iterations) ||
        i.to_double() < floor_poisson_rate {
    let v = ((variance + i.to_double() * jump_variance) / t).sqrt()
    let r = risk_free_rate -
      jump_intensity * k +
      i.to_double() * mu_plus_half_square_vol / t
    let rate_curve = @yield.FlatForward::with_rate(
      rate_reference_date, r, vol_day_counter,
    )
    let vol_curve = @equityfx.BlackConstantVol::new(
      rate_reference_date,
      @curvebase.TermStructure::calendar(volatility),
      v,
      vol_day_counter,
    )
    risk_free_curve.link_to(Some(rate_curve))
    volatility_curve.link_to(Some(vol_curve))
    @valuation.AbstractPricingEngine::calculate(base_pricer)

    let weight = poisson.evaluate(i.to_uint64())
    let base_value = base_results.instrument_results.value.unwrap()
    let base_delta = base_results.greeks.delta.unwrap()
    let base_gamma = base_results.greeks.gamma.unwrap()
    let base_theta = base_results.greeks.theta.unwrap()
    let base_vega = base_results.greeks.vega.unwrap()
    let base_rho = base_results.greeks.rho.unwrap()
    let base_dividend_rho = base_results.greeks.dividend_rho.unwrap()
    let value = results.instrument_results.value.unwrap() + weight * base_value
    let delta = results.greeks.delta.unwrap() + weight * base_delta
    let gamma = results.greeks.gamma.unwrap() + weight * base_gamma
    let vega = results.greeks.vega.unwrap() +
      weight * (variance / t).sqrt() / v * base_vega
    let theta_correction = base_vega *
      (i.to_double() * jump_variance) /
      (2.0 * v * t * t) +
      base_rho * i.to_double() * mu_plus_half_square_vol / (t * t)
    let mut theta = results.greeks.theta.unwrap() +
      weight * (base_theta + theta_correction + poisson_rate * base_value)
    if i != 0 {
      theta = theta -
        poisson.evaluate((i - 1).to_uint64()) * poisson_rate * base_value
    }
    let rho = results.greeks.rho.unwrap() + weight * base_rho
    let dividend_rho = results.greeks.dividend_rho.unwrap() +
      weight * base_dividend_rho
    results.instrument_results.set_values(value~)
    results.greeks.set_delta(Some(delta))
    results.greeks.set_gamma(Some(gamma))
    results.greeks.set_theta(Some(theta))
    results.greeks.set_vega(Some(vega))
    results.greeks.set_rho(Some(rho))
    results.greeks.set_dividend_rho(Some(dividend_rho))

    last_contribution = contribution(base_value, value)
      .max(contribution(base_delta, delta))
      .max(contribution(base_gamma, gamma))
      .max(contribution(base_theta, theta))
      .max(contribution(base_vega, vega))
      .max(contribution(base_rho, rho))
      .max(contribution(base_dividend_rho, dividend_rho)) *
      weight
    i = i + 1
  }
  @base.ql_ensure(
    i < self.max_iterations,
    "jump-diffusion iterations have not been enough to reach required accuracy",
  )
}

///|
fn contribution(value : Double, total : Double) -> Double {
  value.abs() / (if total.abs() > @base.QL_EPSILON { total.abs() } else { 1.0 })
}

///|
pub impl @observe.Observable for JumpDiffusionEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for JumpDiffusionEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for JumpDiffusionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for JumpDiffusionEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for JumpDiffusionEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
