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

///|
test "discrete Asian argument assignment copies fields and preserves fixing order" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let fixing_dates = [today.add_days(7), today.add_days(2), today.add_days(4)]
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 110.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(10))
    let option = @options.DiscreteAveragingAsianOption::new_with_past_fixings(
      @instruments.Geometric,
      [today.sub_days(1), ..fixing_dates],
      payoff,
      exercise,
      all_past_fixings=[98.0],
    )
    let source = @options.DiscreteAveragingAsianOptionArguments::new()
    option.setup_arguments(source)
    let destination = @options.DiscreteAveragingAsianOptionArguments::new()
    destination.assign_from(source)
    assert_true(destination.average_type == source.average_type)
    assert_eq(destination.running_accumulator, source.running_accumulator)
    assert_eq(destination.past_fixings, source.past_fixings)
    assert_eq(destination.fixing_dates, fixing_dates)
    assert_eq(destination.fixing_dates, source.fixing_dates)
    let source_payoff = source.payoff.unwrap()
    let copied_payoff = destination.payoff.unwrap()
    assert_eq(copied_payoff.strike(), source_payoff.strike())
    assert_true(
      @instruments.TypePayoff::option_type(copied_payoff) ==
      @instruments.TypePayoff::option_type(source_payoff),
    )
    let copied_exercise = destination.exercise.unwrap()
    let source_exercise = source.exercise.unwrap()
    assert_true(copied_exercise.type_() == source_exercise.type_())
    assert_eq(copied_exercise.last_date(), source_exercise.last_date())
    source.fixing_dates[0] = today.add_days(8)
    source.fixing_dates.push(today.add_days(9))
    assert_eq(destination.fixing_dates, fixing_dates)
  })
}
