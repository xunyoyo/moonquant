///|
fn check_validation_error(
  arguments : VarianceOptionArguments,
  message : String,
) -> Unit raise {
  let result = Ok(arguments.validate()) catch { error => Err(error) }
  guard result is Err(@base.Requirement(actual)) else {
    fail("expected a requirement error")
  }
  assert_eq(actual, message)
}

///|
test "variance option copies terms and validates them in source order" {
  let start = @time.Date::new(2025, 2, 1)
  let maturity = @time.Date::new(2025, 1, 1)
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 2.0)
  let option = VarianceOption::new(Some(payoff), 4.0, start, maturity)
  assert_true(option.start_date() == start)
  assert_true(option.maturity_date() == maturity)
  assert_eq(option.notional(), 4.0)
  guard option.payoff() is Some(stored_payoff) else { fail("missing payoff") }
  assert_eq(stored_payoff.evaluate(5.0), 3.0)

  let arguments = VarianceOptionArguments::new()
  check_validation_error(arguments, "no strike given")
  arguments.payoff = Some(payoff)
  check_validation_error(arguments, "no notional given")
  arguments.notional = -1.0
  check_validation_error(arguments, "negative or null notional given")
  arguments.notional = 0.0
  check_validation_error(arguments, "negative or null notional given")
  arguments.notional = 1.0
  check_validation_error(arguments, "null start date given")
  arguments.start_date = start
  check_validation_error(arguments, "null maturity date given")

  option.setup_arguments(arguments)
  arguments.validate()
  assert_eq(arguments.notional, 4.0)
  assert_true(arguments.start_date == start)
  assert_true(arguments.maturity_date == maturity)
  let no_payoff = VarianceOption::new(None, 4.0, start, maturity)
  no_payoff.setup_arguments(arguments)
  check_validation_error(arguments, "no strike given")
}

///|
struct TestVarianceOptionEngine {
  core : @valuation.GenericEngine[
    VarianceOptionArguments,
    VarianceOptionResults,
  ]
}

///|
impl @observe.Observable for TestVarianceOptionEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for TestVarianceOptionEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for TestVarianceOptionEngine with fn calculate(
  self,
) {
  let arguments = self.core.get_arguments()
  guard arguments.payoff is Some(payoff) else { fail("missing engine payoff") }
  self.core
  .get_results()
  .set_values(value=arguments.notional * payoff.evaluate(5.0))
}

///|
impl @varianceoption.VarianceOptionEngine for TestVarianceOptionEngine with fn core(
  self,
) {
  self.core
}

///|
struct DerivedVarianceOption {
  terms : VarianceOptionBase
}

///|
impl @observe.Observable for DerivedVarianceOption with fn node(self) {
  self.terms.instrument().node()
}

///|
impl @valuation.Instrument for DerivedVarianceOption with fn base(self) {
  self.terms.instrument()
}

///|
impl @valuation.Instrument for DerivedVarianceOption with fn is_expired(self) {
  self.terms.is_expired()
}

///|
impl @varianceoption.VarianceOptionInstrument for DerivedVarianceOption with fn variance_option_base(
  self,
) {
  self.terms
}

///|
impl @varianceoption.VarianceOptionInstrument for DerivedVarianceOption with fn setup_arguments(
  self,
  arguments,
) {
  self.terms.setup_arguments(arguments)
  arguments.notional += 1.0
}

///|
test "variance option binds typed engine and honors maturity settings" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2025, 1, 1)
    let maturity = @time.Date::new(2025, 2, 1)
    let after_maturity = @time.Date::new(2025, 2, 2)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 2.0)
    let option = VarianceOption::new(Some(payoff), 4.0, start, maturity)
    let engine = {
      core: @valuation.GenericEngine::new(
        VarianceOptionArguments::new(),
        @valuation.InstrumentResults::new(),
      ),
    }
    option.set_pricing_engine(engine)
    @observe.Settings::set(
      evaluation_date=Some(start),
      include_reference_date_events=false,
    )
    assert_false(option.is_expired())
    assert_eq(@valuation.Instrument::npv(option), 12.0)

    @observe.Settings::set(evaluation_date=Some(maturity))
    assert_true(option.is_expired())
    assert_eq(@valuation.Instrument::npv(option), 0.0)
    @observe.Settings::set(include_reference_date_events=true)
    assert_false(option.is_expired())
    assert_eq(@valuation.Instrument::npv(option), 12.0)

    @observe.Settings::set(evaluation_date=Some(after_maturity))
    assert_true(option.is_expired())
    assert_eq(@valuation.Instrument::npv(option), 0.0)
  })
}

///|
test "variance option engine dispatches argument setup to derived instrument" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2025, 1, 1)
    let maturity = @time.Date::new(2025, 2, 1)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 2.0)
    @observe.Settings::set(evaluation_date=Some(start))
    let option = {
      terms: VarianceOptionBase::new(Some(payoff), 4.0, start, maturity),
    }
    option.terms.notional = 5.0
    let engine = {
      core: @valuation.GenericEngine::new(
        VarianceOptionArguments::new(),
        @valuation.InstrumentResults::new(),
      ),
    }
    set_variance_option_pricing_engine(option, engine)
    assert_eq(@valuation.Instrument::npv(option), 18.0)
  })
}
