// Ported from QuantLib v1.44 test-suite/fdheston.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009, 2014 Klaus Spanderen
// Copyright (C) 2014 Johannes Göttker-Schnetmann

///|
fn fdheston_test_process(
  today : @test_time.Date,
  dc : @test_time.DayCounter,
  spot : Double,
  r : Double,
  q : Double,
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
) -> @test_heston.HestonProcess raise {
  @test_heston.HestonProcess::new(
    haug_yield_curve(today, @test_quotes.SimpleQuote::new(Some(r)), dc),
    haug_yield_curve(today, @test_quotes.SimpleQuote::new(Some(q)), dc),
    @test_quotes.make_quote_handle(spot),
    v0,
    kappa,
    theta,
    sigma,
    rho,
  )
}

///|
fn fdheston_test_black_process(
  today : @test_time.Date,
  dc : @test_time.DayCounter,
  spot : @test_quotes.SimpleQuote,
  risk_free : @test_observe.Handle[&@test_yield.YieldTermStructure],
  dividend : @test_observe.Handle[&@test_yield.YieldTermStructure],
  volatility : @test_quotes.SimpleQuote,
) -> @test_equity.GeneralizedBlackScholesProcess raise {
  let calendar = @test_time.Calendar::new(
    implementation=Some(@test_time.NullCalendar::new()),
  )
  let curve = @test_equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    calendar,
    @test_quotes.quote_handle(volatility),
    dc,
  )
  let handle : @test_observe.Handle[&@test_equityfx.BlackVolTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  @test_equity.GeneralizedBlackScholesProcess::new(
    @test_quotes.quote_handle(spot),
    dividend,
    risk_free,
    handle,
  )
}

///|
test "fdheston.cpp::testFdmHestonBarrierVsBlackScholes" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2004, 3, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    // Haug, "Option pricing formulas", McGraw-Hill (1998), p. 72.
    let rows : Array[
      (
        @test_instruments.Barrier,
        Double,
        Double,
        @test_valuation.OptionType,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
      ),
    ] = [
      (DownOut, 95.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 95.0, 3.0, Call, 100.0, 100.0, 0.00, 0.08, 1.00, 0.30),
      (DownOut, 95.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 100.0, 3.0, Call, 90.0, 100.0, 0.00, 0.08, 0.25, 0.25),
      (DownOut, 100.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 100.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpOut, 105.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpOut, 105.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpOut, 105.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 95.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 95.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 95.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 100.0, 3.0, Call, 90.0, 100.0, 0.00, 0.08, 0.25, 0.25),
      (DownIn, 100.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 100.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpIn, 105.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpIn, 105.0, 3.0, Call, 100.0, 100.0, 0.00, 0.08, 0.40, 0.25),
      (UpIn, 105.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.15),
      (DownOut, 95.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 95.0, 3.0, Call, 100.0, 100.0, 0.00, 0.08, 0.40, 0.35),
      (DownOut, 95.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 100.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.15),
      (DownOut, 100.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 100.0, 3.0, Call, 110.0, 100.0, 0.00, 0.00, 1.00, 0.20),
      (UpOut, 105.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpOut, 105.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpOut, 105.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 95.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 95.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 95.0, 3.0, Call, 110.0, 100.0, 0.00, 0.08, 1.00, 0.30),
      (DownIn, 100.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 100.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 100.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpIn, 105.0, 3.0, Call, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpIn, 105.0, 3.0, Call, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpIn, 105.0, 3.0, Call, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 95.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 95.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 95.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 100.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 100.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownOut, 100.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpOut, 105.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpOut, 105.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpOut, 105.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 95.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 95.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 95.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 100.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 100.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (DownIn, 100.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpIn, 105.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpIn, 105.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.25),
      (UpIn, 105.0, 3.0, Put, 110.0, 100.0, 0.00, 0.04, 1.00, 0.15),
      (DownOut, 95.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 95.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 95.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 100.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 100.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownOut, 100.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpOut, 105.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpOut, 105.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpOut, 105.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 95.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 95.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 95.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 100.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 100.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (DownIn, 100.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 1.00, 0.15),
      (UpIn, 105.0, 3.0, Put, 90.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpIn, 105.0, 3.0, Put, 100.0, 100.0, 0.04, 0.08, 0.50, 0.30),
      (UpIn, 105.0, 3.0, Put, 110.0, 100.0, 0.04, 0.08, 0.50, 0.30),
    ]
    let spot_quote = @test_quotes.SimpleQuote::new(Some(0.0))
    let q_quote = @test_quotes.SimpleQuote::new(Some(0.0))
    let r_quote = @test_quotes.SimpleQuote::new(Some(0.0))
    let vol_quote = @test_quotes.SimpleQuote::new(Some(0.0))
    let dividend = haug_yield_curve(today, q_quote, dc)
    let risk_free = haug_yield_curve(today, r_quote, dc)
    let bs = fdheston_test_black_process(
      today, dc, spot_quote, risk_free, dividend, vol_quote,
    )
    let analytic_engine = @barrier.AnalyticBarrierEngine::new(bs)
    for index, row in rows {
      let (barrier_type, level, rebate, option_type, strike, spot, q, r, t, v) = row
      let expiry = today.add_days((t * 365.0).round().to_int())
      let exercise = @test_valuation.EuropeanExercise::new(expiry)
      spot_quote.set_value(spot)
      q_quote.set_value(q)
      r_quote.set_value(r)
      vol_quote.set_value(v)
      let payoff = @test_instruments.PlainVanillaPayoff::new(
        option_type, strike,
      )
      let option = @test_options.BarrierOption::new(
        barrier_type, level, rebate, payoff, exercise,
      )
      let v0 = v * v
      let heston = @test_heston.HestonProcess::new(
        risk_free,
        dividend,
        @test_quotes.quote_handle(spot_quote),
        v0,
        1.0,
        v0,
        0.005,
        0.0,
      )
      option.set_pricing_engine(
        @barrier.FdHestonBarrierEngine::new(
          @test_equity_models.HestonModel::new(heston),
          t_grid=200,
          x_grid=101,
          v_grid=3,
        ),
      )
      let actual = @test_valuation.Instrument::npv(option)
      option.set_pricing_engine(analytic_engine)
      let expected = @test_valuation.Instrument::npv(option)
      assert_true(
        (actual - expected).abs() / expected <= 0.0025,
        msg="row \{index}: expected \{expected}, got \{actual}",
      )
    }
  })
}

///|
test "fdheston.cpp::testFdmHestonBarrier" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2004, 3, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.05, 0.0, 0.04, 2.5, 0.04, 0.66, -0.8,
    )
    let exercise = @test_valuation.EuropeanExercise::new(
      @test_time.Date::new(2005, 3, 28),
    )
    let payoff = @test_instruments.PlainVanillaPayoff::new(Call, 100.0)
    let option = @test_options.BarrierOption::new(
      UpOut,
      135.0,
      0.0,
      payoff,
      exercise,
    )
    option.set_pricing_engine(
      @barrier.FdHestonBarrierEngine::new(
        @test_equity_models.HestonModel::new(process),
        t_grid=50,
        x_grid=400,
        v_grid=100,
      ),
    )
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      9.1530,
      atol=0.01,
      rtol=0.0,
    )
    @testkit.assert_golden(option.option.delta(), 0.5218, atol=0.01, rtol=0.0)
    @testkit.assert_golden(option.option.gamma(), -0.0354, atol=0.01, rtol=0.0)
  })
}

///|
test "fdheston.cpp::testFdmHestonAmerican" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2004, 3, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.05, 0.0, 0.04, 2.5, 0.04, 0.66, -0.8,
    )
    let exercise = @test_valuation.AmericanExercise::from_latest(
      @test_time.Date::new(2005, 3, 28),
    )
    let payoff = @test_instruments.PlainVanillaPayoff::new(Put, 100.0)
    let option = @test_options.VanillaOption::new(payoff, exercise)
    option.set_pricing_engine(
      @test_vanilla_heston.FdHestonVanillaEngine::new(
        @test_equity_models.HestonModel::new(process),
        t_grid=200,
        x_grid=100,
        v_grid=50,
      ),
    )
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      5.66032,
      atol=0.01,
      rtol=0.0,
    )
    @testkit.assert_golden(option.option.delta(), -0.30065, atol=0.01, rtol=0.0)
    @testkit.assert_golden(option.option.gamma(), 0.02202, atol=0.01, rtol=0.0)
  })
}

///|
test "fdheston.cpp::testFdmHestonIkonenToivanen" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2004, 3, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual360::new().to_day_counter()
    let exercise = @test_valuation.AmericanExercise::from_latest(
      @test_time.Date::new(2004, 6, 26),
    )
    let payoff = @test_instruments.PlainVanillaPayoff::new(Put, 10.0)
    let option = @test_options.VanillaOption::new(payoff, exercise)
    let rows = [
      (8.0, 2.0),
      (9.0, 1.10763),
      (10.0, 0.520038),
      (11.0, 0.213681),
      (12.0, 0.082046),
    ]
    for (spot, expected) in rows {
      let process = fdheston_test_process(
        today, dc, spot, 0.10, 0.0, 0.0625, 5.0, 0.16, 0.9, 0.1,
      )
      option.set_pricing_engine(
        @test_vanilla_heston.FdHestonVanillaEngine::new(
          @test_equity_models.HestonModel::new(process),
          t_grid=100,
          x_grid=400,
        ),
      )
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(option),
        expected,
        atol=0.001,
        rtol=0.0,
      )
    }
  })
}

///|
test "fdheston.cpp::testFdmHestonBlackScholes" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2004, 3, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual360::new().to_day_counter()
    let risk_free = haug_yield_curve(
      today,
      @test_quotes.SimpleQuote::new(Some(0.10)),
      dc,
    )
    let dividend = haug_yield_curve(
      today,
      @test_quotes.SimpleQuote::new(Some(0.0)),
      dc,
    )
    let vol = @test_quotes.SimpleQuote::new(Some(0.25))
    let exercise = @test_valuation.EuropeanExercise::new(
      @test_time.Date::new(2004, 6, 26),
    )
    let payoff = @test_instruments.PlainVanillaPayoff::new(Put, 10.0)
    let option = @test_options.VanillaOption::new(payoff, exercise)
    for spot in [8.0, 9.0, 10.0, 11.0, 12.0] {
      let spot_quote = @test_quotes.SimpleQuote::new(Some(spot))
      let bs = fdheston_test_black_process(
        today, dc, spot_quote, risk_free, dividend, vol,
      )
      option.set_pricing_engine(
        @test_vanilla_analytic.AnalyticEuropeanEngine::new(bs),
      )
      let expected = @test_valuation.Instrument::npv(option)
      let process = @test_heston.HestonProcess::new(
        risk_free,
        dividend,
        @test_quotes.quote_handle(spot_quote),
        0.0625,
        1.0,
        0.0625,
        0.0001,
        0.0,
      )
      let model = @test_equity_models.HestonModel::new(process)
      let schemes = [
        (100, @test_solvers.FdmSchemeDesc::hundsdorfer()),
        (4000, @test_solvers.FdmSchemeDesc::explicit_euler()),
      ]
      for (steps, scheme) in schemes {
        option.set_pricing_engine(
          @test_vanilla_heston.FdHestonVanillaEngine::new(
            model,
            t_grid=steps,
            x_grid=400,
            v_grid=3,
            scheme_desc=scheme,
          ),
        )
        @testkit.assert_golden(
          @test_valuation.Instrument::npv(option),
          expected,
          atol=0.0001,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "fdheston.cpp::testFdmHestonEuropeanWithDividends" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2004, 3, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.05, 0.0, 0.04, 2.5, 0.04, 0.66, -0.8,
    )
    // The upstream test uses American exercise.
    let exercise = @test_valuation.AmericanExercise::from_latest(
      @test_time.Date::new(2005, 3, 28),
    )
    let payoff = @test_instruments.PlainVanillaPayoff::new(Put, 100.0)
    let dividend = @test_cashflows.FixedDividend::new(
      5.0,
      @test_time.Date::new(2004, 9, 28),
    )
    let option = @test_options.VanillaOption::new(payoff, exercise)
    option.set_pricing_engine(
      @test_vanilla_heston.FdHestonVanillaEngine::with_dividends(
        @test_equity_models.HestonModel::new(process),
        [dividend],
        t_grid=50,
        x_grid=100,
        v_grid=50,
      ),
    )
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      7.38216,
      atol=0.01,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.delta(),
      -0.397902,
      atol=0.01,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.gamma(),
      0.027747,
      atol=0.001,
      rtol=0.0,
    )
  })
}

///|
test "fdheston.cpp::testFdmHestonConvergence" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2004, 3, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let rows = [
      (1.5, 0.04, 0.3, -0.9, 0.025, 0.0, 1.0, 100.0),
      (3.0, 0.12, 0.04, 0.6, 0.01, 0.04, 1.0, 100.0),
      (0.6067, 0.0707, 0.2928, -0.7571, 0.03, 0.0, 3.0, 100.0),
      (2.5, 0.06, 0.5, -0.1, 0.0507, 0.0469, 0.25, 100.0),
    ]
    let schemes = [
      @test_solvers.FdmSchemeDesc::hundsdorfer(),
      @test_solvers.FdmSchemeDesc::modified_craig_sneyd(),
      @test_solvers.FdmSchemeDesc::modified_hundsdorfer(),
      @test_solvers.FdmSchemeDesc::craig_sneyd(),
      @test_solvers.FdmSchemeDesc::tr_bdf2(),
      @test_solvers.FdmSchemeDesc::crank_nicolson(),
    ]
    for (kappa, theta, sigma, rho, r, q, maturity, strike) in rows {
      let process = fdheston_test_process(
        today, dc, 75.0, r, q, 0.04, kappa, theta, sigma, rho,
      )
      let model = @test_equity_models.HestonModel::new(process)
      let exercise = @test_valuation.EuropeanExercise::new(
        today.add_days((maturity * 365.0).to_int()),
      )
      let payoff = @test_instruments.PlainVanillaPayoff::new(Call, strike)
      let option = @test_options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(
        @test_vanilla_heston.AnalyticHestonEngine::new(
          model,
          integration_order=144,
        ),
      )
      let expected = @test_valuation.Instrument::npv(option)
      for scheme in schemes {
        option.set_pricing_engine(
          @test_vanilla_heston.FdHestonVanillaEngine::new(
            model,
            t_grid=60,
            x_grid=101,
            v_grid=51,
            scheme_desc=scheme,
          ),
        )
        let actual = @test_valuation.Instrument::npv(option)
        let diff = (actual - expected).abs()
        assert_true(
          diff / expected <= 0.02 || diff <= 0.002,
          msg="expected \{expected}, got \{actual}",
        )
      }
    }
  })
}

///|
test "fdheston.cpp::testMethodOfLinesAndCN" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2018, 2, 21)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.0, 0.0, 0.09, 1.0, 0.09, 0.4, -0.75,
    )
    let model = @test_equity_models.HestonModel::new(process)
    let maturity = today.add_period(@test_time.Period::new(3, Months))
    let payoff = @test_instruments.PlainVanillaPayoff::new(Put, 100.0)
    let vanilla = @test_options.VanillaOption::new(
      payoff,
      @test_valuation.AmericanExercise::from_latest(maturity),
    )
    let barrier = @test_options.BarrierOption::new(
      DownOut,
      85.0,
      10.0,
      payoff,
      @test_valuation.EuropeanExercise::new(maturity),
    )
    vanilla.set_pricing_engine(
      @test_vanilla_heston.FdHestonVanillaEngine::new(
        model,
        t_grid=10,
        x_grid=21,
        v_grid=7,
      ),
    )
    barrier.set_pricing_engine(
      @barrier.FdHestonBarrierEngine::new(
        model,
        t_grid=100,
        x_grid=31,
        v_grid=11,
      ),
    )
    let expected_vanilla = @test_valuation.Instrument::npv(vanilla)
    let expected_barrier = @test_valuation.Instrument::npv(barrier)
    for
      scheme in [
        @test_solvers.FdmSchemeDesc::method_of_lines(),
        @test_solvers.FdmSchemeDesc::crank_nicolson(),
      ] {
      vanilla.set_pricing_engine(
        @test_vanilla_heston.FdHestonVanillaEngine::new(
          model,
          t_grid=10,
          x_grid=21,
          v_grid=7,
          scheme_desc=scheme,
        ),
      )
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(vanilla),
        expected_vanilla,
        atol=0.005,
        rtol=0.0,
      )
      barrier.set_pricing_engine(
        @barrier.FdHestonBarrierEngine::new(
          model,
          t_grid=100,
          x_grid=31,
          v_grid=11,
          scheme_desc=scheme,
        ),
      )
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(barrier),
        expected_barrier,
        atol=0.01,
        rtol=0.0,
      )
    }
  })
}

///|
test "fdheston.cpp::testSpuriousOscillations" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2018, 6, 7)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let v0 = 0.005
    let process = fdheston_test_process(
      today, dc, 100.0, 0.0, 0.1, v0, 1.0, 0.005, 0.4, -0.75,
    )
    let model = @test_equity_models.HestonModel::new(process)
    let maturity = today.add_period(@test_time.Period::new(1, Years))
    let payoff = @test_instruments.PlainVanillaPayoff::new(Call, 100.0)
    let exercise = @test_valuation.EuropeanExercise::new(maturity)
    let option = @test_options.VanillaOption::new(payoff, exercise)
    let engine = @test_vanilla_heston.FdHestonVanillaEngine::new(
      model,
      t_grid=6,
      x_grid=200,
      v_grid=13,
      scheme_desc=@test_solvers.FdmSchemeDesc::tr_bdf2(),
    )
    @test_valuation.OptionInstrument::setup_arguments(
      option,
      engine.core().get_arguments(),
    )
    let desc = engine.getSolverDesc(1.0)
    let handle : @test_observe.Handle[@test_heston.HestonProcess] = @test_observe.Handle::new(value => {
        @test_observe.Observable::node(value)
      },
    )
    handle.link_to(Some(process))
    let schemes = [
      (@test_solvers.FdmSchemeDesc::craig_sneyd(), "Craig-Sneyd", true),
      (@test_solvers.FdmSchemeDesc::hundsdorfer(), "Hundsdorfer", true),
      (
        @test_solvers.FdmSchemeDesc::modified_hundsdorfer(),
        "Mod. Hundsdorfer",
        true,
      ),
      (@test_solvers.FdmSchemeDesc::douglas(), "Douglas", true),
      (@test_solvers.FdmSchemeDesc::crank_nicolson(), "Crank-Nicolson", true),
      (@test_solvers.FdmSchemeDesc::implicit_euler(), "Implicit", false),
      (@test_solvers.FdmSchemeDesc::tr_bdf2(), "TR-BDF2", false),
    ]
    for (scheme, name, spurious) in schemes {
      let solver = @test_solvers.FdmHestonSolver::new(
        handle,
        desc,
        scheme_desc=scheme,
      )
      let mut previous = solver.gammaAt(99.0, v0)
      let mut maximum = 0.0
      for spot = 99.1; spot < 101.001; spot = spot + 0.1 {
        let gamma = solver.gammaAt(spot, v0)
        maximum = maximum.max((gamma - previous).abs())
        previous = gamma
      }
      assert_true(
        (maximum > 0.01) == spurious,
        msg="\{name}: maximum successive gamma difference \{maximum}",
      )
    }
  })
}

///|
test "fdheston.cpp::testAmericanCallPutParity" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2022, 4, 15)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let rows = [
      (100.0, 90.0, 365, 0.02, 0.15, 0.25, 1.0, 0.09, 0.5, -0.75),
      (100.0, 90.0, 365, 0.05, 0.20, 0.5, 1.0, 0.05, 0.75, -0.9),
    ]
    for (spot, strike, days, r, q, v0, kappa, theta, sigma, rho) in rows {
      let expiry = today.add_days(days)
      let t_grid = (dc.year_fraction(today, expiry) * 50.0).to_int()
      let exercise = @test_valuation.AmericanExercise::new(today, expiry)
      let call = @test_options.VanillaOption::new(
        @test_instruments.PlainVanillaPayoff::new(Call, strike),
        exercise,
      )
      let call_process = fdheston_test_process(
        today, dc, spot, r, q, v0, kappa, theta, sigma, rho,
      )
      call.set_pricing_engine(
        @test_vanilla_heston.FdHestonVanillaEngine::new(
          @test_equity_models.HestonModel::new(call_process),
          t_grid~,
          x_grid=200,
          v_grid=25,
        ),
      )
      let put = @test_options.VanillaOption::new(
        @test_instruments.PlainVanillaPayoff::new(Put, spot),
        exercise,
      )
      let put_kappa = kappa - sigma * rho
      let put_process = fdheston_test_process(
        today,
        dc,
        strike,
        q,
        r,
        v0,
        put_kappa,
        kappa * theta / put_kappa,
        sigma,
        -rho,
      )
      put.set_pricing_engine(
        @test_vanilla_heston.FdHestonVanillaEngine::new(
          @test_equity_models.HestonModel::new(put_process),
          t_grid~,
          x_grid=200,
          v_grid=25,
        ),
      )
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(put),
        @test_valuation.Instrument::npv(call),
        atol=0.025,
        rtol=0.0,
      )
    }
  })
}

///|
priv struct ParableLocalVolatility {
  base : @test_volatility.VolatilityTermStructureBase
  spot : Double
  alpha : Double
}

///|
impl @test_observe.Observable for ParableLocalVolatility with fn node(self) {
  self.base.term_structure().node
}

///|
impl @test_curvebase.TermStructure for ParableLocalVolatility with fn base(self) {
  self.base.term_structure()
}

///|
impl @test_curvebase.TermStructure for ParableLocalVolatility with fn max_date(
  _,
) {
  @test_time.Date::max_date()
}

///|
impl @test_volatility.VolatilityTermStructure for ParableLocalVolatility with fn volatility_base(
  self,
) {
  self.base
}

///|
impl @test_volatility.VolatilityTermStructure for ParableLocalVolatility with fn min_strike(
  _,
) {
  0.0
}

///|
impl @test_volatility.VolatilityTermStructure for ParableLocalVolatility with fn max_strike(
  _,
) {
  @test_base.QL_MAX_REAL
}

///|
impl @test_equityfx.LocalVolTermStructure for ParableLocalVolatility with fn local_vol_impl(
  self,
  _,
  spot,
) {
  let distance = self.spot - spot
  self.alpha * (distance * distance + 25.0)
}

///|
test "fdheston.cpp::testFdmHestonVarianceMesher" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2018, 2, 22)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.02, 0.02, 0.09, 1.0, 0.09, 0.2, -0.5,
    )
    let mesher = @test_fdm.FdmHestonVarianceMesher::new(5, process, 1.0)
    let locations = @test_grid.Fdm1dMesher::locations(mesher)
    let expected = [0.0, 6.652314e-2, 9.0e-2, 1.095781e-1, 2.563610e-1]
    assert_eq(locations.length(), expected.length())
    for index, location in locations {
      @testkit.assert_golden(location, expected[index], atol=1.0e-6, rtol=0.0)
    }
    let constant_leverage : &@test_equityfx.LocalVolTermStructure = @test_equityfx.LocalConstantVol::new(
      today, 2.5, dc,
    )
    let constant_slv = @test_fdm.FdmHestonLocalVolatilityVarianceMesher::new(
      5,
      process,
      Some(constant_leverage),
      1.0,
    )
    @testkit.assert_golden(
      constant_slv.vola_estimate(),
      2.5 * mesher.vola_estimate(),
      atol=1.0e-6,
      rtol=0.0,
    )

    let calendar = @test_time.Calendar::new(
      implementation=Some(@test_time.NullCalendar::new()),
    )
    let leverage : &@test_equityfx.LocalVolTermStructure = ParableLocalVolatility::{
      base: @test_volatility.VolatilityTermStructureBase::with_reference_date(
        today,
        calendar,
        Following,
        day_counter=dc,
      ),
      spot: 100.0,
      alpha: 0.01,
    }
    let slv = @test_fdm.FdmHestonLocalVolatilityVarianceMesher::new(
      5,
      process,
      Some(leverage),
      0.5,
      t_avg_steps=1,
      epsilon=0.01,
    )
    let initial = @test_fdm.FdmHestonVarianceMesher::new(
      5,
      process,
      0.5,
      t_avg_steps=1,
      epsilon=0.01,
    ).vola_estimate()
    let leverage_average = 0.455881 / (1.0 - 0.02)
    let expected_vol = 0.5 *
      (leverage_average + leverage.local_vol_time(0.0, 100.0)) *
      initial
    @testkit.assert_golden(
      slv.vola_estimate(),
      expected_vol,
      atol=0.001,
      rtol=0.0,
    )
  })
}
