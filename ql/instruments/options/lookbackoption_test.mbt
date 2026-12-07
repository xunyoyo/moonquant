///|
priv struct PartialFloatingLookbackTestEngine {
  core : @valuation.GenericEngine[
    @options.ContinuousPartialFloatingLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
impl @observe.Observable for PartialFloatingLookbackTestEngine with fn node(
  self,
) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for PartialFloatingLookbackTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for PartialFloatingLookbackTestEngine with fn calculate(
  self,
) raise {
  let arguments = self.core.get_arguments()
  assert_eq(arguments.lambda, Some(1.0))
  assert_eq(arguments.minmax, Some(80.0))
  self.core.get_results().instrument_results.set_values(value=8.0)
}

///|
impl @options.ContinuousPartialFloatingLookbackOptionEngine for PartialFloatingLookbackTestEngine with fn core(
  self,
) {
  self.core
}

///|
test "partial floating lookback binds its engine and accepts a period ending at expiry" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    let expiry = today.add_days(1)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : &@instruments.TypePayoff = @instruments.FloatingTypePayoff::new(
      @valuation.Call,
    )
    let full_option = @options.ContinuousFloatingLookbackOption::new(
      80.0,
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    let exercise = @valuation.OptionInstrument::exercise(full_option)
    let full_arguments = @options.ContinuousFloatingLookbackOptionArguments::new()
    full_arguments.payoff = Some(
      @valuation.OptionInstrument::payoff(full_option),
    )
    full_arguments.exercise = Some(exercise)
    full_arguments.minmax = Some(80.0)
    @valuation.PricingEngineArguments::validate(full_arguments)
    full_option.setup_arguments(full_arguments)
    @valuation.PricingEngineArguments::validate(full_arguments)
    let option = @options.ContinuousPartialFloatingLookbackOption::new(
      80.0, 1.0, expiry, payoff, exercise,
    )
    let engine : PartialFloatingLookbackTestEngine = {
      core: @valuation.GenericEngine::new(
        @options.ContinuousPartialFloatingLookbackOptionArguments::new(),
        @instruments.OneAssetOptionResults::new(),
      ),
    }
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 8.0)
    assert_eq(engine.core.get_arguments().lookback_period_end, Some(expiry))

    let arguments = engine.core.get_arguments()
    arguments.lambda = Some(0.5)
    let invalid = Ok(@valuation.PricingEngineArguments::validate(arguments)) catch {
      error => Err(error)
    }
    guard invalid
      is Err(
        @base.QlError::Requirement(
          "lambda should be greater than or equal to 1 for calls",
        ),
      ) else {
      fail("expected the call lambda bound")
    }
  })
}

///|
test "partial lookback arguments accept direct assignment of parent trait objects" {
  let expiry = @time.Date::new(2026, 9, 16)
  let european : &@valuation.Exercise = @valuation.EuropeanExercise::new(expiry)
  let floating_put : &@instruments.TypePayoff = @instruments.FloatingTypePayoff::new(
    @valuation.Put,
  )
  let fixed_payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
    @valuation.Put,
    100.0,
  )
  let floating = @options.ContinuousPartialFloatingLookbackOptionArguments::new()
  let full_floating = @options.ContinuousFloatingLookbackOption::new(
    80.0, floating_put, european,
  )
  let erased_put = @valuation.OptionInstrument::payoff(full_floating)
  assert_true(
    @valuation.Payoff::floating_option_type(erased_put) is Some(@valuation.Put),
  )
  floating.payoff = Some(erased_put)
  floating.exercise = Some(european)
  floating.minmax = Some(80.0)
  floating.lambda = Some(1.0)
  floating.lookback_period_end = Some(expiry)
  @valuation.PricingEngineArguments::validate(floating)

  let full_fixed = @options.ContinuousFixedLookbackOption::new(
    80.0, fixed_payoff, european,
  )
  let payoff_from_option = @valuation.OptionInstrument::payoff(full_fixed)
  assert_true(
    @valuation.Payoff::floating_option_type(payoff_from_option) is None,
  )
  let exercise_from_option = @valuation.OptionInstrument::exercise(full_fixed)
  let full_fixed_args = @options.ContinuousFixedLookbackOptionArguments::new()
  full_fixed_args.payoff = Some(payoff_from_option)
  full_fixed_args.exercise = Some(exercise_from_option)
  full_fixed_args.minmax = Some(80.0)
  @valuation.PricingEngineArguments::validate(full_fixed_args)
  full_fixed.setup_arguments(full_fixed_args)
  @valuation.PricingEngineArguments::validate(full_fixed_args)

  let fixed = @options.ContinuousPartialFixedLookbackOptionArguments::new()
  fixed.payoff = Some(payoff_from_option)
  fixed.exercise = Some(exercise_from_option)
  fixed.minmax = Some(0.0)
  fixed.lookback_period_start = Some(expiry)
  @valuation.PricingEngineArguments::validate(fixed)

  let partial_fixed = @options.ContinuousPartialFixedLookbackOption::new(
    expiry, fixed_payoff, exercise_from_option,
  )
  let fixed_from_option = @options.ContinuousPartialFixedLookbackOptionArguments::new()
  partial_fixed.setup_arguments(fixed_from_option)
  @valuation.PricingEngineArguments::validate(fixed_from_option)
  assert_eq(fixed_from_option.minmax, Some(0.0))
  assert_eq(fixed_from_option.lookback_period_start, Some(expiry))

  fixed.lookback_period_start = Some(expiry.add_days(1))
  let invalid_start = Ok(@valuation.PricingEngineArguments::validate(fixed)) catch {
    error => Err(error)
  }
  guard invalid_start
    is Err(
      @base.QlError::Requirement(
        "lookback start date must be earlier than exercise date",
      ),
    ) else {
    fail("expected the start date bound")
  }

  floating.lambda = Some(1.1)
  let invalid_lambda = Ok(@valuation.PricingEngineArguments::validate(floating)) catch {
    error => Err(error)
  }
  guard invalid_lambda
    is Err(
      @base.QlError::Requirement(
        "lambda should be smaller than or equal to 1 for puts",
      ),
    ) else {
    fail("expected the put lambda bound")
  }
  floating.lambda = Some(1.0)
  let plain_payoff : &@instruments.TypePayoff = @instruments.PlainVanillaPayoff::new(
    @valuation.Put,
    100.0,
  )
  floating.payoff = Some(plain_payoff)
  let invalid_payoff = Ok(@valuation.PricingEngineArguments::validate(floating)) catch {
    error => Err(error)
  }
  guard invalid_payoff
    is Err(@base.QlError::Requirement("floating strike payoff required")) else {
    fail("expected the floating-strike payoff requirement")
  }

  let american : &@valuation.Exercise = @valuation.AmericanExercise::from_latest(
    expiry,
  )
  fixed.exercise = Some(american)
  fixed.lookback_period_start = Some(expiry)
  let invalid_exercise = Ok(@valuation.PricingEngineArguments::validate(fixed)) catch {
    error => Err(error)
  }
  guard invalid_exercise
    is Err(@base.QlError::Requirement("European exercise required")) else {
    fail("expected the European exercise requirement")
  }
}

///|
priv struct RenamedFloatingPayoff {
  underlying : @instruments.FloatingTypePayoff
}

///|
impl @valuation.Payoff for RenamedFloatingPayoff with fn name(_) {
  "Renamed floating payoff"
}

///|
impl @valuation.Payoff for RenamedFloatingPayoff with fn description(self) {
  @valuation.Payoff::description(self.underlying)
}

///|
impl @valuation.Payoff for RenamedFloatingPayoff with fn evaluate(self, price) raise {
  @valuation.Payoff::evaluate(self.underlying, price)
}

///|
impl @valuation.Payoff for RenamedFloatingPayoff with fn floating_option_type(
  self,
) {
  @valuation.Payoff::floating_option_type(self.underlying)
}

///|
impl @instruments.TypePayoff for RenamedFloatingPayoff with fn type_payoff_base(
  self,
) {
  @instruments.TypePayoff::type_payoff_base(self.underlying)
}

///|
test "renamed floating call validates through erased arguments and a bound engine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 15)
    let expiry = today.add_days(1)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : RenamedFloatingPayoff = {
      underlying: @instruments.FloatingTypePayoff::new(@valuation.Call),
    }
    let option = @options.ContinuousPartialFloatingLookbackOption::new(
      80.0,
      1.0,
      expiry,
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    let erased_call = @valuation.OptionInstrument::payoff(option)
    assert_eq(@valuation.Payoff::name(erased_call), "Renamed floating payoff")
    assert_true(
      @valuation.Payoff::floating_option_type(erased_call)
      is Some(@valuation.Call),
    )
    let arguments = @options.ContinuousPartialFloatingLookbackOptionArguments::new()
    arguments.payoff = Some(erased_call)
    arguments.exercise = Some(@valuation.OptionInstrument::exercise(option))
    arguments.minmax = Some(80.0)
    arguments.lambda = Some(1.0)
    arguments.lookback_period_end = Some(expiry)
    @valuation.PricingEngineArguments::validate(arguments)
    let engine : PartialFloatingLookbackTestEngine = {
      core: @valuation.GenericEngine::new(
        @options.ContinuousPartialFloatingLookbackOptionArguments::new(),
        @instruments.OneAssetOptionResults::new(),
      ),
    }
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 8.0)
  })
}
