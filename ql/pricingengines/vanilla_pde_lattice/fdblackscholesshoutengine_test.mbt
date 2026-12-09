///|
fn fd_engine_test_process(
  today : @time.Date,
  spot : @quotes.SimpleQuote,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let dividends : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.0, day_counter,
  )
  let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.05, day_counter,
  )
  let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    0.2,
    day_counter,
  )
  let dividend_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  dividend_handle.link_to(Some(dividends))
  let risk_free_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  risk_free_handle.link_to(Some(risk_free))
  let volatility_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  volatility_handle.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_handle,
    risk_free_handle,
    volatility_handle,
  )
}

///|
test "shout engine prices a European call and updates after a spot quote change" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(365)
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let process = fd_engine_test_process(today, spot)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let option = @options.VanillaOption::new(payoff, exercise)
    let engine = @vanilla_pde_lattice.FdBlackScholesShoutEngine::new(process)
    option.set_pricing_engine(engine)
    let value = @valuation.Instrument::npv(option)
    @testkit.assert_golden(value, 10.4506, atol=0.03, rtol=0.0)
    @testkit.assert_golden(option.option.delta(), 0.6368, atol=0.01, rtol=0.0)
    @testkit.assert_golden(option.option.gamma(), 0.01876, atol=0.003, rtol=0.0)
    @testkit.assert_golden(option.option.theta(), -6.414, atol=0.1, rtol=0.0)
    spot.set_value(105.0)
    assert_true(@valuation.Instrument::npv(option) > value)
  })
}

///|
test "shout engine keeps the dividend schedule and omits theta at a time-zero dividend" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = fd_engine_test_process(
      today,
      @quotes.SimpleQuote::new(Some(100.0)),
    )
    let dividends : @instruments.DividendSchedule = [
      @core.FixedDividend::new(5.0, today),
    ]
    let engine = @vanilla_pde_lattice.FdBlackScholesShoutEngine::with_dividends(
      process, dividends,
    )
    dividends.clear()
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let option = @options.VanillaOption::new(
      payoff,
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      7.5109,
      atol=0.03,
      rtol=0.0,
    )
    let results = @instruments.OneAssetOptionEngine::core(engine).get_results()
    assert_eq(results.greeks.theta, None)
  })
}
