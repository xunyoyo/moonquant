// moonquant infrastructure, no QuantLib source. See M0005.

///|
test "American approximation engine publishes its one-asset type" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::anchor_evaluation_date()
    let today = @observe.Settings::current().evaluation_date().unwrap()
    let expiry = today.add_days(365)
    let spot = @quotes.make_quote_handle(100.0)
    let dividends_curve = @yield.FlatForward::new(
      today,
      @quotes.make_quote_handle(0.0),
    )
    let dividends : &@yield.YieldTermStructure = dividends_curve
    let risk_free_curve = @yield.FlatForward::new(
      today,
      @quotes.make_quote_handle(0.05),
    )
    let risk_free : &@yield.YieldTermStructure = risk_free_curve
    let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @curvebase.TermStructure::calendar(risk_free_curve),
      0.2,
      @curvebase.TermStructure::day_counter(risk_free_curve),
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
    let process = @equity.GeneralizedBlackScholesProcess::new(
      spot, dividend_handle, risk_free_handle, volatility_handle,
    )
    let engine = BjerksundStenslandApproximationEngine::new(process)
    let abstract_engine : &@valuation.AbstractPricingEngine = engine
    let restored = match
      @instruments.as_one_asset_option_engine(abstract_engine) {
      Some(engine) => engine
      None => abort("one-asset engine cast failed")
    }
    let payoff : &@valuation.Payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      100.0,
    )
    let exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
      today, expiry,
    )
    let original_option = @instruments.OneAssetOption::new(payoff, exercise)
    let restored_option = @instruments.OneAssetOption::new(payoff, exercise)
    @instruments.OneAssetOption::set_pricing_engine(original_option, engine)
    @instruments.OneAssetOption::set_pricing_engine(restored_option, restored)
    assert_eq(
      @valuation.Instrument::npv(original_option),
      @valuation.Instrument::npv(restored_option),
    )
  })
}
