// Ported from QuantLib v1.44 test-suite/doublebinaryoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
test "doublebinaryoption.cpp::testHaugValues" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2013, 3, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let dividends = double_barrier_flat_yield(today, 0.02, dc)
    let risk_free = double_barrier_flat_yield(today, 0.05, dc)
    let expiry = today.add_days(90)
    let payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      0.0,
      10.0,
    )
    let rows = [
      (@instruments.KnockOut, 80.00, 120.00, 100.00, 0.10, 9.8716),
      (@instruments.KnockOut, 80.00, 120.00, 100.00, 0.20, 8.9307),
      (@instruments.KnockOut, 80.00, 120.00, 100.00, 0.30, 6.3272),
      (@instruments.KnockOut, 80.00, 120.00, 100.00, 0.50, 1.9094),
      (@instruments.KnockOut, 85.00, 115.00, 100.00, 0.10, 9.7961),
      (@instruments.KnockOut, 85.00, 115.00, 100.00, 0.20, 7.2300),
      (@instruments.KnockOut, 85.00, 115.00, 100.00, 0.30, 3.7100),
      (@instruments.KnockOut, 85.00, 115.00, 100.00, 0.50, 0.4271),
      (@instruments.KnockOut, 90.00, 110.00, 100.00, 0.10, 8.9054),
      (@instruments.KnockOut, 90.00, 110.00, 100.00, 0.20, 3.6752),
      (@instruments.KnockOut, 90.00, 110.00, 100.00, 0.30, 0.7960),
      (@instruments.KnockOut, 90.00, 110.00, 100.00, 0.50, 0.0059),
      (@instruments.KnockOut, 95.00, 105.00, 100.00, 0.10, 3.6323),
      (@instruments.KnockOut, 95.00, 105.00, 100.00, 0.20, 0.0911),
      (@instruments.KnockOut, 95.00, 105.00, 100.00, 0.30, 0.0002),
      (@instruments.KnockOut, 95.00, 105.00, 100.00, 0.50, 0.0000),
      (@instruments.KIKO, 80.00, 120.00, 100.00, 0.10, 0.0000),
      (@instruments.KIKO, 80.00, 120.00, 100.00, 0.20, 0.2402),
      (@instruments.KIKO, 80.00, 120.00, 100.00, 0.30, 1.4076),
      (@instruments.KIKO, 80.00, 120.00, 100.00, 0.50, 3.8160),
      (@instruments.KIKO, 85.00, 115.00, 100.00, 0.10, 0.0075),
      (@instruments.KIKO, 85.00, 115.00, 100.00, 0.20, 0.9910),
      (@instruments.KIKO, 85.00, 115.00, 100.00, 0.30, 2.8098),
      (@instruments.KIKO, 85.00, 115.00, 100.00, 0.50, 4.6612),
      (@instruments.KIKO, 90.00, 110.00, 100.00, 0.10, 0.2656),
      (@instruments.KIKO, 90.00, 110.00, 100.00, 0.20, 2.7954),
      (@instruments.KIKO, 90.00, 110.00, 100.00, 0.30, 4.4024),
      (@instruments.KIKO, 90.00, 110.00, 100.00, 0.50, 4.9266),
      (@instruments.KIKO, 95.00, 105.00, 100.00, 0.10, 2.6285),
      (@instruments.KIKO, 95.00, 105.00, 100.00, 0.20, 4.7523),
      (@instruments.KIKO, 95.00, 105.00, 100.00, 0.30, 4.9096),
      (@instruments.KIKO, 95.00, 105.00, 100.00, 0.50, 4.9675),
      (@instruments.KnockIn, 80.00, 120.00, 100.00, 0.10, 0.0042),
      (@instruments.KnockIn, 80.00, 120.00, 100.00, 0.20, 0.9450),
      (@instruments.KnockIn, 80.00, 120.00, 100.00, 0.30, 3.5486),
      (@instruments.KnockIn, 80.00, 120.00, 100.00, 0.50, 7.9663),
      (@instruments.KnockIn, 85.00, 115.00, 100.00, 0.10, 0.0797),
      (@instruments.KnockIn, 85.00, 115.00, 100.00, 0.20, 2.6458),
      (@instruments.KnockIn, 85.00, 115.00, 100.00, 0.30, 6.1658),
      (@instruments.KnockIn, 85.00, 115.00, 100.00, 0.50, 9.4486),
      (@instruments.KnockIn, 90.00, 110.00, 100.00, 0.10, 0.9704),
      (@instruments.KnockIn, 90.00, 110.00, 100.00, 0.20, 6.2006),
      (@instruments.KnockIn, 90.00, 110.00, 100.00, 0.30, 9.0798),
      (@instruments.KnockIn, 90.00, 110.00, 100.00, 0.50, 9.8699),
      (@instruments.KnockIn, 95.00, 105.00, 100.00, 0.10, 6.2434),
      (@instruments.KnockIn, 95.00, 105.00, 100.00, 0.20, 9.7847),
      (@instruments.KnockIn, 95.00, 105.00, 100.00, 0.30, 9.8756),
      (@instruments.KnockIn, 95.00, 105.00, 100.00, 0.50, 9.8758),
      (@instruments.KOKI, 80.00, 120.00, 100.00, 0.10, 0.0041),
      (@instruments.KOKI, 80.00, 120.00, 100.00, 0.20, 0.7080),
      (@instruments.KOKI, 80.00, 120.00, 100.00, 0.30, 2.1581),
      (@instruments.KOKI, 80.00, 120.00, 100.00, 0.50, 4.2061),
      (@instruments.KOKI, 85.00, 115.00, 100.00, 0.10, 0.0723),
      (@instruments.KOKI, 85.00, 115.00, 100.00, 0.20, 1.6663),
      (@instruments.KOKI, 85.00, 115.00, 100.00, 0.30, 3.3930),
      (@instruments.KOKI, 85.00, 115.00, 100.00, 0.50, 4.8679),
      (@instruments.KOKI, 90.00, 110.00, 100.00, 0.10, 0.7080),
      (@instruments.KOKI, 90.00, 110.00, 100.00, 0.20, 3.4424),
      (@instruments.KOKI, 90.00, 110.00, 100.00, 0.30, 4.7496),
      (@instruments.KOKI, 90.00, 110.00, 100.00, 0.50, 5.0475),
      (@instruments.KOKI, 95.00, 105.00, 100.00, 0.10, 3.6524),
      (@instruments.KOKI, 95.00, 105.00, 100.00, 0.20, 5.1256),
      (@instruments.KOKI, 95.00, 105.00, 100.00, 0.30, 5.0763),
      (@instruments.KOKI, 95.00, 105.00, 100.00, 0.50, 5.0275),
      (@instruments.KnockOut, 95.00, 105.00, 80.00, 0.10, 0.0000),
      (@instruments.KnockOut, 95.00, 105.00, 110.00, 0.10, 0.0000),
      (@instruments.KnockIn, 95.00, 105.00, 80.00, 0.10, 10.0000),
      (@instruments.KnockIn, 95.00, 105.00, 110.00, 0.10, 10.0000),
      (@instruments.KIKO, 95.00, 105.00, 80.00, 0.10, 10.0000),
      (@instruments.KIKO, 95.00, 105.00, 110.00, 0.10, 0.0000),
      (@instruments.KOKI, 95.00, 105.00, 80.00, 0.10, 0.0000),
      (@instruments.KOKI, 95.00, 105.00, 110.00, 0.10, 10.0000),
    ]
    for row in rows {
      let (barrier_type, low, high, spot, sigma, expected) = row
      let process = double_barrier_flat_process(
        today,
        @quotes.make_quote_handle(spot),
        dividends,
        risk_free,
        sigma,
        dc,
      )
      let exercise : &@valuation.Exercise = match barrier_type {
        KIKO | KOKI => {
          let exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
            today, expiry,
          )
          exercise
        }
        KnockIn | KnockOut => {
          let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
            expiry,
          )
          exercise
        }
      }
      let option = @options.DoubleBarrierOption::new(
        barrier_type, low, high, 0.0, payoff, exercise,
      )
      option.set_pricing_engine(
        @barrier.AnalyticDoubleBarrierBinaryEngine::new(process),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
      option.set_pricing_engine(
        @barrieroption.BinomialDoubleBarrierEngine::crr(process, 500),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=0.22,
        rtol=0.0,
      )
    }
  })
}

///|
test "doublebinaryoption.cpp::testPdeDoubleBarrierWithAnalytical" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2023, 1, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = 100.0
    let sigma = 0.4
    let process = double_barrier_flat_process(
      today,
      @quotes.make_quote_handle(spot),
      double_barrier_flat_yield(today, 0.03, dc),
      double_barrier_flat_yield(today, 0.075, dc),
      sigma,
      dc,
    )
    let analytic = @barrier.AnalyticDoubleBarrierBinaryEngine::new(process)
    let finite_difference = @barrier.FdHestonDoubleBarrierEngine::new(
      double_barrier_heston_model(process, sigma, 1.0e-4),
      t_grid=201,
      x_grid=101,
      v_grid=3,
      damping_steps=0,
      scheme_desc=@solvers.FdmSchemeDesc::hundsdorfer(),
    )
    let payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      0.0,
      1.0,
    )
    let exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(1, Years)),
    )
    for i = 5; i < 18; i = i + 2 {
      let distance = 10.0 + 5.0 * i.to_double()
      let option = @options.DoubleBarrierOption::new(
        @instruments.KnockOut,
        (spot - distance).max(0.01),
        spot + distance,
        0.0,
        payoff,
        exercise,
      )
      option.set_pricing_engine(analytic)
      let black_scholes = @valuation.Instrument::npv(option)
      option.set_pricing_engine(finite_difference)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        black_scholes,
        atol=5.0e-3,
        rtol=0.0,
      )
    }
  })
}
