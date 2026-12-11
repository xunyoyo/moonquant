// Ported from QuantLib v1.44 test-suite/cdsoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 StatPro Italia srl

///|
test "CDS option results reset the option result and risky annuity" {
  let results = CdsOptionResults::new()
  results.instrument_results.set_values(value=12.5)
  results.risky_annuity = Some(3.75)
  results.reset()
  assert_true(results.instrument_results.value is None)
  assert_true(results.risky_annuity is None)
}

///|
test "CDS option arguments validation rejects missing CDS inputs" {
  let arguments = CdsOptionArguments::new()
  let result : Result[Unit, @base.QlError] = Ok(arguments.validate()) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement("side not set")))
}

///|
priv struct ExpiryTestEngine {
  core : @valuation.GenericEngine[
    @credit.CdsOptionArguments,
    @credit.CdsOptionResults,
  ]
}

///|
impl @observe.Observable for ExpiryTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @credit.CdsOptionEngine for ExpiryTestEngine with fn core(self) {
  self.core
}

///|
impl @valuation.AbstractPricingEngine for ExpiryTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for ExpiryTestEngine with fn calculate(
  self,
) raise {
  let results = self.core.get_results()
  results.instrument_results = @valuation.InstrumentResults::new(
    value=12.5,
    error_estimate=0.25,
    valuation_date=@time.Date::new(2025, 1, 2),
    additional_results={ "test result": @valuation.Real(1.0) },
  )
  results.risky_annuity = Some(3.75)
}

///|
test "CDS option expiry clears cached results on every valuation entry point" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 2)
    let exercise_date = @time.Date::new(2025, 4, 2)
    let next_day = exercise_date.add_days(1)
    let schedule = @schedules.Schedule::from_dates(
      [exercise_date, @time.Date::new(2025, 7, 2)],
      calendar=@time.Calendar::new(
        implementation=Some(@time.NullCalendar::new()),
      ),
    )
    let swap = @instruments_credit.CreditDefaultSwap::new(
      @base.Buyer,
      100.0,
      0.01,
      schedule,
      @time.Unadjusted,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let exercise = @valuation.EuropeanExercise::new(exercise_date)
    let first_queries : Array[
      (@credit.CdsOption, &@valuation.Instrument) -> Unit raise,
    ] = [
      (_, instrument) => instrument.calculate(),
      (_, instrument) => assert_eq(instrument.npv(), 0.0),
      (_, instrument) => assert_eq(instrument.error_estimate(), 0.0),
      (_, instrument) => {
        let result = Ok(instrument.valuation_date()) catch {
          error => Err(error)
        }
        assert_true(
          result
          is Err(@base.QlError::Requirement("valuation date not provided")),
        )
      },
      (_, instrument) => {
        let result = Ok(instrument.result("test result")) catch {
          error => Err(error)
        }
        assert_true(
          result is Err(@base.QlError::Requirement("test result not provided")),
        )
      },
      (_, instrument) => assert_true(instrument.additional_results().is_empty()),
      (_, instrument) => instrument.recalculate(),
      (option, _) => assert_eq(option.riskyAnnuity(), 0.0),
      (option, _) => {
        let term_structure = @observe.Handle::new(fn(
          curve : &@yield.YieldTermStructure,
        ) {
          @observe.Observable::node(curve)
        })
        let probability = @observe.Handle::new(fn(
          curve : &@credit_ts.DefaultProbabilityTermStructure,
        ) {
          @observe.Observable::node(curve)
        })
        let result = Ok(
          option.impliedVolatility(0.0, term_structure, probability, 0.4),
        ) catch {
          error => Err(error)
        }
        assert_true(
          result is Err(@base.QlError::Requirement("instrument expired")),
        )
      },
    ]
    for query in first_queries {
      @observe.Settings::set(evaluation_date=Some(today))
      let option = @credit.CdsOption::new(swap, exercise)
      let engine = ExpiryTestEngine::{
        core: @valuation.GenericEngine::new(
          @credit.CdsOptionArguments::new(),
          @credit.CdsOptionResults::new(),
        ),
      }
      option.set_pricing_engine(engine)
      let instrument : &@valuation.Instrument = option
      assert_eq(instrument.npv(), 12.5)
      assert_eq(instrument.error_estimate(), 0.25)
      assert_true(instrument.valuation_date() == today)
      assert_false(instrument.additional_results().is_empty())
      assert_eq(option.riskyAnnuity(), 3.75)

      @observe.Settings::set(evaluation_date=Some(next_day))
      assert_true(option.isExpired())
      query(option, instrument)
      assert_eq(instrument.npv(), 0.0)
      assert_eq(instrument.error_estimate(), 0.0)
      assert_true(instrument.additional_results().is_empty())
      assert_eq(option.riskyAnnuity(), 0.0)
    }
  })
}

///|
test "cdsoption.cpp::testCached" {
  @observe.with_saved_settings(fn() raise {
    let cached_today = @time.Date::new(2007, 12, 10)
    @observe.Settings::set(evaluation_date=Some(cached_today))

    let calendar : @time.Calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let convention = @time.ModifiedFollowing
    let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      cached_today, 0.02, day_counter,
    )
    let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    risk_free_handle.link_to(Some(risk_free))

    let expiry = calendar.advance(cached_today, 9, @time.Months)
    let start_date = calendar.advance(expiry, 1, @time.Months)
    let maturity = calendar.advance(start_date, 7, @time.Years)
    let schedule = @schedules.Schedule::new(
      start_date,
      maturity,
      @time.Period::new(3, @time.Months),
      calendar,
      convention,
      convention,
      @time.Forward,
      false,
    )

    let hazard_rate : @quotes.QuoteHandleInput = @quotes.Value(0.001)
    let default_probability : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_settlement_days(
      0, calendar, hazard_rate, day_counter,
    )
    let probability_handle : @observe.Handle[
      &@credit_ts.DefaultProbabilityTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    probability_handle.link_to(Some(default_probability))

    let notional = 1000000.0
    let recovery_rate = 0.4
    let swap_engine = @credit_engine.MidPointCdsEngine::new(
      probability_handle, recovery_rate, risk_free_handle,
    )
    let strike_swap = @instruments_credit.CreditDefaultSwap::new(
      @base.Seller,
      notional,
      0.001,
      schedule,
      convention,
      day_counter,
    )
    strike_swap.set_pricing_engine(swap_engine)
    let strike = strike_swap.fairSpread()

    let volatility : @quotes.QuoteHandleInput = @quotes.Value(0.20)
    let volatility_handle = @quotes.handle_from_variant(volatility)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let cached_value = 270.976348

    let seller_swap = @instruments_credit.CreditDefaultSwap::new(
      @base.Seller,
      notional,
      strike,
      schedule,
      convention,
      day_counter,
    )
    seller_swap.set_pricing_engine(swap_engine)
    let seller_option = @credit.CdsOption::new(seller_swap, exercise)
    let seller_option_engine = @credit.BlackCdsOptionEngine::new(
      probability_handle, recovery_rate, risk_free_handle, volatility_handle,
    )
    seller_option.set_pricing_engine(seller_option_engine)
    assert_true(
      (@valuation.Instrument::npv(seller_option) - cached_value).abs() <= 1.0e-5,
    )

    let buyer_swap = @instruments_credit.CreditDefaultSwap::new(
      @base.Buyer,
      notional,
      strike,
      schedule,
      convention,
      day_counter,
    )
    buyer_swap.set_pricing_engine(swap_engine)
    let buyer_option = @credit.CdsOption::new(buyer_swap, exercise)
    let buyer_option_engine = @credit.BlackCdsOptionEngine::new(
      probability_handle, recovery_rate, risk_free_handle, volatility_handle,
    )
    buyer_option.set_pricing_engine(buyer_option_engine)
    assert_true(
      (@valuation.Instrument::npv(buyer_option) - cached_value).abs() <= 1.0e-5,
    )
  })
}
