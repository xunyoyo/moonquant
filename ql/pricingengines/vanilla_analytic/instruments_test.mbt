// Ported from QuantLib v1.44 test-suite/instruments.cpp.

///|
test "instruments.cpp::testObservable" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let first_quote = @quotes.SimpleQuote::new(Some(0.0))
    let handle = @quotes.quote_handle(first_quote)
    let stock = @instruments.Stock::new(handle)
    let stock_node = @observe.Observable::node(stock)
    assert_eq(@valuation.Instrument::npv(stock), 0.0)
    let initial = stock_node.verify()
    first_quote.set_value(3.14)
    assert_true(stock_node.verify() > initial)
    assert_eq(@valuation.Instrument::npv(stock), 3.14)
    let second_quote = @quotes.SimpleQuote::new(Some(0.0))
    let before_relink = stock_node.verify()
    handle.link_to(Some(second_quote))
    assert_true(stock_node.verify() > before_relink)
    assert_eq(@valuation.Instrument::npv(stock), 0.0)
    @valuation.Instrument::freeze(stock)
    assert_eq(@valuation.Instrument::npv(stock), 0.0)
    second_quote.set_value(2.71)
    assert_eq(@valuation.Instrument::npv(stock), 0.0)
    @valuation.Instrument::unfreeze(stock)
    assert_eq(@valuation.Instrument::npv(stock), 2.71)
  })
}

///|
test "instruments.cpp::testCompositeWhenShiftingDates" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let risk_free = @yield.FlatForward::with_rate(today, 0.01, day_counter)
    let dividends = @yield.FlatForward::with_rate(today, 0.0, day_counter)
    let volatility = @equityfx.BlackConstantVol::new(
      today, calendar, 0.1, day_counter,
    )
    let risk_free_handle = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    risk_free_handle.link_to(Some(risk_free))
    let dividend_handle = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    dividend_handle.link_to(Some(dividends))
    let volatility_handle = @observe.Handle::new(fn(
      curve : &@equityfx.BlackVolTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    volatility_handle.link_to(Some(volatility))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      dividend_handle,
      risk_free_handle,
      volatility_handle,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(30))
    let option = @options.VanillaOption::new(payoff, exercise)
    let engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    option.set_pricing_engine(engine)
    let option_ref : &@valuation.Instrument = option
    let composite = @instruments.CompositeInstrument::new()
    composite.add(option_ref)
    @observe.Settings::set(evaluation_date=Some(today.add_days(45)))
    assert_true(@valuation.Instrument::is_expired(composite))
    assert_eq(@valuation.Instrument::npv(composite), 0.0)
    @observe.Settings::set(evaluation_date=Some(today))
    assert_false(@valuation.Instrument::is_expired(composite))
    assert_true(@valuation.Instrument::npv(composite) != 0.0)
  })
}
