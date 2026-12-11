///|
test "QD+ solvers agree on the exercise boundary and preserve its expiry limit" {
  let solvers : Array[@vanilla_american_approx.SolverType] = [
    Brent,
    Newton,
    Ridder,
    Halley,
    SuperHalley,
  ]
  for solver in solvers {
    let engine = @vanilla_american_approx.QdPlusAmericanEngine::new(
      None,
      solver_type=solver,
      eps=1.0e-9,
    )
    let (count, boundary) = engine.put_exercise_boundary_at_tau(
      100.0, 120.0, 0.1, 0.03, 0.25, 5.0, 1.0,
    )
    assert_true(count > 0)
    assert_true((boundary - 94.49793803095984).abs() < 1.0e-8)
    assert_eq(
      engine.put_exercise_boundary_at_tau(
        100.0, 120.0, 0.05, 0.15, 0.25, 5.0, 0.0,
      ),
      (0, 120.0 * (0.05 / 0.15)),
    )
    let boundary_curve = engine.get_put_exercise_boundary(
      100.0, 120.0, 0.1, 0.03, 0.25, 5.0,
    )
    assert_eq(boundary_curve.value(-1.0), 0.0)
  }
  let fallback = @vanilla_american_approx.QdPlusAmericanEngine::new(
    None,
    max_iter=3,
    eps=1.0e-9,
  )
  let (count, boundary) = fallback.put_exercise_boundary_at_tau(
    100.0, 120.0, 0.1, 0.03, 0.25, 5.0, 1.0,
  )
  assert_true(count > 3)
  assert_true((boundary - 94.49793803095984).abs() < 1.0e-8)
}

///|
test "QD+ premium integrand handles zero volatility and the exercise threshold" {
  let boundary = @interpolations.LinearInterpolation::new([-1.0, 1.0], [
    0.0, 0.0,
  ])
  let discount = @math.exp(-0.1 * 0.25)
  for spot in [80.0, 90.0, 100.0] {
    let integrand = @vanilla_american_approx.QdPlusAddOnValue::new(
      1.0, spot, 120.0, 0.1, 0.1, 0.0, 90.0, boundary,
    )
    let carry = (120.0 - spot) * 0.1 * discount
    let expected = if spot < 90.0 {
      carry
    } else if spot == 90.0 {
      0.5 * carry
    } else {
      0.0
    }
    assert_true((integrand.call(0.5) - expected).abs() < 1.0e-12)
  }
}

///|
fn qd_test_engine(
  today : @time.Date,
  spot : @quotes.SimpleQuote,
  r : Double,
  q : Double,
  vol : Double,
) -> @vanilla_american_approx.QdPlusAmericanEngine raise {
  let risk_free = @yield.FlatForward::new(today, @quotes.make_quote_handle(r))
  let dividends = @yield.FlatForward::new(today, @quotes.make_quote_handle(q))
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let calendar = @curvebase.TermStructure::calendar(risk_free)
  let volatility = @equityfx.BlackConstantVol::new(
    today, calendar, vol, day_counter,
  )
  let spot_handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  spot_handle.link_to(Some(spot))
  risk_free_handle.link_to(Some(risk_free))
  dividend_handle.link_to(Some(dividends))
  volatility_handle.link_to(Some(volatility))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    spot_handle, dividend_handle, risk_free_handle, volatility_handle,
  )
  @vanilla_american_approx.QdPlusAmericanEngine::new(Some(process), eps=1.0e-10)
}

///|
test "QD+ prices vanilla options through the engine interface and observes the spot" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::anchor_evaluation_date()
    let today = @observe.Settings::current().evaluation_date().unwrap()
    let put_spot = @quotes.SimpleQuote::new(Some(100.0))
    let put_engine = qd_test_engine(today, put_spot, 0.1, 0.03, 0.25)
    let call_engine = qd_test_engine(
      today,
      @quotes.SimpleQuote::new(Some(120.0)),
      0.03,
      0.1,
      0.25,
    )
    let exercise = @valuation.AmericanExercise::new(today, today.add_days(3650))
    let put = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(Put, 120.0),
      exercise,
    )
    let call = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(Call, 100.0),
      exercise,
    )
    put.set_pricing_engine(put_engine)
    call.set_pricing_engine(call_engine)
    let price = @valuation.Instrument::npv(put)
    assert_true((price - 22.97383256003585).abs() < 1.0e-8)
    assert_true((@valuation.Instrument::npv(call) - price).abs() < 1.0e-12)
    put_spot.set_value(0.0)
    assert_eq(@valuation.Instrument::npv(put), 120.0)

    let deterministic = qd_test_engine(
      today,
      @quotes.SimpleQuote::new(Some(100.0)),
      0.1,
      0.2,
      0.0,
    )
    let exercise = @valuation.AmericanExercise::new(today, today.add_days(365))
    let put = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(Put, 190.0),
      exercise,
    )
    put.set_pricing_engine(deterministic)
    assert_true((@valuation.Instrument::npv(put) - 90.25).abs() < 1.0e-12)
  })
}

///|
priv struct DerivedQdEngine {
  state : @vanilla_american_approx.QdPutCallParityEngineBase
}

///|
impl @observe.Observable for DerivedQdEngine with fn node(self) {
  @observe.Observable::node(self.state.core)
}

///|
impl @valuation.AbstractPricingEngine for DerivedQdEngine with fn reset(self) {
  self.state.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for DerivedQdEngine with fn calculate(
  self,
) {
  @vanilla_american_approx.QdPutCallParityEngine::calculate_qd(self)
}

///|
impl @instruments.OneAssetOptionEngine for DerivedQdEngine with fn core(self) {
  self.state.core
}

///|
impl @vanilla_american_approx.QdPutCallParityEngine for DerivedQdEngine with fn base(
  self,
) {
  self.state
}

///|
impl @vanilla_american_approx.QdPutCallParityEngine for DerivedQdEngine with fn calculate_put(
  self,
  s,
  strike,
  r,
  q,
  vol,
  maturity,
) {
  assert_true(self.state.process is Some(_))
  // The call maps to a put with the spot/strike and rates exchanged.
  assert_eq(s, 80.0)
  assert_eq(strike, 100.0)
  assert_true((r - 0.07).abs() < 1.0e-12)
  assert_true((q - 0.03).abs() < 1.0e-12)
  assert_eq(vol, 0.2)
  assert_eq(maturity, 1.0)
  19.0
}

///|
test "a downstream QD engine supplies the put hook and retains immediate exercise" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::anchor_evaluation_date()
    let today = @observe.Settings::current().evaluation_date().unwrap()
    let concrete = qd_test_engine(
      today,
      @quotes.SimpleQuote::new(Some(100.0)),
      0.03,
      0.07,
      0.2,
    )
    let base = @vanilla_american_approx.QdPutCallParityEngine::base(concrete)
    let engine : DerivedQdEngine = {
      state: @vanilla_american_approx.QdPutCallParityEngineBase::new(
        base.process,
      ),
    }
    let exercise = @valuation.AmericanExercise::new(today, today.add_days(365))
    let option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(Call, 80.0),
      exercise,
    )
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 20.0)
  })
}
