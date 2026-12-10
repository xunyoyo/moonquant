///|
test "Suo Wang prices knock-in and knock-out as complements" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = double_barrier_test_process(today, 100.0, 0.01, 0.05)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(365))
    let knock_out = @options.DoubleBarrierOption::new(
      @instruments.KnockOut,
      80.0,
      130.0,
      3.0,
      payoff,
      exercise,
    )
    let knock_in = @options.DoubleBarrierOption::new(
      @instruments.KnockIn,
      80.0,
      130.0,
      3.0,
      payoff,
      exercise,
    )
    knock_out.set_pricing_engine(
      @barrieroption.SuoWangDoubleBarrierEngine::new(process),
    )
    knock_in.set_pricing_engine(
      @barrieroption.SuoWangDoubleBarrierEngine::new(process),
    )
    let out_price = @valuation.Instrument::npv(knock_out)
    let in_price = @valuation.Instrument::npv(knock_in)
    guard @valuation.Instrument::result(knock_out, "vanilla")
      is @valuation.Real(vanilla) else {
      fail("expected vanilla result")
    }
    @testkit.assert_golden(
      in_price + out_price,
      vanilla,
      atol=1.0e-12,
      rtol=0.0,
    )
    assert_true(out_price > 0.0 && in_price > 0.0)
    assert_true(
      @valuation.Instrument::result(knock_out, "rebateIn") is @valuation.Real(_),
    )
  })
}
