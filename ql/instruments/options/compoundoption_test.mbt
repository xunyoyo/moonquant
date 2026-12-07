///|
test "compound arguments retain the daughter payoff strike and direction" {
  let date = @time.Date::new(2026, 9, 15)
  let option = @options.CompoundOption::new(
    @instruments.PlainVanillaPayoff::new(@valuation.Call, 10.0),
    @valuation.EuropeanExercise::new(date),
    @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0),
    @valuation.EuropeanExercise::new(date.add_days(10)),
  )
  let arguments = @options.CompoundOptionArguments::new()
  option.setup_arguments(arguments)
  @valuation.PricingEngineArguments::validate(arguments)
  let daughter = arguments.daughter_payoff.unwrap()
  assert_eq(@instruments.StrikedTypePayoff::strike(daughter), 100.0)
  assert_true(@instruments.TypePayoff::option_type(daughter) == @valuation.Put)
}
