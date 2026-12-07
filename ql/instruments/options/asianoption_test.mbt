///|
struct DiscreteAsianTestEngine {
  core : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  mut calculations : Int32
}

///|
impl @observe.Observable for DiscreteAsianTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for DiscreteAsianTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for DiscreteAsianTestEngine with fn calculate(
  self,
) {
  self.calculations += 1
  let arguments = self.core.get_arguments()
  let value = arguments.running_accumulator.unwrap()
  self.core.get_results().instrument_results.set_values(value~)
}

///|
impl @options.DiscreteAveragingAsianOptionEngine for DiscreteAsianTestEngine with fn core(
  self,
) {
  self.core
}

///|
test "discrete Asian NPV requires all historical prices before calculating" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(10))
    let option = @options.DiscreteAveragingAsianOption::new_with_past_fixings(
      @instruments.Arithmetic,
      [today.sub_days(2), today.sub_days(1), today],
      payoff,
      exercise,
      all_past_fixings=[98.0],
    )
    let engine = {
      core: @valuation.GenericEngine::new(
        @options.DiscreteAveragingAsianOptionArguments::new(),
        @instruments.OneAssetOptionResults::new(),
      ),
      calculations: 0,
    }
    option.set_pricing_engine(engine)
    let result = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    guard result is Err(@base.QlError::Failure(message)) else {
      fail("expected a missing historical fixing error")
    }
    assert_eq(
      message, "Not enough past fixings have been provided for the required historical fixing dates",
    )
    assert_eq(engine.calculations, 0)
    let earlier = today.sub_days(1)
    @observe.Settings::set(evaluation_date=Some(earlier))
    assert_eq(@valuation.Instrument::npv(option), 98.0)
    assert_eq(engine.calculations, 1)
    assert_eq(engine.core.get_arguments().past_fixings, Some(1))
    assert_eq(engine.core.get_arguments().fixing_dates.length(), 2)
    assert_true(engine.core.get_arguments().fixing_dates[0] == earlier)
  })
}
