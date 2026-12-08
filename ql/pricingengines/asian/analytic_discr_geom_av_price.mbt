// Ported from QuantLib v1.44 ql/pricingengines/asian/analytic_discr_geom_av_price.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/analytic_discr_geom_av_price.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005 Gary Kennedy
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct AnalyticDiscreteGeometricAveragePriceAsianEngine {
  priv engine : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticDiscreteGeometricAveragePriceAsianEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticDiscreteGeometricAveragePriceAsianEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.DiscreteAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for AnalyticDiscreteGeometricAveragePriceAsianEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDiscreteGeometricAveragePriceAsianEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDiscreteGeometricAveragePriceAsianEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DiscreteAveragingAsianOptionEngine for AnalyticDiscreteGeometricAveragePriceAsianEngine with fn core(
  self,
) {
  self.engine
}

///|
pub fn AnalyticDiscreteGeometricAveragePriceAsianEngine::calculate(
  self : AnalyticDiscreteGeometricAveragePriceAsianEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European Option",
  )

  // The arithmetic engine uses this engine as a control variate.
  let (running_log, past_fixings) = if arguments.average_type ==
    Some(@instruments.Geometric) {
    (
      geometric_running_log(arguments.running_accumulator),
      asian_past_fixings(arguments.past_fixings),
    )
  } else {
    (1.0, 0)
  }
  let payoff = asian_plain_payoff(arguments.payoff)
  let risk_free = self.process.risk_free_rate().get()
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let rdc = @curvebase.TermStructure::day_counter(risk_free)
  let dividend = self.process.dividend_yield().get()
  let ddc = @curvebase.TermStructure::day_counter(dividend)
  let vol = self.process.black_volatility().get()
  let vdc = @curvebase.TermStructure::day_counter(vol)
  let times = geometric_fixing_times(
    arguments.fixing_dates,
    reference_date,
    vdc,
  )
  let count = (past_fixings + times.length()).to_double()
  let past_weight = past_fixings.to_double() / count
  let future_weight = 1.0 - past_weight
  let time_sum = times.fold(init=0.0, (sum, time) => sum + time)
  let expiry = exercise.last_date()
  let volatility = vol.black_vol(expiry, payoff.strike())
  let time_covariance = geometric_time_covariance(times, past_fixings, time_sum)
  let variance = volatility * volatility / count / count * time_covariance
  let std_dev_derivative = time_covariance.sqrt() / count
  let geo_std_dev = volatility * std_dev_derivative
  let mean_derivative = -(volatility * time_sum) / count
  let dividend_rate = asian_continuous_rate(dividend, expiry, ddc)
  let rate = asian_continuous_rate(risk_free, expiry, rdc)
  let drift = rate - dividend_rate - 0.5 * volatility * volatility
  let spot = self.process.state_variable().get().value()
  @base.ql_require(spot > 0.0, "positive underlying value required")

  let past_count = if past_fixings == 0 {
    1.0
  } else {
    past_fixings.to_double()
  }
  let mean = past_weight * running_log / past_count +
    future_weight * @math.ln(spot) +
    drift * time_sum / count
  let forward = @math.exp(mean + variance / 2.0)
  let discount = risk_free.discount(expiry)
  let black = @formulas.BlackCalculator::from_payoff(
    payoff,
    forward,
    variance.sqrt(),
    discount~,
  )
  let value = black.value()
  let delta = future_weight * black.delta(forward) * forward / spot
  let gamma = forward *
    future_weight /
    (spot * spot) *
    (
      black.gamma(forward) * future_weight * forward -
      past_weight * black.delta(forward)
    )
  results.instrument_results.set_values(value~)
  results.greeks.set_delta(Some(delta))
  results.greeks.set_gamma(Some(gamma))

  let log_strike = @math.ln(payoff.strike())
  let (cdf, density) = if geo_std_dev > 2.220446049250313e-16 {
    let x = (mean - log_strike + variance) / geo_std_dev
    (
      @distributions.CumulativeNormalDistribution::new().evaluate(x),
      @distributions.NormalDistribution::new().evaluate(x),
    )
  } else {
    (if mean > log_strike { 1.0 } else { 0.0 }, 0.0)
  }
  let forward_derivative = mean_derivative + geo_std_dev * std_dev_derivative
  let mut vega = forward *
    discount *
    (forward_derivative * cdf + density * std_dev_derivative)
  if @instruments.TypePayoff::option_type(payoff) == @valuation.Put {
    vega -= discount * forward * forward_derivative
  }
  results.greeks.set_vega(Some(vega))

  let t_rho = rdc.year_fraction(reference_date, expiry)
  results.greeks.set_rho(
    Some(
      black.rho(t_rho) * time_sum / (count * t_rho) -
      (t_rho - time_sum / count) * value,
    ),
  )
  let t_div = ddc.year_fraction(
    @curvebase.TermStructure::reference_date(dividend),
    expiry,
  )
  results.greeks.set_dividend_rho(
    Some(black.dividend_rho(t_div) * time_sum / (count * t_div)),
  )
  results.more_greeks.set_strike_sensitivity(Some(black.strike_sensitivity()))
  results.greeks.set_theta(
    Some(@framework.black_scholes_theta(self.process, value, delta, gamma)),
  )
}

///|
fn asian_exercise(
  exercise : &@valuation.Exercise?,
) -> &@valuation.Exercise raise @base.QlError {
  match exercise {
    Some(value) => value
    None => @base.ql_fail("no exercise given")
  }
}

///|
fn asian_plain_payoff(
  payoff : &@instruments.StrikedTypePayoff?,
) -> &@instruments.StrikedTypePayoff raise @base.QlError {
  guard payoff is Some(payoff) else { @base.ql_fail("non-plain payoff given") }
  @base.ql_require(
    payoff.payoff_kind() == @instruments.PlainVanilla,
    "non-plain payoff given",
  )
  payoff
}

///|
fn asian_accumulator(accumulator : Double?) -> Double raise @base.QlError {
  match accumulator {
    Some(value) => value
    None => @base.ql_fail("null running product")
  }
}

///|
fn asian_past_fixings(past_fixings : Int32?) -> Int32 raise @base.QlError {
  match past_fixings {
    Some(value) => value
    None => @base.ql_fail("null past-fixing number")
  }
}

///|
fn geometric_running_log(accumulator : Double?) -> Double raise @base.QlError {
  let accumulator = asian_accumulator(accumulator)
  @base.ql_require(
    accumulator > 0.0,
    "positive running product required: \{accumulator} not allowed",
  )
  @math.ln(accumulator)
}

///|
fn asian_continuous_rate(
  curve : &@yield.YieldTermStructure,
  expiry : @time.Date,
  dc : @time.DayCounter,
) -> Double raise @base.QlError {
  curve
  .zero_rate_date(
    expiry,
    dc,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  )
  .rate()
}

///|
fn geometric_fixing_times(
  dates : Array[@time.Date],
  start : @time.Date,
  dc : @time.DayCounter,
) -> Array[Double] raise @base.QlError {
  let times : Array[Double] = []
  for date in dates {
    if date >= start {
      times.push(dc.year_fraction(start, date))
    }
  }
  times
}

///|
fn geometric_time_covariance(
  times : Array[Double],
  past_fixings : Int32,
  time_sum : Double,
) -> Double {
  let count = past_fixings + times.length()
  let mut weighted_time = 0.0
  for i in (past_fixings + 1)..<count {
    weighted_time += times[i - past_fixings - 1] * (count - i).to_double()
  }
  time_sum + 2.0 * weighted_time
}
