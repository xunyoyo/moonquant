// Ported from QuantLib v1.44 ql/pricingengines/asian/choiasianengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/choiasianengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Klaus Spanderen

///|
/// Prices European arithmetic average-price options with Choi's basket method.
pub struct ChoiAsianEngine {
  priv engine : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv lambda : Double
  priv max_integration_steps : Int32
}

///|
pub fn ChoiAsianEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  lambda~ : Double = 15.0,
  max_nr_integration_steps~ : Int32 = 4194304,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.DiscreteAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, lambda, max_integration_steps: max_nr_integration_steps, }
}

///|
pub impl @observe.Observable for ChoiAsianEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for ChoiAsianEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for ChoiAsianEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DiscreteAveragingAsianOptionEngine for ChoiAsianEngine with fn core(
  self,
) {
  self.engine
}

///|
pub fn ChoiAsianEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  @base.ql_require(
    arguments.average_type == Some(@instruments.Arithmetic),
    "must be Average::Type Arithmetic",
  )
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not a European Option",
  )
  guard arguments.payoff is Some(striked_payoff) &&
    @instruments.as_plain_vanilla_payoff(striked_payoff) is Some(payoff) else {
    @base.ql_fail("non plain vanilla payoff given")
  }

  let fixing_dates = arguments.fixing_dates.copy()
  fixing_dates.sort()
  let mut past_fixings = asian_past_fixings(arguments.past_fixings)
  let mut running_accumulator = asian_accumulator(arguments.running_accumulator)
  let expiry = exercise.last_date()
  let risk_free = self.process.risk_free_rate()
  if fixing_dates.length() > 0 &&
    @processes.StochasticProcess1D::time(self.process, fixing_dates[0]) == 0.0 {
    // The spot supplies the fixing at time zero.
    ignore(fixing_dates.remove(0))
    past_fixings += 1
    running_accumulator += @processes.StochasticProcess1D::x0(self.process)
  }

  let future_fixings = fixing_dates.length()
  if future_fixings == 0 {
    @base.ql_require(past_fixings > 0, "no past fixings given")
    results.instrument_results.set_values(
      value=@valuation.Payoff::evaluate(
          payoff,
          running_accumulator / past_fixings.to_double(),
        ) *
        risk_free.get().discount(expiry),
    )
    return
  }

  let last_fixing = fixing_dates[future_fixings - 1]
  @base.ql_require(
    last_fixing <= expiry,
    "last fixing date must be before exercise date",
  )
  @base.ql_require(
    @processes.StochasticProcess1D::time(self.process, fixing_dates[0]) >= 0.0,
    "first fixing date is in the past",
  )
  for i in 1..<future_fixings {
    @base.ql_require(
      fixing_dates[i - 1] != fixing_dates[i],
      "two fixing dates are the same",
    )
  }

  let fixing_count = (past_fixings + future_fixings).to_double()
  let accrued_average = if past_fixings != 0 {
    running_accumulator / fixing_count
  } else {
    0.0
  }
  let original_strike = @instruments.StrikedTypePayoff::strike(payoff)
  let strike = original_strike - accrued_average
  @base.ql_require(strike >= 0.0, "effective strike should to be positive")
  let option_type = @instruments.TypePayoff::option_type(payoff)

  let dividend = self.process.dividend_yield().get()
  let vol = self.process.black_volatility().get()
  let vol_reference_date = @curvebase.TermStructure::reference_date(vol)
  let vol_day_counter = @curvebase.TermStructure::day_counter(vol)
  if future_fixings > 1 {
    let fixing_times : Array[Double] = []
    let variances : Array[Double] = []
    for fixing_date in fixing_dates {
      fixing_times.push(
        vol_day_counter.year_fraction(vol_reference_date, fixing_date),
      )
      variances.push(vol.black_variance(fixing_date, strike))
    }
    let correlation = @linear_algebra.Matrix::new(
      future_fixings, future_fixings,
    )
    for i in 0..<future_fixings {
      for j in i..<future_fixings {
        let rho = variances[i] / (variances[i] * variances[j]).sqrt()
        correlation.set((i, j), rho)
        correlation.set((j, i), rho)
      }
    }

    let discount_curve = risk_free.get()
    let zero_curve = @yield.FlatForward::with_rate(
      @curvebase.TermStructure::reference_date(discount_curve),
      0.0,
      @curvebase.TermStructure::day_counter(discount_curve),
    )
    let zero_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
        curve : &@yield.YieldTermStructure,
      ) {
        @observe.Observable::node(curve)
      },
    )
    zero_handle.link_to(Some(zero_curve))
    let processes : Array[@equity.GeneralizedBlackScholesProcess] = []
    for i in 0..<future_fixings {
      let date = fixing_dates[i]
      let sigma = vol.black_vol(date, original_strike) *
        (fixing_times[i] / fixing_times[future_fixings - 1]).sqrt()
      let quote_handle = @quotes.make_quote_handle(
        @processes.StochasticProcess1D::x0(self.process) *
        dividend.discount(date) /
        discount_curve.discount(date),
      )
      let vol_curve = @equityfx.BlackConstantVol::with_reference_date_quote(
        vol_reference_date,
        @curvebase.TermStructure::calendar(vol),
        @quotes.make_quote_handle(sigma),
        vol_day_counter,
      )
      let vol_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(fn(
          curve : &@equityfx.BlackVolTermStructure,
        ) {
          @observe.Observable::node(curve)
        },
      )
      vol_handle.link_to(Some(vol_curve))
      processes.push(
        @equity.GeneralizedBlackScholesProcess::new(
          quote_handle, zero_handle, zero_handle, vol_handle,
        ),
      )
    }
    let basket_payoff : &@options.BasketPayoff = @options.AverageBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(option_type, strike),
      @linear_algebra.QlArray::new(future_fixings, fill=1.0 / fixing_count),
    )
    let basket_option = @options.BasketOption::new(
      basket_payoff,
      @valuation.EuropeanExercise::new(last_fixing),
    )
    basket_option.set_pricing_engine(
      @basket.ChoiBasketEngine::new(
        processes,
        correlation,
        lambda=self.lambda,
        max_nr_integration_steps=self.max_integration_steps,
      ),
    )
    results.instrument_results.set_values(
      value=@valuation.Instrument::npv(basket_option) *
        discount_curve.discount(expiry),
    )
  } else {
    let forward = @processes.StochasticProcess1D::x0(self.process) /
      fixing_count *
      dividend.discount(last_fixing) /
      risk_free.get().discount(last_fixing)
    results.instrument_results.set_values(
      value=@formulas.black_formula(
        option_type,
        strike,
        forward,
        vol.black_variance(last_fixing, strike).sqrt(),
        discount=risk_free.get().discount(expiry),
      ),
    )
  }
}
