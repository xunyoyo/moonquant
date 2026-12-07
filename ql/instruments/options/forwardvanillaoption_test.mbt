///|
test "forward arguments retain the base contract and validate it first" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let barrier_arguments = @options.BarrierOptionArguments::new()
    let incomplete = @options.ForwardOptionArguments::new(barrier_arguments, fn(
      arguments,
    ) {
      arguments.exercise
    })
    let invalid_base = Ok(
      @valuation.PricingEngineArguments::validate(incomplete),
    ) catch {
      error => Err(error)
    }
    guard invalid_base is Err(@base.QlError::Requirement("no payoff given")) else {
      fail("expected base validation before forward validation")
    }
    let option = @options.BarrierOption::new(
      @instruments.DownOut,
      90.0,
      1.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(10)),
    )
    option.setup_arguments(barrier_arguments)
    let missing_moneyness = Ok(
      @valuation.PricingEngineArguments::validate(incomplete),
    ) catch {
      error => Err(error)
    }
    guard missing_moneyness
      is Err(@base.QlError::Failure("null moneyness given")) else {
      fail("expected forward validation after successful base validation")
    }
    let forward = @options.ForwardOptionArguments::new(
      barrier_arguments,
      fn(arguments) { arguments.exercise },
      moneyness=1.05,
      reset_date=today.add_days(1),
    )
    @valuation.PricingEngineArguments::validate(forward)
    assert_eq(forward.base_arguments.barrier, Some(90.0))
    assert_eq(forward.base_arguments.rebate, Some(1.0))
  })
}
