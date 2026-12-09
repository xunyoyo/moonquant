///|
fn binomial_barrier_test_process() -> @test_equity.GeneralizedBlackScholesProcess raise @test_base.QlError {
  let today = @test_time.Date::new(2026, 1, 1)
  let day_counter = @test_daycounters.Actual365Fixed::new().to_day_counter()
  @test_observe.Settings::set(evaluation_date=Some(today))
  let dividends : &@test_yield.YieldTermStructure = @test_yield.FlatForward::with_rate(
    today, 0.0, day_counter,
  )
  let risk_free : &@test_yield.YieldTermStructure = @test_yield.FlatForward::with_rate(
    today, 0.05, day_counter,
  )
  let volatility : &@test_equityfx.BlackVolTermStructure = @test_equityfx.BlackConstantVol::new(
    today,
    @test_time.Calendar::new(),
    0.2,
    day_counter,
  )
  let dividend_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(fn(
      curve : &@test_yield.YieldTermStructure,
    ) {
      @test_observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividends))
  let risk_free_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(fn(
      curve : &@test_yield.YieldTermStructure,
    ) {
      @test_observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free))
  let volatility_handle : @test_observe.Handle[
    &@test_equityfx.BlackVolTermStructure,
  ] = @test_observe.Handle::new(fn(
    curve : &@test_equityfx.BlackVolTermStructure,
  ) {
    @test_observe.Observable::node(curve)
  })
  volatility_handle.link_to(Some(volatility))
  @test_equity.GeneralizedBlackScholesProcess::new(
    @test_quotes.make_quote_handle(100.0),
    dividend_handle,
    risk_free_handle,
    volatility_handle,
  )
}

///|
fn jarrow_rudd_barrier_tree(
  process : &@test_processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@test_lattices.BinomialTree raise @test_base.QlError {
  let tree : &@test_lattices.BinomialTree = @test_lattices.JarrowRudd::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
test "barrier engine applies Boyle-Lau only to the CRR tree family" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    let payoff = @test_instruments.PlainVanillaPayoff::new(
      @test_valuation.Call,
      100.0,
    )
    let exercise : &@test_valuation.Exercise = @test_valuation.EuropeanExercise::new(
      expiry,
    )
    let option = @test_options.BarrierOption::new(
      @test_instruments.DownOut,
      90.0,
      0.0,
      payoff,
      exercise,
    )
    let crr_engine = BinomialBarrierEngine::crr(
      binomial_barrier_test_process(),
      50,
    )
    option.set_pricing_engine(crr_engine)
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      8.70980,
      atol=1.0e-4,
      rtol=0.0,
    )

    let requested_steps = @test_ref.Ref(0)
    let other_tree_factory : (
      &@test_processes.StochasticProcess1D,
      Double,
      Int32,
      Double,
    ) -> &@test_lattices.BinomialTree raise @test_base.QlError = fn(
      process,
      maturity,
      steps,
      strike,
    ) raise @test_base.QlError {
      requested_steps.val = steps
      jarrow_rudd_barrier_tree(process, maturity, steps, strike)
    }
    let other_tree_engine = BinomialBarrierEngine::new(
      binomial_barrier_test_process(),
      50,
      other_tree_factory,
      false,
    )
    option.set_pricing_engine(other_tree_engine)
    let other_tree_value = @test_valuation.Instrument::npv(option)
    assert_eq(requested_steps.val, 50)
    assert_true(other_tree_value > 0.0)
  })
}
