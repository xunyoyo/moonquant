///|
struct VanillaExpiryTestEngine {
  core : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
impl @observe.Observable for VanillaExpiryTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for VanillaExpiryTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for VanillaExpiryTestEngine with fn calculate(
  self,
) {
  let results = self.core.get_results()
  results.instrument_results.set_values(value=5.0)
  results.greeks.set_delta(Some(0.6))
}

///|
impl @instruments.OneAssetOptionEngine for VanillaExpiryTestEngine with fn core(
  self,
) {
  self.core
}

///|
impl @valuation.AbstractPricingEngine for VanillaExpiryTestEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
test "vanilla NPV clears cached Greeks after expiry" {
  @observe.with_saved_settings(fn() raise {
    let expiry = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(expiry.sub_days(1)))
    let option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    let engine : VanillaExpiryTestEngine = {
      core: @valuation.GenericEngine::new(
        @valuation.OptionArguments::new(),
        @instruments.OneAssetOptionResults::new(),
      ),
    }
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 5.0)
    assert_eq(option.option.delta(), 0.6)
    @observe.Settings::set(evaluation_date=Some(expiry.add_days(1)))
    assert_eq(@valuation.Instrument::npv(option), 0.0)
    assert_eq(option.option.delta(), 0.0)
  })
}
