///|
priv struct MargrabeTestEngine {
  core : @valuation.GenericEngine[
    @options.MargrabeOptionArguments,
    @options.MargrabeOptionResults,
  ]
  mut spot : Double
}

///|
impl @observe.Observable for MargrabeTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for MargrabeTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for MargrabeTestEngine with fn calculate(
  self,
) raise {
  let arguments = self.core.get_arguments()
  assert_eq(arguments.quantity1, Some(2))
  assert_eq(arguments.quantity2, Some(3))
  let results = self.core.get_results()
  results.base_results.instrument_results.set_values(value=self.spot)
  results.delta1 = Some(self.spot)
  results.delta2 = Some(-self.spot)
  results.gamma1 = Some(2.0 * self.spot)
  results.gamma2 = Some(3.0 * self.spot)
}

///|
impl @options.MargrabeOptionEngine for MargrabeTestEngine with fn core(self) {
  self.core
}

///|
test "Margrabe Greeks calculate on first access and refresh after engine updates" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = @valuation.EuropeanExercise::new(today.add_days(1))
    let option = @options.MargrabeOption::new(2, 3, exercise)
    let engine : MargrabeTestEngine = {
      core: @valuation.GenericEngine::new(
        @options.MargrabeOptionArguments::new(),
        @options.MargrabeOptionResults::new(),
      ),
      spot: 1.0,
    }
    option.set_pricing_engine(engine)
    assert_eq(option.delta1(), 1.0)
    assert_eq(option.delta2(), -1.0)
    assert_eq(option.gamma1(), 2.0)
    assert_eq(option.gamma2(), 3.0)
    engine.spot = 4.0
    engine.core.update()
    assert_eq(option.gamma2(), 12.0)
    assert_eq(option.delta1(), 4.0)
    assert_eq(@valuation.Instrument::npv(option), 4.0)
  })
}
