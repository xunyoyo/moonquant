///|
struct QuantoTestEngine {
  engine : @valuation.GenericEngine[
    @barrieroption.QuantoDoubleBarrierOptionArguments,
    @barrieroption.QuantoDoubleBarrierOptionResults,
  ]
}

///|
impl @observe.Observable for QuantoTestEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
impl @valuation.AbstractPricingEngine for QuantoTestEngine with fn reset(self) {
  self.engine.reset()
}

///|
impl @valuation.AbstractPricingEngine for QuantoTestEngine with fn calculate(
  self,
) raise {
  assert_eq(self.engine.get_arguments().barrier_lo, Some(80.0))
  let results = self.engine.get_results()
  results.base_results.instrument_results.set_values(value=7.0)
  results.base_results.greeks.set_delta(Some(0.5))
  results.qvega = Some(1.0)
  results.qrho = Some(-2.0)
  results.qlambda = Some(3.0)
}

///|
impl @barrieroption.QuantoDoubleBarrierOptionEngine for QuantoTestEngine with fn core(
  self,
) {
  self.engine
}

///|
test "quanto double barrier loads base and quanto results and clears them at expiry" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @barrieroption.QuantoDoubleBarrierOption::new(
      @instruments.KnockOut,
      80.0,
      120.0,
      0.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    let engine = {
      engine: @valuation.GenericEngine::new(
        @options.DoubleBarrierOptionArguments::new(),
        @options.QuantoOptionResults::new(
          @instruments.OneAssetOptionResults::new(),
        ),
      ),
    }
    option.set_pricing_engine(engine)
    assert_eq(option.qvega(), 1.0)
    assert_eq(option.qrho(), -2.0)
    assert_eq(option.qlambda(), 3.0)
    assert_eq(@valuation.Instrument::npv(option), 7.0)
    assert_eq(option.delta(), 0.5)
    @observe.Settings::set(evaluation_date=Some(expiry.add_days(1)))
    assert_eq(option.qvega(), 0.0)
    assert_eq(option.qrho(), 0.0)
    assert_eq(option.qlambda(), 0.0)
  })
}
