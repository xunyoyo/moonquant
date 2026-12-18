///|
test "Pearson spread engine prices a European call" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 3, 1)
    let expiry = today.add_period(@time.Period::new(12, @time.Months))
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    rate.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)))
    let process1 = basket_process_with_dividend(today, 100.0, 0.05, 0.25, rate)
    let process2 = basket_process_with_dividend(today, 110.0, 0.05, 0.35, rate)
    let engine = @basket.PearsonSpreadEngine::new(process1, process2, 0.75)
    let call = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 5.0),
      ),
      @valuation.EuropeanExercise::new(expiry),
    )
    call.set_pricing_engine(engine)
    let call_value = @valuation.Instrument::npv(call)
    let put = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 5.0),
      ),
      @valuation.EuropeanExercise::new(expiry),
    )
    put.set_pricing_engine(engine)
    let put_value = @valuation.Instrument::npv(put)
    let discount = @yield.YieldTermStructure::discount(rate.get(), expiry)
    let forward = (call_value - put_value) / discount
    assert_true((forward - (100.0 - 110.0 - 5.0)).abs() <= 1.0e-10)

    let exchange = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      ),
      @valuation.EuropeanExercise::new(expiry),
    )
    exchange.set_pricing_engine(engine)
    let pearson_exchange = @valuation.Instrument::npv(exchange)
    exchange.set_pricing_engine(
      @basket.BjerksundStenslandSpreadEngine::new(process1, process2, 0.75),
    )
    let bjerksund_stensland_exchange = @valuation.Instrument::npv(exchange)
    assert_true(
      (pearson_exchange - bjerksund_stensland_exchange).abs() <= 1.0e-6,
    )
  })
}
