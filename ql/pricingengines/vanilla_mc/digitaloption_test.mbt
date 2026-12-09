// Ported from QuantLib v1.44 test-suite/digitaloption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
fn digital_test_process(
  today : @time.Date,
  spot : Double,
  dividend_rate : Double,
  risk_free_rate : Double,
  volatility : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  digital_test_process_from_quotes(
    today,
    @quotes.SimpleQuote::new(Some(spot)),
    @quotes.SimpleQuote::new(Some(dividend_rate)),
    @quotes.SimpleQuote::new(Some(risk_free_rate)),
    @quotes.SimpleQuote::new(Some(volatility)),
  )
}

///|
fn digital_test_process_from_quotes(
  today : @time.Date,
  spot : @quotes.SimpleQuote,
  dividend_rate : @quotes.SimpleQuote,
  risk_free_rate : @quotes.SimpleQuote,
  volatility : @quotes.SimpleQuote,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let dividend_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_curve.link_to(
    Some(
      @yield.FlatForward::new(
        today,
        @quotes.quote_handle(dividend_rate),
        day_counter~,
      ),
    ),
  )
  let risk_free_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_curve.link_to(
    Some(
      @yield.FlatForward::new(
        today,
        @quotes.quote_handle(risk_free_rate),
        day_counter~,
      ),
    ),
  )
  let volatility_curve : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  volatility_curve.link_to(
    Some(
      @equityfx.BlackConstantVol::with_reference_date_quote(
        today,
        calendar,
        @quotes.quote_handle(volatility),
        day_counter,
      ),
    ),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_curve,
    risk_free_curve,
    volatility_curve,
  )
}

///|
fn digital_test_expiry(
  today : @time.Date,
  time : Double,
) -> @time.Date raise @base.QlError {
  today.add_days((360.0 * time + 0.5).to_int())
}

///|
fn digital_test_assert_price(
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
  engine : &@instruments.OneAssetOptionEngine,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  let option = @options.VanillaOption::new(payoff, exercise)
  option.set_pricing_engine(engine)
  let calculated = @base.ql_wrap(() => @valuation.Instrument::npv(option))
  @testkit.assert_golden(calculated, expected, atol=tolerance, rtol=0.0)
}

///|
fn digital_test_rate_difference(
  option : @instruments.OneAssetOption,
  quote : @quotes.SimpleQuote,
  rate : Double,
  step : Double,
) -> Double raise {
  quote.set_value(rate + step)
  let up = @valuation.Instrument::npv(option)
  quote.set_value(rate - step)
  let down = @valuation.Instrument::npv(option)
  quote.set_value(rate)
  (up - down) / (2.0 * step)
}

///|
test "digitaloption.cpp::testCashOrNothingEuropeanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = digital_test_process(today, 100.0, 0.06, 0.06, 0.35)
    let payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Put,
      80.0,
      10.0,
    )
    let exercise = @valuation.EuropeanExercise::new(
      digital_test_expiry(today, 0.75),
    )
    let engine = @analytic.AnalyticEuropeanEngine::new(process)
    digital_test_assert_price(payoff, exercise, engine, 2.6710, 1.0e-4)
  })
}

///|
test "digitaloption.cpp::testAssetOrNothingEuropeanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = digital_test_process(today, 70.0, 0.05, 0.07, 0.27)
    let payoff = @instruments.AssetOrNothingPayoff::new(@valuation.Put, 65.0)
    let exercise = @valuation.EuropeanExercise::new(
      digital_test_expiry(today, 0.50),
    )
    let engine = @analytic.AnalyticEuropeanEngine::new(process)
    digital_test_assert_price(payoff, exercise, engine, 20.2069, 1.0e-4)
  })
}

///|
test "digitaloption.cpp::testGapEuropeanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = digital_test_process(today, 50.0, 0.0, 0.09, 0.20)
    let payoff = @instruments.GapPayoff::new(@valuation.Call, 50.0, 57.0)
    let exercise = @valuation.EuropeanExercise::new(
      digital_test_expiry(today, 0.50),
    )
    let engine = @analytic.AnalyticEuropeanEngine::new(process)
    digital_test_assert_price(payoff, exercise, engine, -0.0053, 1.0e-4)
  })
}

///|
test "digitaloption.cpp::testCashAtHitOrNothingAmericanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (@valuation.Put, 105.0, 0.00, 9.7264, 1.0e-4),
      (@valuation.Call, 95.0, 0.00, 11.6553, 1.0e-4),
      (@valuation.Call, 105.0, 0.00, 15.0, 1.0e-16),
      (@valuation.Put, 95.0, 0.00, 15.0, 1.0e-16),
      (@valuation.Put, 105.0, 0.20, 12.2715, 1.0e-4),
      (@valuation.Call, 95.0, 0.20, 8.9109, 1.0e-4),
      (@valuation.Call, 105.0, 0.20, 15.0, 1.0e-16),
      (@valuation.Put, 95.0, 0.20, 15.0, 1.0e-16),
    ]
    for (option_type, spot, q, expected, tolerance) in rows {
      let process = digital_test_process(today, spot, q, 0.10, 0.20)
      let payoff = @instruments.CashOrNothingPayoff::new(
        option_type, 100.0, 15.0,
      )
      let exercise = @valuation.AmericanExercise::new(
        today,
        digital_test_expiry(today, 0.5),
      )
      let engine = @vanilla_american_approx.AnalyticDigitalAmericanEngine::new(
        process,
      )
      digital_test_assert_price(payoff, exercise, engine, expected, tolerance)
    }
  })
}

///|
test "digitaloption.cpp::testAssetAtHitOrNothingAmericanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (@valuation.Put, 105.0, 0.00, 64.8426, 1.0e-4),
      (@valuation.Call, 95.0, 0.00, 77.7017, 1.0e-4),
      (@valuation.Put, 105.0, 0.01, 65.7811, 1.0e-4),
      (@valuation.Call, 95.0, 0.01, 76.8858, 1.0e-4),
      (@valuation.Call, 105.0, 0.00, 105.0, 1.0e-16),
      (@valuation.Put, 95.0, 0.00, 95.0, 1.0e-16),
      (@valuation.Call, 105.0, 0.01, 105.0, 1.0e-16),
      (@valuation.Put, 95.0, 0.01, 95.0, 1.0e-16),
    ]
    for (option_type, spot, q, expected, tolerance) in rows {
      let process = digital_test_process(today, spot, q, 0.10, 0.20)
      let payoff = @instruments.AssetOrNothingPayoff::new(option_type, 100.0)
      let exercise = @valuation.AmericanExercise::new(
        today,
        digital_test_expiry(today, 0.5),
      )
      let engine = @vanilla_american_approx.AnalyticDigitalAmericanEngine::new(
        process,
      )
      digital_test_assert_price(payoff, exercise, engine, expected, tolerance)
    }
  })
}

///|
test "digitaloption.cpp::testCashAtExpiryOrNothingAmericanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (@valuation.Put, 105.0, 0.00, 9.3604, 1.0e-4, true),
      (@valuation.Call, 95.0, 0.00, 11.2223, 1.0e-4, true),
      (@valuation.Put, 105.0, 0.00, 4.9081, 1.0e-4, false),
      (@valuation.Call, 95.0, 0.00, 3.0461, 1.0e-4, false),
      (@valuation.Call, 105.0, 0.00, 15.0 * @math.exp(-0.05), 1.0e-12, true),
      (@valuation.Put, 95.0, 0.00, 15.0 * @math.exp(-0.05), 1.0e-12, true),
    ]
    for (option_type, spot, q, expected, tolerance, knock_in) in rows {
      let process = digital_test_process(today, spot, q, 0.10, 0.20)
      let payoff = @instruments.CashOrNothingPayoff::new(
        option_type, 100.0, 15.0,
      )
      let exercise = @valuation.AmericanExercise::new(
        today,
        digital_test_expiry(today, 0.5),
        payoff_at_expiry=true,
      )
      let engine : &@instruments.OneAssetOptionEngine = if knock_in {
        let engine : &@instruments.OneAssetOptionEngine = @vanilla_american_approx.AnalyticDigitalAmericanEngine::new(
          process,
        )
        engine
      } else {
        let engine : &@instruments.OneAssetOptionEngine = @vanilla_american_approx.AnalyticDigitalAmericanKOEngine::new(
          process,
        )
        engine
      }
      digital_test_assert_price(payoff, exercise, engine, expected, tolerance)
    }
    let process = digital_test_process(today, 2.33, 0.07, 0.43, 0.005)
    let payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      2.37,
      15.0,
    )
    let exercise = @valuation.AmericanExercise::new(
      today,
      digital_test_expiry(today, 0.19),
      payoff_at_expiry=true,
    )
    let engine : &@instruments.OneAssetOptionEngine = @vanilla_american_approx.AnalyticDigitalAmericanKOEngine::new(
      process,
    )
    digital_test_assert_price(payoff, exercise, engine, 0.0, 1.0e-4)
  })
}

///|
test "digitaloption.cpp::testAssetAtExpiryOrNothingAmericanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (@valuation.Put, 105.0, 0.00, 64.8426, 1.0e-4, true),
      (@valuation.Call, 95.0, 0.00, 77.7017, 1.0e-4, true),
      (@valuation.Put, 105.0, 0.00, 40.1574, 1.0e-4, false),
      (@valuation.Call, 95.0, 0.00, 17.2983, 1.0e-4, false),
      (@valuation.Put, 105.0, 0.01, 65.5291, 1.0e-4, true),
      (@valuation.Call, 95.0, 0.01, 76.5951, 1.0e-4, true),
      (@valuation.Call, 105.0, 0.00, 105.0, 1.0e-12, true),
      (@valuation.Put, 95.0, 0.00, 95.0, 1.0e-12, true),
      (@valuation.Call, 105.0, 0.01, 105.0 * @math.exp(-0.005), 1.0e-12, true),
      (@valuation.Put, 95.0, 0.01, 95.0 * @math.exp(-0.005), 1.0e-12, true),
    ]
    for (option_type, spot, q, expected, tolerance, knock_in) in rows {
      let process = digital_test_process(today, spot, q, 0.10, 0.20)
      let payoff = @instruments.AssetOrNothingPayoff::new(option_type, 100.0)
      let exercise = @valuation.AmericanExercise::new(
        today,
        digital_test_expiry(today, 0.5),
        payoff_at_expiry=true,
      )
      let engine : &@instruments.OneAssetOptionEngine = if knock_in {
        let engine : &@instruments.OneAssetOptionEngine = @vanilla_american_approx.AnalyticDigitalAmericanEngine::new(
          process,
        )
        engine
      } else {
        let engine : &@instruments.OneAssetOptionEngine = @vanilla_american_approx.AnalyticDigitalAmericanKOEngine::new(
          process,
        )
        engine
      }
      digital_test_assert_price(payoff, exercise, engine, expected, tolerance)
    }
  })
}

///|
test "digitaloption.cpp::testCashAtHitOrNothingAmericanLowVolatility" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (@valuation.Call, 105.0, 100.0, 0.03, 0.08, 0.01, 5.47651520145713),
      (@valuation.Call, 105.0, 100.0, 0.03, 0.08, 0.003, 6.18748832699530),
      (
        @valuation.Call,
        100.0 * @math.exp(0.03),
        100.0,
        0.00,
        0.03,
        0.001,
        4.91867026469375,
      ),
      (@valuation.Put, 99.0, 100.0, 0.03, -0.02, 0.0001, 10.0402822567873),
    ]
    for (option_type, strike, spot, q, r, vol, expected) in rows {
      let spot_quote = @quotes.SimpleQuote::new(Some(spot))
      let rate_quote = @quotes.SimpleQuote::new(Some(r))
      let process = digital_test_process_from_quotes(
        today,
        spot_quote,
        @quotes.SimpleQuote::new(Some(q)),
        rate_quote,
        @quotes.SimpleQuote::new(Some(vol)),
      )
      let payoff = @instruments.CashOrNothingPayoff::new(
        option_type, strike, 10.0,
      )
      let exercise = @valuation.AmericanExercise::new(
        today,
        digital_test_expiry(today, 1.0),
      )
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(
        @vanilla_american_approx.AnalyticDigitalAmericanEngine::new(process),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-8,
        rtol=0.0,
      )

      let ds = 1.0e-4
      spot_quote.set_value(spot + ds)
      let up = @valuation.Instrument::npv(option)
      spot_quote.set_value(spot - ds)
      let down = @valuation.Instrument::npv(option)
      spot_quote.set_value(spot)
      let expected_delta = (up - down) / (2.0 * ds)
      let expected_rho = digital_test_rate_difference(
        option.option,
        rate_quote,
        r,
        1.0e-7,
      )
      @testkit.assert_golden(
        option.option.delta(),
        expected_delta,
        atol=1.0e-4 * @cmp.maximum(1.0, expected_delta.abs()),
        rtol=0.0,
      )
      @testkit.assert_golden(
        option.option.rho(),
        expected_rho,
        atol=1.0e-4 * @cmp.maximum(1.0, expected_rho.abs()),
        rtol=0.0,
      )
    }
  })
}

///|
test "digitaloption.cpp::testCashAtHitOrNothingAmericanGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let types = [@valuation.Call, @valuation.Put]
    let strikes = [50.0, 99.5, 100.5, 150.0]
    let dividend_rates = [0.04, 0.05, 0.06]
    let risk_free_rates = [0.01, 0.05, 0.15]
    let volatilities = [0.11, 0.5, 1.2]
    let spot = 100.0
    let spot_quote = @quotes.SimpleQuote::new(Some(spot))
    let dividend_quote = @quotes.SimpleQuote::new(Some(0.04))
    let rate_quote = @quotes.SimpleQuote::new(Some(0.01))
    let volatility_quote = @quotes.SimpleQuote::new(Some(0.11))
    let process = digital_test_process_from_quotes(
      today, spot_quote, dividend_quote, rate_quote, volatility_quote,
    )
    let expiry = digital_test_expiry(today, 1.0)
    let exercises : Array[&@valuation.Exercise] = [
      @valuation.EuropeanExercise::new(expiry),
      @valuation.AmericanExercise::new(today, expiry),
    ]
    let engines : Array[&@instruments.OneAssetOptionEngine] = [
      @analytic.AnalyticEuropeanEngine::new(process),
      @vanilla_american_approx.AnalyticDigitalAmericanEngine::new(process),
    ]
    for index, engine in engines {
      for option_type in types {
        for strike in strikes {
          let payoff = @instruments.CashOrNothingPayoff::new(
            option_type, strike, 100.0,
          )
          let option = @options.VanillaOption::new(payoff, exercises[index])
          option.set_pricing_engine(engine)
          for q in dividend_rates {
            for r in risk_free_rates {
              for vol in volatilities {
                dividend_quote.set_value(q)
                rate_quote.set_value(r)
                volatility_quote.set_value(vol)
                let value = @valuation.Instrument::npv(option)
                let delta = option.option.delta()
                let gamma = option.option.gamma()
                let rho = option.option.rho()
                if value > 1.0e-6 {
                  let du = spot * 1.0e-4
                  spot_quote.set_value(spot + du)
                  let value_up = @valuation.Instrument::npv(option)
                  let delta_up = option.option.delta()
                  spot_quote.set_value(spot - du)
                  let value_down = @valuation.Instrument::npv(option)
                  let delta_down = option.option.delta()
                  spot_quote.set_value(spot)
                  let expected_delta = (value_up - value_down) / (2.0 * du)
                  let expected_gamma = (delta_up - delta_down) / (2.0 * du)
                  let expected_rho = digital_test_rate_difference(
                    option.option,
                    rate_quote,
                    r,
                    r * 1.0e-4,
                  )
                  let tolerance = 5.0e-5 * value
                  @testkit.assert_golden(
                    delta,
                    expected_delta,
                    atol=tolerance,
                    rtol=0.0,
                  )
                  @testkit.assert_golden(
                    gamma,
                    expected_gamma,
                    atol=tolerance,
                    rtol=0.0,
                  )
                  @testkit.assert_golden(
                    rho,
                    expected_rho,
                    atol=tolerance,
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
test "digitaloption.cpp::testMCCashAtHit" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (@valuation.Put, 100.0, 105.0, 0.20, 0.10, 0.5, 0.20, 12.2715, 1.0e-2),
      (@valuation.Call, 100.0, 95.0, 0.20, 0.10, 0.5, 0.20, 8.9109, 1.0e-2),
    ]
    for
      (option_type, strike, spot, q, r, maturity, vol, expected, tolerance) in rows {
      let process = digital_test_process(today, spot, q, r, vol)
      let payoff = @instruments.CashOrNothingPayoff::new(
        option_type, strike, 15.0,
      )
      let exercise = @valuation.AmericanExercise::new(
        today,
        digital_test_expiry(today, maturity),
      )
      let engine = @vanilla_mc.MakeMCDigitalEngine::new(process)
        .with_steps_per_year(90)
        .with_brownian_bridge()
        .with_samples(16383)
        .with_max_samples(1000000)
        .with_seed(1)
        .with_low_discrepancy()
        .operator()
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(engine)
      let calculated = @valuation.Instrument::npv(option)
      @testkit.assert_golden(calculated, expected, atol=tolerance, rtol=0.0)
    }
  })
}
