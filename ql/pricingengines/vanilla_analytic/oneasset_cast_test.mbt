// moonquant infrastructure, no QuantLib source. See M0005.

///|
fn cast_test_process() -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let today = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot = @quotes.make_quote_handle(100.0)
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
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividends))
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free))
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  volatility_handle.link_to(Some(volatility))
  @observe.Settings::set(evaluation_date=Some(today))
  @equity.GeneralizedBlackScholesProcess::new(
    spot, dividend_handle, risk_free_handle, volatility_handle,
  )
}

///|
test "analytic engines publish their one-asset type" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    let process = cast_test_process()
    let cev = AnalyticCEVEngine::new(
      100.0,
      0.2,
      0.5,
      process.risk_free_rate().get(),
    )
    let dividend = AnalyticDividendEuropeanEngine::new(process, [])
    let european = AnalyticEuropeanEngine::new(process)
    let integral = IntegralEngine::new(process)
    let engines : Array[
      (&@valuation.AbstractPricingEngine, &@instruments.OneAssetOptionEngine),
    ] = [
      (cev, cev),
      (dividend, dividend),
      (european, european),
      (integral, integral),
    ]
    let payoff : &@valuation.Payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      100.0,
    )
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    for (abstract_engine, original_engine) in engines {
      let restored = match
        @instruments.as_one_asset_option_engine(abstract_engine) {
        Some(engine) => engine
        None => abort("one-asset engine cast failed")
      }
      let original_option = @instruments.OneAssetOption::new(payoff, exercise)
      let restored_option = @instruments.OneAssetOption::new(payoff, exercise)
      @instruments.OneAssetOption::set_pricing_engine(
        original_option, original_engine,
      )
      @instruments.OneAssetOption::set_pricing_engine(restored_option, restored)
      assert_eq(
        @valuation.Instrument::npv(original_option),
        @valuation.Instrument::npv(restored_option),
      )
    }
  })
}
