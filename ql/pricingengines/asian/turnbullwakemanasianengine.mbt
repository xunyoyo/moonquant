// Ported from QuantLib v1.44 ql/pricingengines/asian/turnbullwakemanasianengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/turnbullwakemanasianengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Skandinaviska Enskilda Banken AB (publ)

///|
pub struct TurnbullWakemanAsianEngine {
  priv engine : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn TurnbullWakemanAsianEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> TurnbullWakemanAsianEngine raise @base.QlError {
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
pub impl @observe.Observable for TurnbullWakemanAsianEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for TurnbullWakemanAsianEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for TurnbullWakemanAsianEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DiscreteAveragingAsianOptionEngine for TurnbullWakemanAsianEngine with fn core(
  self,
) {
  self.engine
}

///|
pub fn TurnbullWakemanAsianEngine::calculate(
  self : TurnbullWakemanAsianEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not a European Option",
  )
  @base.ql_require(
    arguments.average_type == Some(@instruments.Arithmetic),
    "must be Arithmetic Average::Type",
  )

  let past_fixings = asian_past_fixings(arguments.past_fixings)
  let count = (past_fixings + arguments.fixing_dates.length()).to_double()
  let accrued = if past_fixings != 0 {
    asian_accumulator(arguments.running_accumulator) / count
  } else {
    0.0
  }
  let additional = results.instrument_results.additional_results
  additional["accrued"] = @valuation.Real(accrued)
  let risk_free = self.process.risk_free_rate().get()
  let discount = risk_free.discount(exercise.last_date())
  additional["discount"] = @valuation.Real(discount)
  let payoff = asian_plain_payoff(arguments.payoff)
  let strike = payoff.strike()
  let effective_strike = strike - accrued
  additional["strike"] = @valuation.Real(strike)
  additional["effective_strike"] = @valuation.Real(effective_strike)
  let option_type = @instruments.TypePayoff::option_type(payoff)

  if effective_strike <= 0.0 {
    match option_type {
      @valuation.Call => {
        let spot = self.process.state_variable().get().value()
        let mut expected_average = accrued
        for date in arguments.fixing_dates {
          expected_average += spot *
            self.process.dividend_yield().get().discount(date) /
            risk_free.discount(date) /
            count
        }
        results.instrument_results.set_values(
          value=discount * (expected_average - strike),
        )
        results.greeks.set_delta(
          Some(discount * (expected_average - accrued) / spot),
        )
      }
      @valuation.Put => {
        results.instrument_results.set_values(value=0.0)
        results.greeks.set_delta(Some(0.0))
      }
    }
    results.greeks.set_gamma(Some(0.0))
    return
  }
  @base.ql_require(
    effective_strike > 0.0,
    "expected effectiveStrike to be positive",
  )

  let forwards : Array[Double] = []
  let times : Array[Double] = []
  let variances : Array[Double] = []
  let spot_vols : Array[Double] = []
  let spot = self.process.state_variable().get().value()
  let mut expected_average = 0.0
  for date in arguments.fixing_dates {
    let dividend_discount = self.process.dividend_yield().get().discount(date)
    let forward = spot * dividend_discount / risk_free.discount(date)
    let vol = self.process.black_volatility().get()
    let time = @curvebase.TermStructure::time_from_reference(vol, date)
    let variance = vol.black_variance_time(time, effective_strike)
    forwards.push(forward)
    times.push(time)
    variances.push(variance)
    spot_vols.push((variance / time).sqrt())
    expected_average += forward
  }
  expected_average /= count

  let mut second_moment = 0.0
  for i in 0..<forwards.length() {
    second_moment += forwards[i] * forwards[i] * @math.exp(variances[i])
    for j in 0..<i {
      second_moment += 2.0 * forwards[i] * forwards[j] * @math.exp(variances[j])
    }
  }
  second_moment /= count * count

  guard times.last() is Some(last_time) else {
    @base.ql_fail(
      "at least one future fixing required for a positive effective strike",
    )
  }
  let sigma = (@math.ln(second_moment / (expected_average * expected_average)) /
  last_time).sqrt()
  let black = @formulas.BlackCalculator::new(
    option_type,
    effective_strike,
    expected_average,
    sigma * last_time.sqrt(),
    discount~,
  )
  results.instrument_results.set_values(value=black.value())
  results.greeks.set_delta(Some(black.delta(spot)))
  results.greeks.set_gamma(Some(black.gamma(spot)))
  additional["forward"] = @valuation.Real(expected_average)
  additional["exp_A_2"] = @valuation.Real(second_moment)
  additional["tte"] = @valuation.Real(last_time)
  additional["sigma"] = @valuation.Real(sigma)
  additional["times"] = @valuation.Vector(times)
  additional["spotVols"] = @valuation.Vector(spot_vols)
  additional["forwards"] = @valuation.Vector(forwards)
}
