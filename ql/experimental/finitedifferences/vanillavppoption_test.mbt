///|
struct VppTestEngine {
  core : @valuation.GenericEngine[
    VanillaVPPOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
}

///|
impl @observe.Observable for VppTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for VppTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl VanillaVPPOptionEngine for VppTestEngine with fn core(self) {
  self.core
}

///|
impl @valuation.AbstractPricingEngine for VppTestEngine with fn calculate(self) {
  let args = self.core.get_arguments()
  assert_eq(args.heatRate, Some(2.0))
  assert_eq(args.pMin, Some(10.0))
  assert_eq(args.pMax, Some(20.0))
  assert_eq(args.tMinUp, Some(2))
  assert_eq(args.tMinDown, Some(3))
  assert_eq(args.startUpFuel, Some(1.5))
  assert_eq(args.startUpFixCost, Some(5.0))
  assert_eq(args.nStarts, Some(2))
  assert_eq(args.nRunningHours, Some(@base.null()))
  assert_true(args.base_arguments_.exercise is Some(_))
  assert_true(args.base_arguments_.payoff is Some(_))
  let results = self.core.get_results()
  results.instrument_results.set_values(value=42.0)
  results.greeks.set_delta(Some(1.0))
  results.greeks.set_gamma(Some(2.0))
  results.greeks.set_theta(Some(3.0))
  results.greeks.set_vega(Some(4.0))
  results.greeks.set_rho(Some(5.0))
  results.greeks.set_dividend_rho(Some(6.0))
}

///|
test "VPP family engine prices through the instrument and clears Greeks on expiry" {
  @observe.with_saved_settings(fn() raise {
    let expiry = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(expiry.sub_days(1)))
    let exercise = @options.SwingExercise::new([expiry])
    let option = VanillaVPPOption::new(
      2.0,
      10.0,
      20.0,
      2,
      3,
      1.5,
      5.0,
      exercise,
      n_starts=2,
    )
    let instrument : &@valuation.Instrument = option
    let option_view : &@valuation.OptionInstrument = option
    assert_true(
      physical_equal(
        @observe.Observable::node(option),
        instrument.base().node(),
      ),
    )
    assert_eq(option_view.exercise().last_date(), expiry)
    guard @options.as_basket_payoff(option_view.payoff()) is Some(basket) else {
      fail("expected a basket payoff")
    }
    assert_eq(
      basket.evaluate_basket(
        @linear_algebra.QlArray::from_iter([60.0, 9.0].iter()),
      ),
      42.0,
    )
    let engine : VppTestEngine = {
      core: @valuation.GenericEngine::new(
        VanillaVPPOptionArguments::new(),
        @instruments.MultiAssetOptionResults::new(),
      ),
    }
    option.set_pricing_engine(engine)
    assert_eq(option.npv(), 42.0)
    assert_eq(instrument.npv(), 42.0)
    assert_eq(option.delta(), 1.0)
    assert_eq(option.gamma(), 2.0)
    assert_eq(option.theta(), 3.0)
    assert_eq(option.vega(), 4.0)
    assert_eq(option.rho(), 5.0)
    assert_eq(option.dividend_rho(), 6.0)
    @observe.Settings::set(evaluation_date=Some(expiry.add_days(1)))
    assert_true(instrument.is_expired())
    assert_eq(instrument.npv(), 0.0)
    assert_eq(option.delta(), 0.0)
    assert_eq(option.gamma(), 0.0)
    assert_eq(option.theta(), 0.0)
    assert_eq(option.vega(), 0.0)
    assert_eq(option.rho(), 0.0)
    assert_eq(option.dividend_rho(), 0.0)
  })
}

///|
test "VPP arguments are writable across packages and validate the two limits" {
  let args = VanillaVPPOptionArguments::new()
  fn validation_error() -> String? raise {
    @valuation.PricingEngineArguments::validate(args) catch {
      @base.Requirement(message) => return Some(message)
      error => raise error
    }
    None
  }
  assert_eq(validation_error(), Some("no exercise given"))
  let expiry = @time.Date::new(2026, 9, 15)
  args.base_arguments_.set_exercise(Some(@options.SwingExercise::new([expiry])))
  args.heatRate = Some(2.0)
  args.pMin = Some(10.0)
  args.pMax = Some(20.0)
  args.tMinUp = Some(2)
  args.tMinDown = Some(3)
  args.startUpFuel = Some(1.0)
  args.startUpFixCost = Some(5.0)
  args.nStarts = Some(2)
  @valuation.PricingEngineArguments::validate(args)
  args.nRunningHours = Some(4)
  assert_eq(
    validation_error(),
    Some("either a start limit or fuel limit is supported"),
  )
  args.nStarts = Some(@base.null())
  @valuation.PricingEngineArguments::validate(args)
}
