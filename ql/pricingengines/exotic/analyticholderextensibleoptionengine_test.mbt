// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticholderextensibleoptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
test "holder-extensible put keeps the QuantLib I1Put slope" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let process = exotic_test_process(today, 100.0, 0.0, 0.08, 0.25, dc)
    let payoff = @test_instruments.PlainVanillaPayoff::new(
      @test_valuation.Put,
      100.0,
    )
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(180))
    let option = @test_options.HolderExtensibleOption::new(
      @test_valuation.Put,
      5.0,
      today.add_days(270),
      90.0,
      payoff,
      exercise,
    )
    option.set_pricing_engine(
      AnalyticHolderExtensibleOptionEngine::new(process),
    )
    // The v1.44 I1Put slope sends the Newton iterates below zero for this input.
    try @test_valuation.Instrument::npv(option) catch {
      @test_base.Requirement(message) =>
        assert_eq(message, "forward must be positive")
      error => raise error
    } noraise {
      _ => fail("expected the I1Put iterate to fail the forward requirement")
    }
  })
}
