// Ported from QuantLib v1.44 ql/pricingengines/asian/analytic_discr_geom_av_strike.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/analytic_discr_geom_av_strike.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticDiscreteGeometricAverageStrikeAsianEngine {
  priv engine : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticDiscreteGeometricAverageStrikeAsianEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticDiscreteGeometricAverageStrikeAsianEngine raise @base.QlError {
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
pub impl @observe.Observable for AnalyticDiscreteGeometricAverageStrikeAsianEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDiscreteGeometricAverageStrikeAsianEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDiscreteGeometricAverageStrikeAsianEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DiscreteAveragingAsianOptionEngine for AnalyticDiscreteGeometricAverageStrikeAsianEngine with fn core(
  self,
) {
  self.engine
}

///|
pub fn AnalyticDiscreteGeometricAverageStrikeAsianEngine::calculate(
  self : AnalyticDiscreteGeometricAverageStrikeAsianEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  @base.ql_require(
    arguments.average_type == Some(@instruments.Geometric),
    "not a geometric average option",
  )
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  let running_log = geometric_running_log(arguments.running_accumulator)
  let past_fixings = asian_past_fixings(arguments.past_fixings)
  @base.ql_require(past_fixings == 0, "past fixings currently not managed")
  let payoff = asian_plain_payoff(arguments.payoff)

  let risk_free = self.process.risk_free_rate().get()
  let rdc = @curvebase.TermStructure::day_counter(risk_free)
  let dividend = self.process.dividend_yield().get()
  let ddc = @curvebase.TermStructure::day_counter(dividend)
  let vol = self.process.black_volatility().get()
  let vdc = @curvebase.TermStructure::day_counter(vol)
  guard arguments.fixing_dates.get(0) is Some(first_fixing) else {
    @base.ql_fail("at least one fixing date required")
  }
  let times = geometric_fixing_times(arguments.fixing_dates, first_fixing, vdc)
  let count = (past_fixings + times.length()).to_double()
  let past_weight = past_fixings.to_double() / count
  let future_weight = 1.0 - past_weight
  let time_sum = times.fold(init=0.0, (sum, time) => sum + time)
  let expiry = exercise.last_date()
  let residual_time = rdc.year_fraction(first_fixing, expiry)
  let spot = self.process.state_variable().get().value()
  @base.ql_require(spot > 0.0, "positive underlying value required")
  let volatility = vol.black_vol(expiry, spot)
  let dividend_rate = asian_continuous_rate(dividend, expiry, ddc)
  let rate = asian_continuous_rate(risk_free, expiry, rdc)
  let drift = rate - dividend_rate - 0.5 * volatility * volatility
  let time_covariance = geometric_time_covariance(times, past_fixings, time_sum)
  let variance = volatility * volatility / count / count * time_covariance
  let covariance = volatility * volatility / count * time_sum
  let spread_variance = variance +
    volatility * volatility * residual_time -
    2.0 * covariance
  let past_count = if past_fixings == 0 {
    1.0
  } else {
    past_fixings.to_double()
  }
  let running_log_average = running_log / past_count
  let mean = past_weight * running_log_average +
    future_weight * @math.ln(spot) +
    drift * time_sum / count
  let cdf = @distributions.CumulativeNormalDistribution::new()
  let std_dev = spread_variance.sqrt()
  let y1 = (
      @math.ln(spot) +
      (rate - dividend_rate) * residual_time -
      mean -
      variance / 2.0 +
      spread_variance / 2.0
    ) /
    std_dev
  let y2 = y1 - std_dev
  let discounted_spot = spot * @math.exp(-dividend_rate * residual_time)
  let discounted_average = @math.exp(
    mean + variance / 2.0 - rate * residual_time,
  )
  let value = match @instruments.TypePayoff::option_type(payoff) {
    @valuation.Call =>
      discounted_spot * cdf.evaluate(y1) - discounted_average * cdf.evaluate(y2)
    @valuation.Put =>
      -discounted_spot * cdf.evaluate(-y1) +
      discounted_average * cdf.evaluate(-y2)
  }
  results.instrument_results.set_values(value~)
}
