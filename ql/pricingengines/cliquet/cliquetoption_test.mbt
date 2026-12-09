// Ported from QuantLib v1.44 test-suite/cliquetoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2007, 2008 StatPro Italia srl

///|
struct CliquetTestMarket {
  process : @equity.GeneralizedBlackScholesProcess
  spot : @quotes.SimpleQuote
  dividend_rate : @quotes.SimpleQuote
  risk_free_rate : @quotes.SimpleQuote
  volatility : @quotes.SimpleQuote
}

///|
fn cliquet_test_market(
  today : @time.Date,
) -> CliquetTestMarket raise @base.QlError {
  let dc = @daycounters.Actual360::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let dividend_rate = @quotes.SimpleQuote::new(Some(0.04))
  let risk_free_rate = @quotes.SimpleQuote::new(Some(0.05))
  let volatility = @quotes.SimpleQuote::new(Some(0.3))
  let dividends : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividends.link_to(
    Some(
      @yield.FlatForward::with_settlement_days(
        0,
        calendar,
        @quotes.quote_handle(dividend_rate),
        dc,
      ),
    ),
  )
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(
      @yield.FlatForward::with_settlement_days(
        0,
        calendar,
        @quotes.quote_handle(risk_free_rate),
        dc,
      ),
    ),
  )
  let black_vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  black_vol.link_to(
    Some(
      @equityfx.BlackConstantVol::with_settlement_days_quote(
        0,
        calendar,
        @quotes.quote_handle(volatility),
        dc,
      ),
    ),
  )
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividends,
    risk_free,
    black_vol,
  )
  { process, spot, dividend_rate, risk_free_rate, volatility, }
}

///|
fn cliquet_option(
  option_type : @valuation.OptionType,
  moneyness : Double,
  today : @time.Date,
  months : Int32,
  years : Int32,
) -> @options.CliquetOption raise @base.QlError {
  cliquet_option_until(
    option_type,
    moneyness,
    today,
    today.add_days(years * 365),
    months,
  )
}

///|
fn cliquet_option_until(
  option_type : @valuation.OptionType,
  moneyness : Double,
  today : @time.Date,
  maturity : @time.Date,
  months : Int32,
) -> @options.CliquetOption raise @base.QlError {
  let exercise = @valuation.EuropeanExercise::new(maturity)
  let payoff = @instruments.PercentageStrikePayoff::new(option_type, moneyness)
  let period = @time.Period::new(months, @time.Months)
  let reset_dates = []
  let mut date = today.add_period(period)
  while date < maturity {
    reset_dates.push(date)
    date = date.add_period(period)
  }
  @options.CliquetOption::new(payoff, exercise, reset_dates)
}

///|
fn cliquet_engine(
  process : @equity.GeneralizedBlackScholesProcess,
  performance : Bool,
) -> &@options.CliquetOptionEngine raise @base.QlError {
  if performance {
    let engine : &@options.CliquetOptionEngine = @cliquet.AnalyticPerformanceEngine::new(
      process,
    )
    engine
  } else {
    let engine : &@options.CliquetOptionEngine = @cliquet.AnalyticCliquetEngine::new(
      process,
    )
    engine
  }
}

///|
fn cliquet_greek_value(
  engine : &@options.CliquetOptionEngine,
  name : String,
) -> Double {
  let results = @options.CliquetOptionEngine::core(engine).get_results()
  match name {
    "delta" => results.greeks.delta.unwrap()
    "gamma" => results.greeks.gamma.unwrap()
    "theta" => results.greeks.theta.unwrap()
    "rho" => results.greeks.rho.unwrap()
    "divRho" => results.greeks.dividend_rho.unwrap()
    _ => results.greeks.vega.unwrap()
  }
}

///|
fn test_cliquet_greeks(performance : Bool) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = cliquet_test_market(today)
    let types = [@valuation.Call, @valuation.Put]
    let moneyness_values = [0.9, 1.0, 1.1]
    let dividend_rates = [0.04, 0.05, 0.06]
    let risk_free_rates = [0.01, 0.05, 0.15]
    let volatilities = [0.11, 0.5, 1.2]
    let maturities = [1, 2]
    let periods = [6, 3]
    for option_type in types {
      for moneyness in moneyness_values {
        for years in maturities {
          for months in periods {
            let option = cliquet_option(
              option_type, moneyness, today, months, years,
            )
            let engine = cliquet_engine(market.process, performance)
            option.set_pricing_engine(engine)
            for q in dividend_rates {
              for r in risk_free_rates {
                for volatility in volatilities {
                  market.spot.set_value(100.0)
                  market.dividend_rate.set_value(q)
                  market.risk_free_rate.set_value(r)
                  market.volatility.set_value(volatility)
                  let price = @valuation.Instrument::npv(option)
                  if price > 100.0 * 1.0e-5 {
                    let calculated = Map([
                      ("delta", cliquet_greek_value(engine, "delta")),
                      ("gamma", cliquet_greek_value(engine, "gamma")),
                      ("theta", cliquet_greek_value(engine, "theta")),
                      ("rho", cliquet_greek_value(engine, "rho")),
                      ("divRho", cliquet_greek_value(engine, "divRho")),
                      ("vega", cliquet_greek_value(engine, "vega")),
                    ])
                    let du = 100.0 * 1.0e-4
                    market.spot.set_value(100.0 + du)
                    let value_up = @valuation.Instrument::npv(option)
                    let delta_up = cliquet_greek_value(engine, "delta")
                    market.spot.set_value(100.0 - du)
                    let value_down = @valuation.Instrument::npv(option)
                    let delta_down = cliquet_greek_value(engine, "delta")
                    market.spot.set_value(100.0)
                    let expected_delta = (value_up - value_down) / (2.0 * du)
                    let expected_gamma = (delta_up - delta_down) / (2.0 * du)
                    let dr = r * 1.0e-4
                    market.risk_free_rate.set_value(r + dr)
                    let value_up = @valuation.Instrument::npv(option)
                    market.risk_free_rate.set_value(r - dr)
                    let value_down = @valuation.Instrument::npv(option)
                    market.risk_free_rate.set_value(r)
                    let expected_rho = (value_up - value_down) / (2.0 * dr)
                    let dq = q * 1.0e-4
                    market.dividend_rate.set_value(q + dq)
                    let value_up = @valuation.Instrument::npv(option)
                    market.dividend_rate.set_value(q - dq)
                    let value_down = @valuation.Instrument::npv(option)
                    market.dividend_rate.set_value(q)
                    let expected_dividend_rho = (value_up - value_down) /
                      (2.0 * dq)
                    let dv = volatility * 1.0e-4
                    market.volatility.set_value(volatility + dv)
                    let value_up = @valuation.Instrument::npv(option)
                    market.volatility.set_value(volatility - dv)
                    let value_down = @valuation.Instrument::npv(option)
                    market.volatility.set_value(volatility)
                    let expected_vega = (value_up - value_down) / (2.0 * dv)
                    let dtime = @daycounters.Actual360::new()
                      .to_day_counter()
                      .year_fraction(today.sub_days(1), today.add_days(1))
                    @observe.Settings::set(
                      evaluation_date=Some(today.sub_days(1)),
                    )
                    let value_down = @valuation.Instrument::npv(option)
                    @observe.Settings::set(
                      evaluation_date=Some(today.add_days(1)),
                    )
                    let value_up = @valuation.Instrument::npv(option)
                    @observe.Settings::set(evaluation_date=Some(today))
                    let expected_theta = (value_up - value_down) / dtime
                    let expected = Map([
                      ("delta", expected_delta),
                      ("gamma", expected_gamma),
                      ("rho", expected_rho),
                      ("divRho", expected_dividend_rho),
                      ("vega", expected_vega),
                      ("theta", expected_theta),
                    ])
                    for
                      name in [
                        "delta", "gamma", "theta", "rho", "divRho", "vega",
                      ] {
                      let error = (expected[name] - calculated[name]).abs() /
                        100.0
                      if error > 1.0e-5 {
                        println(
                          name +
                          " " +
                          expected[name].to_string() +
                          " " +
                          calculated[name].to_string(),
                        )
                      }
                      assert_true(error <= 1.0e-5)
                    }
                  }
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
test "cliquetoption.cpp::testValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = cliquet_test_market(today)
    market.spot.set_value(60.0)
    market.dividend_rate.set_value(0.04)
    market.risk_free_rate.set_value(0.08)
    market.volatility.set_value(0.3)
    let option = @options.CliquetOption::new(
      @instruments.PercentageStrikePayoff::new(@valuation.Call, 1.1),
      @valuation.EuropeanExercise::new(today.add_days(360)),
      [today.add_days(90)],
    )
    let engine : &@options.CliquetOptionEngine = AnalyticCliquetEngine::new(
      market.process,
    )
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      4.4064,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "cliquetoption.cpp::testGreeks" {
  test_cliquet_greeks(false)
}

///|
test "cliquetoption.cpp::testPerformanceGreeks" {
  test_cliquet_greeks(true)
}

///|
test "cliquetoption.cpp::testMcPerformance" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = cliquet_test_market(today)
    let types = [@valuation.Call, @valuation.Put]
    let moneyness_values = [0.9, 1.1]
    let dividend_rates = [0.04, 0.06]
    let risk_free_rates = [0.01, 0.1]
    let volatilities = [0.1, 0.9]
    let maturities = [2, 4]
    let periods = [6, 3]
    for option_type in types {
      for moneyness in moneyness_values {
        for years in maturities {
          for months in periods {
            let tenor = @time.Period::new(months, @time.Months)
            let option = cliquet_option_until(
              option_type,
              moneyness,
              today,
              today.add_period(tenor.multiply(years)),
              months,
            )
            let analytic : &@options.CliquetOptionEngine = @cliquet.AnalyticPerformanceEngine::new(
              market.process,
            )
            let mc = @cliquet.MakeMCPerformanceEngine::new(market.process)
              .with_brownian_bridge()
              .with_absolute_tolerance(5.0e-3)
              .with_seed(42)
              .build()
            for q in dividend_rates {
              for r in risk_free_rates {
                for volatility in volatilities {
                  market.spot.set_value(100.0)
                  market.dividend_rate.set_value(q)
                  market.risk_free_rate.set_value(r)
                  market.volatility.set_value(volatility)
                  option.set_pricing_engine(analytic)
                  let reference = @valuation.Instrument::npv(option)
                  let mc_engine : &@options.CliquetOptionEngine = mc
                  option.set_pricing_engine(mc_engine)
                  let value = @valuation.Instrument::npv(option)
                  assert_true((reference - value).abs() <= 1.5e-2)
                }
              }
            }
          }
        }
      }
    }
  })
}
