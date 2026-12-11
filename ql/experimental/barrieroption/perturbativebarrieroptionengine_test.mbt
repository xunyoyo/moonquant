///|
test "perturbative barrier option prices each order and follows spot updates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(180)
    let dc = @daycounters.Actual360::new().to_day_counter()
    let risk_free = double_barrier_flat_yield(today, 0.03, dc)
    let dividend = double_barrier_flat_yield(today, 0.02, dc)
    let curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackVarianceCurve::new(
      today,
      [today.add_days(90), expiry],
      [0.105, 0.11],
      dc,
    )
    let volatility = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    })
    volatility.link_to(Some(curve))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      dividend,
      risk_free,
      volatility,
    )
    let option = @options.BarrierOption::new(
      @instruments.UpOut,
      101.0,
      0.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 101.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(
      @barrieroption.PerturbativeBarrierOptionEngine::new(process, order=0),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      0.897365,
      atol=1.0e-6,
      rtol=0.0,
    )
    option.set_pricing_engine(
      @barrieroption.PerturbativeBarrierOptionEngine::new(process),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      0.894374,
      atol=1.0e-6,
      rtol=0.0,
    )
    option.set_pricing_engine(
      @barrieroption.PerturbativeBarrierOptionEngine::new(
        process,
        order=2,
        npoint=100,
        npoint2=10,
      ),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      0.8943769,
      atol=1.0e-6,
      rtol=0.0,
    )
    // At the barrier, each direct term cancels its reflected term.
    spot.set_value(101.0)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "perturbative barrier engine checks the contract at pricing time" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = @valuation.EuropeanExercise::new(today.add_days(180))
    let process = double_barrier_test_process(today, 100.0, 0.02, 0.03)
    let put : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Put,
      101.0,
    )
    let call : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      101.0,
    )
    let binary_put : &@instruments.StrikedTypePayoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Put,
      101.0,
      1.0,
    )
    let rows : Array[
      (
        @instruments.Barrier,
        Double,
        &@instruments.StrikedTypePayoff,
        UInt32,
        Int32,
        Int32,
        String,
      ),
    ] = [
      (
        @instruments.DownOut,
        0.0,
        put,
        0,
        1,
        1,
        "this engine only manages up-and-out options",
      ),
      (
        @instruments.UpOut,
        1.0,
        put,
        0,
        1,
        1,
        "this engine does not manage non-null rebates",
      ),
      (
        @instruments.UpOut,
        0.0,
        call,
        0,
        1,
        1,
        "this engine only manages put options",
      ),
      (
        @instruments.UpOut,
        0.0,
        binary_put,
        0,
        1,
        1,
        "this engine only manages put options",
      ),
      (@instruments.UpOut, 0.0, put, 3, 1, 1, "order must be <= 2"),
      (
        @instruments.UpOut,
        0.0,
        put,
        0,
        0,
        1,
        "integration point counts must be positive",
      ),
      (
        @instruments.UpOut,
        0.0,
        put,
        0,
        1,
        0,
        "integration point counts must be positive",
      ),
    ]
    for row in rows {
      let (barrier_type, rebate, payoff, order, npoint, npoint2, message) = row
      let option = @options.BarrierOption::new(
        barrier_type, 105.0, rebate, payoff, exercise,
      )
      option.set_pricing_engine(
        @barrieroption.PerturbativeBarrierOptionEngine::new(
          process,
          order~,
          npoint~,
          npoint2~,
        ),
      )
      let result = Ok(@valuation.Instrument::npv(option)) catch {
        error => Err(error)
      }
      guard result is Err(@base.QlError::Requirement(actual)) else {
        fail("expected a QuantLib requirement error")
      }
      assert_eq(actual, message)
    }
  })
}
