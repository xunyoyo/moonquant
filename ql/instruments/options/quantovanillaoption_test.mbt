///|
priv struct QuantoTestEngine {
  core : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @options.QuantoOptionResults[@instruments.OneAssetOptionResults],
  ]
  mut exchange_rate : Double
}

///|
impl @observe.Observable for QuantoTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for QuantoTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for QuantoTestEngine with fn calculate(
  self,
) {
  let results = self.core.get_results()
  results.base_results.instrument_results.set_values(value=self.exchange_rate)
  results.qvega = Some(self.exchange_rate)
  results.qrho = Some(2.0 * self.exchange_rate)
  results.qlambda = Some(3.0 * self.exchange_rate)
}

///|
impl @options.QuantoVanillaOptionEngine for QuantoTestEngine with fn core(self) {
  self.core
}

///|
test "Quanto Greeks calculate on first access, refresh and become zero at expiry" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    let expiry = today.add_days(1)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let option = @options.QuantoVanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    let engine : QuantoTestEngine = {
      core: @valuation.GenericEngine::new(
        @valuation.OptionArguments::new(),
        @options.QuantoOptionResults::new(
          @instruments.OneAssetOptionResults::new(),
        ),
      ),
      exchange_rate: 1.0,
    }
    option.set_pricing_engine(engine)
    assert_eq(option.qvega(), 1.0)
    assert_eq(option.qrho(), 2.0)
    assert_eq(option.qlambda(), 3.0)
    engine.exchange_rate = 2.0
    engine.core.update()
    assert_eq(option.qrho(), 4.0)
    assert_eq(@valuation.Instrument::npv(option), 2.0)
    @observe.Settings::set(evaluation_date=Some(expiry))
    assert_eq(option.qlambda(), 0.0)
    assert_eq(option.qvega(), 0.0)
    assert_eq(option.qrho(), 0.0)
  })
}

///|
test "generic Quanto results reset their base result and all sensitivities" {
  let base = @valuation.InstrumentResults::new(value=42.0)
  let results = @options.QuantoOptionResults::new(base)
  assert_eq(base.value, None)
  base.set_values(value=1.0)
  results.qvega = Some(1.0)
  results.qrho = Some(2.0)
  results.qlambda = Some(3.0)
  @valuation.PricingEngineResults::reset(results)
  assert_eq(
    @valuation.InstrumentEngineResults::instrument_results(results).value,
    None,
  )
  assert_eq(results.qvega, None)
  assert_eq(results.qrho, None)
  assert_eq(results.qlambda, None)
}
