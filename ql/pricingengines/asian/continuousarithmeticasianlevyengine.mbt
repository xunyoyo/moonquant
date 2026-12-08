// Ported from QuantLib v1.44 ql/pricingengines/asian/continuousarithmeticasianlevyengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/continuousarithmeticasianlevyengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct ContinuousArithmeticAsianLevyEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv current_average : @observe.Handle[&@quotes.Quote]
}

///|
pub fn ContinuousArithmeticAsianLevyEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  current_average : @observe.Handle[&@quotes.Quote],
) -> ContinuousArithmeticAsianLevyEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(current_average),
  )
  { engine, process, current_average, }
}

///|
pub impl @observe.Observable for ContinuousArithmeticAsianLevyEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for ContinuousArithmeticAsianLevyEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for ContinuousArithmeticAsianLevyEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ContinuousAveragingAsianOptionEngine for ContinuousArithmeticAsianLevyEngine with fn core(
  self,
) {
  self.engine
}

///|
pub fn ContinuousArithmeticAsianLevyEngine::calculate(
  self : ContinuousArithmeticAsianLevyEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  @base.ql_require(
    arguments.average_type == Some(@instruments.Arithmetic),
    "not an Arithmetic average option",
  )
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European Option",
  )
  guard arguments.start_date is Some(start_date) else {
    @base.ql_fail("start date not provided")
  }
  @base.ql_require(start_date != Default::default(), "start date not provided")
  let risk_free = self.process.risk_free_rate().get()
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  @base.ql_require(
    start_date <= reference_date,
    "start date must be earlier than or equal to reference date",
  )

  let rdc = @curvebase.TermStructure::day_counter(risk_free)
  let dividend = self.process.dividend_yield().get()
  let ddc = @curvebase.TermStructure::day_counter(dividend)
  let spot = self.process.state_variable().get().value()
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("non-plain payoff given")
  }
  let maturity = exercise.last_date()
  let full_time = rdc.year_fraction(start_date, maturity)
  let remaining_time = rdc.year_fraction(reference_date, maturity)
  let strike = payoff.strike()
  let volatility = self.process
    .black_volatility()
    .get()
    .black_vol(maturity, strike)
  let cdf = @distributions.CumulativeNormalDistribution::new()
  let rate = asian_continuous_rate(risk_free, maturity, rdc)
  let dividend_yield = asian_continuous_rate(dividend, maturity, ddc)
  let carry = rate - dividend_yield
  let nonzero_carry = carry.abs() > 1000.0 * 2.220446049250313e-16
  let discount = @math.exp(-rate * remaining_time)
  let discounted_average = if nonzero_carry {
    spot /
    (full_time * carry) *
    (@math.exp((carry - rate) * remaining_time) - discount)
  } else {
    spot * remaining_time / full_time * discount
  }

  let adjusted_strike = if remaining_time < full_time {
    @base.ql_require(
      !self.current_average.empty(),
      "current average required for seasoned option",
    )
    let average = self.current_average.get()
    @base.ql_require(
      average.is_valid(),
      "current average required for seasoned option",
    )
    strike - (full_time - remaining_time) / full_time * average.value()
  } else {
    strike
  }
  let mean_factor = if nonzero_carry {
    (@math.exp(carry * remaining_time) - 1.0) / carry
  } else {
    remaining_time
  }
  let second_moment_exponent = 2.0 * carry + volatility * volatility
  let second_moment = 2.0 *
    spot *
    spot /
    (carry + volatility * volatility) *
    (
      (@math.exp(second_moment_exponent * remaining_time) - 1.0) /
      second_moment_exponent -
      mean_factor
    )
  let log_second_moment = @math.ln(second_moment / (full_time * full_time))
  let variance = log_second_moment -
    2.0 * (rate * remaining_time + @math.ln(discounted_average))
  let std_dev = variance.sqrt()
  let d1 = 1.0 / std_dev * (log_second_moment / 2.0 - @math.ln(adjusted_strike))
  let d2 = d1 - std_dev
  let call = discounted_average * cdf.evaluate(d1) -
    adjusted_strike * discount * cdf.evaluate(d2)
  let value = match @instruments.TypePayoff::option_type(payoff) {
    @valuation.Call => call
    @valuation.Put => call - discounted_average + adjusted_strike * discount
  }
  results.instrument_results.set_values(value~)
}
