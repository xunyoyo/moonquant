///|
test "both OU constructors publish the original one-asset engine after erasure" {
  let process = @process_core.OrnsteinUhlenbeckProcess::new(0.5, 0.2)
  let curve = @yield.FlatForward::with_rate(
    @time.Date::new(2026, 1, 1),
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let first = FdOrnsteinUhlenbeckVanillaEngine::new(process, curve)
  let second = FdOrnsteinUhlenbeckVanillaEngine::with_dividends(
    process,
    curve,
    [],
  )
  let unrelated : VppTestEngine = {
    core: @valuation.GenericEngine::new(
      VanillaVPPOptionArguments::new(),
      @instruments.MultiAssetOptionResults::new(),
    ),
  }
  for i, original in [first, second, first] {
    let erased : &@valuation.AbstractPricingEngine = original
    guard @instruments.as_one_asset_option_engine(erased) is Some(restored) else {
      fail("expected the original OU engine")
    }
    let mark = i.to_double() + 1.0
    restored.core().get_results().greeks.set_delta(Some(mark))
    assert_eq(
      @instruments.OneAssetOptionEngine::core(original).get_results().greeks.delta,
      Some(mark),
    )
    assert_true(@instruments.as_one_asset_option_engine(unrelated) is None)
  }
  assert_eq(
    @instruments.OneAssetOptionEngine::core(second).get_results().greeks.delta,
    Some(2.0),
  )
}

///|
fn ou_test_engine(
  today : @time.Date,
  dividends~ : @instruments.DividendSchedule = [],
) -> FdOrnsteinUhlenbeckVanillaEngine raise {
  let process = @process_core.OrnsteinUhlenbeckProcess::new(0.5, 0.2)
  let curve = @yield.FlatForward::with_rate(
    today,
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  FdOrnsteinUhlenbeckVanillaEngine::with_dividends(
    process,
    curve,
    dividends,
    x_grid=9,
    t_grid=8,
  )
}

///|
test "OU theta is absent when the first Bermudan exercise is on the reference date" {
  let today = @time.Date::new(2026, 1, 1)
  let expiry = today.add_days(90)
  let engine = ou_test_engine(today)
  let core = @instruments.OneAssetOptionEngine::core(engine)
  let args = core.get_arguments()
  args.set_payoff(Some(@instruments.PlainVanillaPayoff::new(Call, 0.0)))
  args.set_exercise(Some(@valuation.EuropeanExercise::new(expiry)))
  engine.calculate()
  assert_true(core.results.greeks.theta is Some(v) && !@base.is_null(v))
  args.set_exercise(Some(@valuation.BermudanExercise::new([today, expiry])))
  engine.calculate()
  assert_true(core.results.instrument_results.value is Some(v) && v > 0.0)
  assert_true(core.results.greeks.theta is None)
}

///|
test "clearing either dividend schedule copy preserves the OU dividend price" {
  let today = @time.Date::new(2026, 1, 1)
  let schedule : @instruments.DividendSchedule = [
    @cashflow.FixedDividend::new(0.02, today.add_days(30)),
  ]
  let engine = ou_test_engine(today, dividends=schedule)
  let no_dividends = ou_test_engine(today)
  let payoff = @instruments.PlainVanillaPayoff::new(Call, 0.0)
  let exercise = @valuation.EuropeanExercise::new(today.add_days(90))
  for e in [engine, no_dividends] {
    let args = @instruments.OneAssetOptionEngine::core(e).get_arguments()
    args.set_payoff(Some(payoff))
    args.set_exercise(Some(exercise))
    e.calculate()
  }
  let results = @instruments.OneAssetOptionEngine::core(engine).get_results()
  let before = results.instrument_results.value.unwrap()
  assert_true(
    before <
    @instruments.OneAssetOptionEngine::core(no_dividends).results.instrument_results.value.unwrap(),
  )
  schedule.clear()
  engine.dividends().clear()
  assert_eq(engine.dividends().length(), 1)
  engine.calculate()
  assert_eq(results.instrument_results.value, Some(before))
}

///|
suberror OUExerciseError {
  PayoffAt(Int32)
}

///|
struct FailingOUPayoff {
  base : @instruments.StrikedTypePayoffBase
  mut calls : Int32
  fail_at : Int32
}

///|
impl @valuation.Payoff for FailingOUPayoff with fn name(_) {
  "Failing OU payoff"
}

///|
impl @valuation.Payoff for FailingOUPayoff with fn description(self) {
  @valuation.Payoff::name(self)
}

///|
impl @valuation.Payoff for FailingOUPayoff with fn evaluate(self, x) {
  self.calls += 1
  if self.calls == self.fail_at {
    raise PayoffAt(self.calls)
  }
  x.max(0.0)
}

///|
impl @valuation.Payoff for FailingOUPayoff with fn publish_self(self) {
  @instruments.publish_striked_type_payoff(self)
}

///|
impl @instruments.TypePayoff for FailingOUPayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
impl @instruments.StrikedTypePayoff for FailingOUPayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
test "OU engine preserves the payoff error in terminal sampling and American rollback" {
  let today = @time.Date::new(2026, 1, 1)
  let engine = ou_test_engine(today)
  let args = @instruments.OneAssetOptionEngine::core(engine).get_arguments()
  args.set_exercise(
    Some(@valuation.AmericanExercise::new(today, today.add_days(90))),
  )
  // The nine terminal samples precede the first American exercise callback.
  for fail_at in [3, 10] {
    let payoff : FailingOUPayoff = {
      base: @instruments.StrikedTypePayoffBase::new(Call, 0.0),
      calls: 0,
      fail_at,
    }
    args.set_payoff(Some(payoff))
    let observed = try {
      @valuation.AbstractPricingEngine::calculate(engine)
      0
    } catch {
      PayoffAt(n) => n
      other => raise other
    }
    assert_eq(observed, fail_at)
  }
}
