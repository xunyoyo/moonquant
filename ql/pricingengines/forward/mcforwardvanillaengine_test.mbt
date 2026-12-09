///|
fn mc_forward_test_process(
  today : @time.Date,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  let dividends : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividends.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
  )
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  volatility.link_to(
    Some(@equityfx.BlackConstantVol::new(today, calendar, 0.2, day_counter)),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    dividends,
    risk_free,
    volatility,
  )
}

///|
test "MC forward vanilla exposes the fixed-sample error estimate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = mc_forward_test_process(today)
    let engine = MCForwardVanillaEngine::new(
      process,
      8,
      @base.null(),
      false,
      false,
      128,
      @base.null(),
      @base.null(),
      42UL,
    )
    let option = @options.ForwardVanillaOption::new(
      1.0,
      today,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(engine)
    let estimate = @valuation.Instrument::error_estimate(option)
    assert_true(estimate > 0.0)
  })
}
