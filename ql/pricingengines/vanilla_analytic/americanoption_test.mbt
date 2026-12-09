// Ported from QuantLib v1.44 test-suite/americanoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2005 Joseph Wang

///|
fn american_quote_handle(
  quote : &@quotes.Quote,
) -> @observe.Handle[&@quotes.Quote] raise {
  let handle = @observe.Handle::new(quote => @observe.Observable::node(quote))
  handle.link_to(Some(quote))
  handle
}

///|
fn american_test_process_factory(
  today : @time.Date,
  spot : @quotes.SimpleQuote,
  q_rate : @quotes.SimpleQuote,
  r_rate : @quotes.SimpleQuote,
  vol : @quotes.SimpleQuote,
  vol_day_counter : @time.DayCounter,
  q_day_counter~ : @time.DayCounter = vol_day_counter,
  r_day_counter~ : @time.DayCounter = vol_day_counter,
  moving_rates~ : Bool = false,
) -> (() -> @equity.GeneralizedBlackScholesProcess raise) raise {
  let q_quote = american_quote_handle(q_rate)
  let r_quote = american_quote_handle(r_rate)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let q_curve : &@yield.YieldTermStructure = if moving_rates {
    @yield.FlatForward::with_settlement_days(
      0, calendar, q_quote, q_day_counter,
    )
  } else {
    @yield.FlatForward::new(today, q_quote, day_counter=q_day_counter)
  }
  let r_curve : &@yield.YieldTermStructure = if moving_rates {
    @yield.FlatForward::with_settlement_days(
      0, calendar, r_quote, r_day_counter,
    )
  } else {
    @yield.FlatForward::new(today, r_quote, day_counter=r_day_counter)
  }
  let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    calendar,
    american_quote_handle(vol),
    vol_day_counter,
  )
  let q_handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  q_handle.link_to(Some(q_curve))
  let r_handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  r_handle.link_to(Some(r_curve))
  let vol_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  vol_handle.link_to(Some(vol_curve))
  let spot_handle = american_quote_handle(spot)
  fn() raise {
    @equity.GeneralizedBlackScholesProcess::new(
      spot_handle, q_handle, r_handle, vol_handle,
    )
  }
}

///|
fn american_test_option(
  kind : @valuation.OptionType,
  strike : Double,
  exercise : &@valuation.Exercise,
  engine : &@instruments.OneAssetOptionEngine,
) -> @options.VanillaOption raise {
  let payoff = @instruments.PlainVanillaPayoff::new(kind, strike)
  let option = @options.VanillaOption::new(payoff, exercise)
  option.set_pricing_engine(engine)
  option
}

///|
fn american_exercise_type(option : @options.VanillaOption) -> String raise {
  match @valuation.Instrument::result(option, "exerciseType") {
    Text(kind) => kind
    _ => fail("Expected a text result for exerciseType")
  }
}

///|
test "americanoption.cpp::testBaroneAdesiWhaleyValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 8, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let q_rate = @quotes.SimpleQuote::new(Some(0.0))
    let r_rate = @quotes.SimpleQuote::new(Some(0.0))
    let vol = @quotes.SimpleQuote::new(Some(0.0))
    let make_process = american_test_process_factory(
      today, spot, q_rate, r_rate, vol, dc,
    )
    let rows = [
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.10, 0.15, 0.0206),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.10, 0.15, 1.8771),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.10, 0.15, 10.0089),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.10, 0.25, 0.3159),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.10, 0.25, 3.1280),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.10, 0.25, 10.3919),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.10, 0.35, 0.9495),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.10, 0.35, 4.3777),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.10, 0.35, 11.1679),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.50, 0.15, 0.8208),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.50, 0.15, 4.0842),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.50, 0.15, 10.8087),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.50, 0.25, 2.7437),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.50, 0.25, 6.8015),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.50, 0.25, 13.0170),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.50, 0.35, 5.0063),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.50, 0.35, 9.5106),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.50, 0.35, 15.5689),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.10, 0.15, 10.0000),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.10, 0.15, 1.8770),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.10, 0.15, 0.0410),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.10, 0.25, 10.2533),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.10, 0.25, 3.1277),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.10, 0.25, 0.4562),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.10, 0.35, 10.8787),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.10, 0.35, 4.3777),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.10, 0.35, 1.2402),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.50, 0.15, 10.5595),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.50, 0.15, 4.0842),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.50, 0.15, 1.0822),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.50, 0.25, 12.4419),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.50, 0.25, 6.8014),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.50, 0.25, 3.3226),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.50, 0.35, 14.6945),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.50, 0.35, 9.5104),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.50, 0.35, 5.8823),
      (@valuation.Put, 100.0, 100.0, 0.0, 0.0, 0.50, 0.15, 4.2294),
    ]
    for row in rows {
      let (kind, strike, s, q, r, t, sigma, expected) = row
      spot.set_value(s)
      q_rate.set_value(q)
      r_rate.set_value(r)
      vol.set_value(sigma)
      let expiry = today.add_days((t * 360.0 + 0.5).to_int())
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
        today, expiry,
      )
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(
        @american_approx.BaroneAdesiWhaleyApproximationEngine::new(
          make_process(),
        ),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=3.0e-3,
        rtol=0.0,
      )
    }
  })
}

///|
test "americanoption.cpp::testBaroneAdesiWhaleyValuesAtNonPositiveRate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 8, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let q_rate = @quotes.SimpleQuote::new(Some(0.0))
    let r_rate = @quotes.SimpleQuote::new(Some(0.0))
    let vol = @quotes.SimpleQuote::new(Some(0.30))
    let make_process = american_test_process_factory(
      today, spot, q_rate, r_rate, vol, dc,
    )
    let process = make_process()
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let american : &@valuation.Exercise = @valuation.AmericanExercise::new(
      today, expiry,
    )
    let european : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    for r in [0.0, -1.0e-10, -0.05] {
      for q in [0.0, 0.04] {
        for s in [70.0, 85.0, 100.0, 115.0, 130.0] {
          spot.set_value(s)
          q_rate.set_value(q)
          r_rate.set_value(r)
          let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
            @valuation.Put,
            100.0,
          )
          let ref_option = @options.VanillaOption::new(payoff, european)
          ref_option.set_pricing_engine(
            @vanilla_analytic.AnalyticEuropeanEngine::new(process),
          )
          let option = @options.VanillaOption::new(payoff, american)
          option.set_pricing_engine(
            @american_approx.BaroneAdesiWhaleyApproximationEngine::new(process),
          )
          @testkit.assert_golden(
            @valuation.Instrument::npv(option),
            @valuation.Instrument::npv(ref_option),
            atol=1.0e-6,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
test "americanoption.cpp::testBjerksundStenslandValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 8, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let q_rate = @quotes.SimpleQuote::new(Some(0.0))
    let r_rate = @quotes.SimpleQuote::new(Some(0.0))
    let vol = @quotes.SimpleQuote::new(Some(0.0))
    let make_process = american_test_process_factory(
      today, spot, q_rate, r_rate, vol, dc,
    )
    let rows = [
      (@valuation.Call, 40.0, 42.0, 0.08, 0.04, 0.75, 0.35, 5.2704),
      (@valuation.Put, 40.0, 36.0, 0.0, 0.06, 1.0, 0.20, 4.4531),
      (@valuation.Call, 100.0, 100.0, 0.05, 0.05, 1.0, 0.0021, 0.08032314),
      (@valuation.Call, 100.0, 100.0, 0.05, 0.05, 1.0, 0.0001, 0.003860656),
      (@valuation.Call, 100.0, 99.99, 0.05, 0.05, 1.0, 0.0001, 0.00081),
      (@valuation.Call, 100.0, 110.0, 0.05, 0.05, 1.0, 0.0001, 10.0),
      (@valuation.Put, 110.0, 100.0, 0.05, 0.05, 1.0, 0.0001, 10.0),
      (@valuation.Put, 100.0, 110.0, 0.05, 0.05, 1.0, 10.0, 95.12289),
    ]
    for row in rows {
      let (kind, strike, s, q, r, t, sigma, expected) = row
      spot.set_value(s)
      q_rate.set_value(q)
      r_rate.set_value(r)
      vol.set_value(sigma)
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
        today,
        today.add_days((t * 360.0 + 0.5).to_int()),
      )
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(
        @american_approx.BjerksundStenslandApproximationEngine::new(
          make_process(),
        ),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=5.0e-5,
        rtol=0.0,
      )
    }
  })
}

///|
test "americanoption.cpp::testBjerksundStenslandAtUnitBeta" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 8, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let maturity = today.add_period(@time.Period::new(5, @time.Years))
    let exercise = @valuation.AmericanExercise::new(today, maturity)
    let engine_for = fn(r, q, day_counter) raise {
      let make_process = american_test_process_factory(
        today,
        spot,
        @quotes.SimpleQuote::new(Some(q)),
        @quotes.SimpleQuote::new(Some(r)),
        @quotes.SimpleQuote::new(Some(0.20)),
        day_counter,
      )
      @american_approx.BjerksundStenslandApproximationEngine::new(
        make_process(),
      )
    }
    for
      (kind, r, q, bumped_r, bumped_q) in [
        (@valuation.Call, -0.005, 0.0, -0.005, 1.0e-6),
        (@valuation.Put, 0.0, -0.005, 1.0e-6, -0.005),
      ] {
      let option = american_test_option(
        kind,
        100.0,
        exercise,
        engine_for(r, q, dc),
      )
      let bumped = american_test_option(
        kind,
        100.0,
        exercise,
        engine_for(bumped_r, bumped_q, dc),
      )
      let values = [
        (
          "value",
          @valuation.Instrument::npv(option),
          @valuation.Instrument::npv(bumped),
        ),
        ("delta", option.option.delta(), bumped.option.delta()),
        ("gamma", option.option.gamma(), bumped.option.gamma()),
        ("rho", option.option.rho(), bumped.option.rho()),
        (
          "dividend rho",
          option.option.dividend_rho(),
          bumped.option.dividend_rho(),
        ),
        ("vega", option.option.vega(), bumped.option.vega()),
      ]
      for (name, actual, expected) in values {
        let magnitude = if expected.abs() > 1.0 { expected.abs() } else { 1.0 }
        let tolerance = 1.0e-3 * magnitude
        assert_true(
          (actual - expected).abs() <= tolerance,
          msg="\{kind} \{name}: \{actual} vs \{expected}, tolerance \{tolerance}",
        )
      }
    }

    // At r = -sigma^2/2 the beta radicand can round below zero.
    let actual_360 = @daycounters.Actual360::new().to_day_counter()
    let kink = american_test_option(
      @valuation.Call,
      100.0,
      exercise,
      engine_for(-0.02, 0.0, actual_360),
    )
    assert_true(@valuation.Instrument::npv(kink).is_finite())
  })
}

///|
test "americanoption.cpp::testBjerksundStenslandEuropeanGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2022, 11, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let q_rate = @quotes.SimpleQuote::new(Some(0.0))
    let r_rate = @quotes.SimpleQuote::new(Some(0.0))
    let make_process = american_test_process_factory(
      today,
      spot,
      q_rate,
      r_rate,
      @quotes.SimpleQuote::new(Some(0.40)),
      @daycounters.Thirty360::new(@daycounters.European).to_day_counter(),
      q_day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      r_day_counter=@daycounters.Actual360::new().to_day_counter(),
      moving_rates=true,
    )
    let process = make_process()
    let european_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let american_engine = @american_approx.BjerksundStenslandApproximationEngine::new(
      process,
    )
    for
      (kind, r, q) in [
        (@valuation.Put, -0.05, 0.02),
        (@valuation.Call, 0.05, -0.025),
      ] {
      q_rate.set_value(q)
      r_rate.set_value(r)
      let maturity = today.add_days(724)
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, 105.0,
      )
      let euro : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        maturity,
      )
      let american : &@valuation.Exercise = @valuation.AmericanExercise::new(
        today, maturity,
      )
      let euro_option = @options.VanillaOption::new(payoff, euro)
      euro_option.set_pricing_engine(european_engine)
      let american_option = @options.VanillaOption::new(payoff, american)
      american_option.set_pricing_engine(american_engine)
      let tol = 1000.0 * @base.QL_EPSILON
      @testkit.assert_close_percent(
        @valuation.Instrument::npv(euro_option),
        @valuation.Instrument::npv(american_option),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.delta(),
        american_option.option.delta(),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.strike_sensitivity(),
        american_option.option.strike_sensitivity(),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.gamma(),
        american_option.option.gamma(),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.vega(),
        american_option.option.vega(),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.theta(),
        american_option.option.theta(),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.theta_per_day(),
        american_option.option.theta_per_day(),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.rho(),
        american_option.option.rho(),
        tol,
      )
      @testkit.assert_close_percent(
        euro_option.option.dividend_rho(),
        american_option.option.dividend_rho(),
        tol,
      )
    }
  })
}

///|
test "americanoption.cpp::testBjerksundStenslandAmericanGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2022, 12, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let vol = @quotes.SimpleQuote::new(Some(0.0))
    let q_rate = @quotes.SimpleQuote::new(Some(0.0))
    let r_rate = @quotes.SimpleQuote::new(Some(0.0))
    let make_process = american_test_process_factory(
      today,
      spot,
      q_rate,
      r_rate,
      vol,
      @daycounters.Thirty360::new(@daycounters.ISDA).to_day_counter(),
      q_day_counter=@daycounters.Actual360::new().to_day_counter(),
      r_day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      moving_rates=true,
    )
    let engine = @american_approx.BjerksundStenslandApproximationEngine::new(
      make_process(),
    )
    let strike = 100.0
    let f_d = 1.0e-5
    let f_g = 5.0e-5
    let f_q = 1.0e-6

    for kind in [@valuation.Call, @valuation.Put] {
      for t in [30, 182, 365, 1825] {
        let maturity = today.add_days(t)
        let exercise = @valuation.AmericanExercise::new(today, maturity)
        let option = american_test_option(kind, strike, exercise, engine)
        let strike_up = american_test_option(
          kind,
          strike * (1.0 + f_d),
          exercise,
          engine,
        )
        let strike_down = american_test_option(
          kind,
          strike * (1.0 - f_d),
          exercise,
          engine,
        )
        let exercise_up = @valuation.AmericanExercise::new(
          today,
          maturity.add_days(1),
        )
        let exercise_down = @valuation.AmericanExercise::new(
          today,
          maturity.add_days(-1),
        )
        let day_up = american_test_option(kind, strike, exercise_up, engine)
        let day_down = american_test_option(kind, strike, exercise_down, engine)
        let price_with = fn(quote : @quotes.SimpleQuote, value : Double) raise {
          quote.set_value(value)
          @valuation.Instrument::npv(option)
        }

        for r in [0.0, 0.02, 0.06, 0.1, 0.2] {
          r_rate.set_value(r)
          for q in [0.0, 0.08, 0.12] {
            q_rate.set_value(q)
            for sigma in [0.1, 0.2, 0.4, 1.0] {
              vol.set_value(sigma)
              for s in [25.0, 50.0, 99.9, 110.0, 150.0, 200.0] {
                let npv = price_with(spot, s)
                let delta = option.option.delta()
                let gamma = option.option.gamma()
                let strike_sensitivity = option.option.strike_sensitivity()
                let dividend_rho = option.option.dividend_rho()
                let rho = option.option.rho()
                let vega = option.option.vega()
                let theta = option.option.theta()
                let exercise_type = american_exercise_type(option)

                let f2 = price_with(spot, s * (1.0 + f_d))
                let f1 = price_with(spot, s * (1.0 - f_d))
                spot.set_value(s)
                @testkit.assert_golden(
                  delta,
                  (f2 - f1) / (2.0 * f_d * s),
                  atol=5.0e-6,
                  rtol=0.0,
                )

                let gp2 = price_with(spot, s * (1.0 + 2.0 * f_g))
                let gp1 = price_with(spot, s * (1.0 + f_g))
                let gm1 = price_with(spot, s * (1.0 - f_g))
                let gm2 = price_with(spot, s * (1.0 - 2.0 * f_g))
                spot.set_value(s)
                let step = f_g * s
                let numerical_gamma = (
                    -gp2 + 16.0 * gp1 - 30.0 * npv + 16.0 * gm1 - gm2
                  ) /
                  (12.0 * step * step)
                if t < 1000 {
                  @testkit.assert_golden(
                    gamma,
                    numerical_gamma,
                    atol=1.0e-4,
                    rtol=0.0,
                  )
                }

                let k2 = @valuation.Instrument::npv(strike_up)
                let k1 = @valuation.Instrument::npv(strike_down)
                @testkit.assert_golden(
                  strike_sensitivity,
                  (k2 - k1) / (2.0 * f_d * strike),
                  atol=5.0e-6,
                  rtol=0.0,
                )

                if q != 0.0 {
                  let q2 = price_with(q_rate, q + f_q)
                  let q1 = price_with(q_rate, q - f_q)
                  q_rate.set_value(q)
                  @testkit.assert_golden(
                    dividend_rho,
                    (q2 - q1) / (2.0 * f_q),
                    atol=3.0e-2,
                    rtol=0.0,
                  )
                  let r2 = price_with(r_rate, r + f_q)
                  let r1 = price_with(r_rate, r - f_q)
                  r_rate.set_value(r)
                  @testkit.assert_golden(
                    rho,
                    (r2 - r1) / (2.0 * f_q),
                    atol=3.0e-2,
                    rtol=0.0,
                  )
                }

                let v2 = price_with(vol, sigma + f_d)
                let v1 = price_with(vol, sigma - f_d)
                vol.set_value(sigma)
                @testkit.assert_golden(
                  vega,
                  (v2 - v1) / (2.0 * f_d),
                  atol=5.0e-4,
                  rtol=0.0,
                )

                if exercise_type == "American" {
                  let t2 = @valuation.Instrument::npv(day_up)
                  let t1 = @valuation.Instrument::npv(day_down)
                  let numerical_theta = 365.0 * ((t1 - t2) / 2.0)
                  let theta_tol = if t < 60 { 3.0 } else { 5.0e-4 }
                  @testkit.assert_golden(
                    theta,
                    numerical_theta,
                    atol=theta_tol,
                    rtol=0.0,
                  )
                }
              }
            }
          }
        }
      }
    }
  })
}

///|
test "americanoption.cpp::testSingleBjerksundStenslandGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2023, 1, 20)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let make_process = american_test_process_factory(
      today,
      @quotes.SimpleQuote::new(Some(100.0)),
      @quotes.SimpleQuote::new(Some(0.04)),
      @quotes.SimpleQuote::new(Some(0.07)),
      @quotes.SimpleQuote::new(Some(0.3)),
      dc,
      moving_rates=true,
    )
    let process = make_process()
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      100.0,
    )
    let exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
      today,
      today.add_period(@time.Period::new(2, @time.Years)),
    )
    let option = @options.VanillaOption::new(payoff, exercise)
    option.set_pricing_engine(
      @american_approx.BjerksundStenslandApproximationEngine::new(process),
    )
    let tol = 1.0e6 * @base.QL_EPSILON
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      17.9251834488399169,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.delta(),
      0.590801845261082592,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.gamma(),
      0.00825347110063545664,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.strike_sensitivity(),
      -0.411550010772683383,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.dividend_rho(),
      -114.137818682236826,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.rho(),
      80.4900013901554416,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.vega(),
      49.2906331545933227,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.theta(),
      -4.22540293840206704,
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.theta_per_day(),
      -4.22540293840206704 / 365.0,
      atol=tol,
      rtol=0.0,
    )
    assert_eq(american_exercise_type(option), "American")
  })
}
