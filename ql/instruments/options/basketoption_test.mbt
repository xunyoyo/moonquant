///|
struct BasketTestEngine {
  core : @valuation.GenericEngine[
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  prices : @linear_algebra.QlArray
}

///|
impl @observe.Observable for BasketTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for BasketTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for BasketTestEngine with fn calculate(
  self,
) raise {
  let payoff = self.core.get_arguments().payoff.unwrap()
  let value = @options.BasketPayoff::evaluate_basket(payoff, self.prices)
  let results = self.core.get_results()
  results.instrument_results.set_values(value~)
  results.greeks.set_delta(Some(1.0))
}

///|
impl @options.BasketOptionEngine for BasketTestEngine with fn core(self) {
  self.core
}

///|
test "basket NPV passes a vector payoff to a reusable engine and clears expired Greeks" {
  @observe.with_saved_settings(fn() raise {
    let expiry = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(expiry.sub_days(1)))
    let engine = {
      core: @valuation.GenericEngine::new(
        @options.BasketOptionArguments::new(),
        @instruments.MultiAssetOptionResults::new(),
      ),
      prices: @linear_algebra.QlArray::from_buffer([110.0, 100.0]),
    }
    for strike in [5.0, 8.0] {
      let option = @options.BasketOption::new(
        @options.SpreadBasketPayoff::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Call, strike),
        ),
        @valuation.EuropeanExercise::new(expiry),
      )
      option.set_pricing_engine(engine)
      assert_eq(@valuation.Instrument::npv(option), 10.0 - strike)
      assert_eq(option.option.delta(), 1.0)
      @observe.Settings::set(evaluation_date=Some(expiry.add_days(1)))
      assert_eq(@valuation.Instrument::npv(option), 0.0)
      assert_eq(option.option.delta(), 0.0)
      @observe.Settings::set(evaluation_date=Some(expiry.sub_days(1)))
    }
  })
}
