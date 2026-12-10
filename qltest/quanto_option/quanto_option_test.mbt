// Ported from QuantLib v1.44 test-suite/quantooption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
struct QuantoTestMarket {
  spot : @quotes.SimpleQuote
  dividend_rate : @quotes.SimpleQuote
  domestic_rate : @quotes.SimpleQuote
  foreign_rate : @quotes.SimpleQuote
  volatility : @quotes.SimpleQuote
  fx_volatility : @quotes.SimpleQuote
  correlation : @quotes.SimpleQuote
  process : @equity.GeneralizedBlackScholesProcess
  foreign_curve : &@yield.YieldTermStructure
  fx_vol_curve : &@equityfx.BlackVolTermStructure
}

///|
fn quanto_test_market(
  today : @time.Date,
  spot_value : Double,
  dividend_rate_value : Double,
  domestic_rate_value : Double,
  volatility_value : Double,
  foreign_rate_value : Double,
  fx_volatility_value : Double,
  correlation_value : Double,
  day_counter : @time.DayCounter,
) -> QuantoTestMarket raise {
  let spot = @quotes.SimpleQuote::new(Some(spot_value))
  let dividend_rate = @quotes.SimpleQuote::new(Some(dividend_rate_value))
  let domestic_rate = @quotes.SimpleQuote::new(Some(domestic_rate_value))
  let foreign_rate = @quotes.SimpleQuote::new(Some(foreign_rate_value))
  let volatility = @quotes.SimpleQuote::new(Some(volatility_value))
  let fx_volatility = @quotes.SimpleQuote::new(Some(fx_volatility_value))
  let correlation = @quotes.SimpleQuote::new(Some(correlation_value))
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let _ = today
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
    0,
    calendar,
    @quotes.quote_handle(dividend_rate),
    day_counter,
  )
  let domestic_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
    0,
    calendar,
    @quotes.quote_handle(domestic_rate),
    day_counter,
  )
  let foreign_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
    0,
    calendar,
    @quotes.quote_handle(foreign_rate),
    day_counter,
  )
  let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_settlement_days_quote(
    0,
    calendar,
    @quotes.quote_handle(volatility),
    day_counter,
  )
  let fx_vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_settlement_days_quote(
    0,
    calendar,
    @quotes.quote_handle(fx_volatility),
    day_counter,
  )
  let dividend_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  dividend_handle.link_to(Some(dividend_curve))
  let domestic_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  domestic_handle.link_to(Some(domestic_curve))
  let vol_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  vol_handle.link_to(Some(volatility_curve))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_handle,
    domestic_handle,
    vol_handle,
  )
  {
    spot,
    dividend_rate,
    domestic_rate,
    foreign_rate,
    volatility,
    fx_volatility,
    correlation,
    process,
    foreign_curve,
    fx_vol_curve,
  }
}

///|
fn quanto_test_rate_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn quanto_test_vol_handle(
  curve : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn quanto_test_forward_engine(
  market : QuantoTestMarket,
) -> @quanto.QuantoEngine[
  @options.ForwardOptionArguments[@valuation.OptionArguments],
] raise {
  @quanto.QuantoEngine::new(
    market.process,
    quanto_test_rate_handle(market.foreign_curve),
    quanto_test_vol_handle(market.fx_vol_curve),
    @quotes.quote_handle(market.correlation),
    process => {
      @forward.ForwardVanillaEngine::new(process, make_original_engine=shifted => {
        @vanilla_analytic.AnalyticEuropeanEngine::new(shifted)
      })
    },
    engine => @options.ForwardVanillaOptionEngine::core(engine),
  )
}

///|
fn quanto_test_forward_performance_engine(
  market : QuantoTestMarket,
) -> @quanto.QuantoEngine[
  @options.ForwardOptionArguments[@valuation.OptionArguments],
] raise {
  @quanto.QuantoEngine::new(
    market.process,
    quanto_test_rate_handle(market.foreign_curve),
    quanto_test_vol_handle(market.fx_vol_curve),
    @quotes.quote_handle(market.correlation),
    process => {
      @forward.ForwardPerformanceVanillaEngine::new(process, make_original_engine=shifted => {
        @vanilla_analytic.AnalyticEuropeanEngine::new(shifted)
      })
    },
    engine => @options.ForwardVanillaOptionEngine::core(engine),
  )
}

///|
test "quantooption.cpp::testForwardValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let cases = [
      (@valuation.Call, 0.0, 0.5, 5.3280 / 1.5),
      (@valuation.Put, 0.0, 0.5, 8.1636),
      (@valuation.Call, 0.25, 0.5, 2.0171),
      (@valuation.Put, 0.25, 0.5, 6.7296),
    ]
    for (kind, reset_fraction, term, expected) in cases {
      let market = quanto_test_market(
        today, 100.0, 0.04, 0.08, 0.2, 0.05, 0.1, 0.3, dc,
      )
      let exercise = @valuation.EuropeanExercise::new(
        today.add_days((term * 360.0).to_int()),
      )
      let option = @options.QuantoForwardVanillaOption::new(
        1.05,
        today.add_days((reset_fraction * 360.0).to_int()),
        @instruments.PlainVanillaPayoff::new(kind, 0.0),
        exercise,
      )
      option.set_pricing_engine(quanto_test_forward_engine(market))
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "quantooption.cpp::testForwardPerformanceValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let cases = [
      (@valuation.Call, 0.0, 0.5, 5.3280 / 150.0),
      (@valuation.Put, 0.0, 0.5, 0.0816),
      (@valuation.Call, 0.25, 0.5, 0.0201),
      (@valuation.Put, 0.25, 0.5, 0.0672),
    ]
    for (kind, reset_fraction, term, expected) in cases {
      let market = quanto_test_market(
        today, 100.0, 0.04, 0.08, 0.2, 0.05, 0.1, 0.3, dc,
      )
      let exercise = @valuation.EuropeanExercise::new(
        today.add_days((term * 360.0).to_int()),
      )
      let option = @options.QuantoForwardVanillaOption::new(
        1.05,
        today.add_days((reset_fraction * 360.0).to_int()),
        @instruments.PlainVanillaPayoff::new(kind, 0.0),
        exercise,
      )
      option.set_pricing_engine(quanto_test_forward_performance_engine(market))
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "quantooption.cpp::testForwardGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let market = quanto_test_market(
      today, 100.0, 0.04, 0.01, 0.11, 0.01, 0.11, 0.1, dc,
    )
    let types = [@valuation.Call, @valuation.Put]
    let moneynesses = [0.9, 1.0, 1.1]
    let underlyings = [100.0]
    let dividend_rates = [0.04, 0.05]
    let risk_free_rates = [0.01, 0.05, 0.15]
    let lengths = [2]
    let start_months = [6, 9]
    let volatilities = [0.11, 1.20]
    let correlations = [0.10, 0.90]
    let scale = 100.0
    let tolerance = 1.0e-5 * scale
    for option_type in types {
      for moneyness in moneynesses {
        for length in lengths {
          let expiry = today.add_period(@time.Period::new(length, @time.Years))
          let exercise = @valuation.EuropeanExercise::new(expiry)
          for start_month in start_months {
            let reset = today.add_period(
              @time.Period::new(start_month, @time.Months),
            )
            let option = @options.QuantoForwardVanillaOption::new(
              moneyness,
              reset,
              @instruments.PlainVanillaPayoff::new(option_type, 0.0),
              exercise,
            )
            let engine = quanto_test_forward_engine(market)
            option.set_pricing_engine(engine)
            for underlying in underlyings {
              for dividend_rate in dividend_rates {
                for risk_free_rate in risk_free_rates {
                  for volatility in volatilities {
                    for foreign_rate in risk_free_rates {
                      for fx_volatility in volatilities {
                        for correlation in correlations {
                          market.spot.set_value(underlying)
                          market.dividend_rate.set_value(dividend_rate)
                          market.domestic_rate.set_value(risk_free_rate)
                          market.volatility.set_value(volatility)
                          market.foreign_rate.set_value(foreign_rate)
                          market.fx_volatility.set_value(fx_volatility)
                          market.correlation.set_value(correlation)

                          let value = @valuation.Instrument::npv(option)
                          let results = @options.QuantoForwardVanillaOptionEngine::core(
                              engine,
                            ).get_results().base_results
                          let calculated_delta = results.greeks.delta.unwrap()
                          let calculated_gamma = results.greeks.gamma.unwrap()
                          let calculated_theta = results.greeks.theta.unwrap()
                          let calculated_rho = results.greeks.rho.unwrap()
                          let calculated_dividend_rho = results.greeks.dividend_rho.unwrap()
                          let calculated_vega = results.greeks.vega.unwrap()
                          let calculated_qrho = option.qrho()
                          let calculated_qvega = option.qvega()
                          let calculated_qlambda = option.qlambda()

                          if value > underlying * 1.0e-5 {
                            let spot_step = underlying * 1.0e-4
                            market.spot.set_value(underlying + spot_step)
                            let value_up = @valuation.Instrument::npv(option)
                            let delta_up = @options.QuantoForwardVanillaOptionEngine::core(
                              engine,
                            ).get_results().base_results.greeks.delta.unwrap()
                            market.spot.set_value(underlying - spot_step)
                            let value_down = @valuation.Instrument::npv(option)
                            let delta_down = @options.QuantoForwardVanillaOptionEngine::core(
                              engine,
                            ).get_results().base_results.greeks.delta.unwrap()
                            market.spot.set_value(underlying)
                            let expected_delta = (value_up - value_down) /
                              (2.0 * spot_step)
                            let expected_gamma = (delta_up - delta_down) /
                              (2.0 * spot_step)

                            let rate_step = risk_free_rate * 1.0e-4
                            market.domestic_rate.set_value(
                              risk_free_rate + rate_step,
                            )
                            let value_up = @valuation.Instrument::npv(option)
                            market.domestic_rate.set_value(
                              risk_free_rate - rate_step,
                            )
                            let value_down = @valuation.Instrument::npv(option)
                            market.domestic_rate.set_value(risk_free_rate)
                            let expected_rho = (value_up - value_down) /
                              (2.0 * rate_step)

                            let dividend_step = dividend_rate * 1.0e-4
                            market.dividend_rate.set_value(
                              dividend_rate + dividend_step,
                            )
                            let value_up = @valuation.Instrument::npv(option)
                            market.dividend_rate.set_value(
                              dividend_rate - dividend_step,
                            )
                            let value_down = @valuation.Instrument::npv(option)
                            market.dividend_rate.set_value(dividend_rate)
                            let expected_dividend_rho = (value_up - value_down) /
                              (2.0 * dividend_step)

                            let volatility_step = volatility * 1.0e-4
                            market.volatility.set_value(
                              volatility + volatility_step,
                            )
                            let value_up = @valuation.Instrument::npv(option)
                            market.volatility.set_value(
                              volatility - volatility_step,
                            )
                            let value_down = @valuation.Instrument::npv(option)
                            market.volatility.set_value(volatility)
                            let expected_vega = (value_up - value_down) /
                              (2.0 * volatility_step)

                            let foreign_step = foreign_rate * 1.0e-4
                            market.foreign_rate.set_value(
                              foreign_rate + foreign_step,
                            )
                            let value_up = @valuation.Instrument::npv(option)
                            market.foreign_rate.set_value(
                              foreign_rate - foreign_step,
                            )
                            let value_down = @valuation.Instrument::npv(option)
                            market.foreign_rate.set_value(foreign_rate)
                            let expected_qrho = (value_up - value_down) /
                              (2.0 * foreign_step)

                            let fx_volatility_step = fx_volatility * 1.0e-4
                            market.fx_volatility.set_value(
                              fx_volatility + fx_volatility_step,
                            )
                            let value_up = @valuation.Instrument::npv(option)
                            market.fx_volatility.set_value(
                              fx_volatility - fx_volatility_step,
                            )
                            let value_down = @valuation.Instrument::npv(option)
                            market.fx_volatility.set_value(fx_volatility)
                            let expected_qvega = (value_up - value_down) /
                              (2.0 * fx_volatility_step)

                            let correlation_step = correlation * 1.0e-4
                            market.correlation.set_value(
                              correlation + correlation_step,
                            )
                            let value_up = @valuation.Instrument::npv(option)
                            market.correlation.set_value(
                              correlation - correlation_step,
                            )
                            let value_down = @valuation.Instrument::npv(option)
                            market.correlation.set_value(correlation)
                            let expected_qlambda = (value_up - value_down) /
                              (2.0 * correlation_step)

                            let before = today.sub_days(1)
                            let after = today.add_days(1)
                            @observe.Settings::set(evaluation_date=Some(before))
                            let value_before = @valuation.Instrument::npv(
                              option,
                            )
                            @observe.Settings::set(evaluation_date=Some(after))
                            let value_after = @valuation.Instrument::npv(option)
                            @observe.Settings::set(evaluation_date=Some(today))
                            let expected_theta = (value_after - value_before) /
                              dc.year_fraction(before, after)

                            @testkit.assert_golden(
                              calculated_delta,
                              expected_delta,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_gamma,
                              expected_gamma,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_theta,
                              expected_theta,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_rho,
                              expected_rho,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_dividend_rho,
                              expected_dividend_rho,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_vega,
                              expected_vega,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_qrho,
                              expected_qrho,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_qvega,
                              expected_qvega,
                              atol=tolerance,
                              rtol=0.0,
                            )
                            @testkit.assert_golden(
                              calculated_qlambda,
                              expected_qlambda,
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
            }
          }
        }
      }
    }
  })
}

///|
test "quantooption.cpp::testBarrierValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let cases = [
      (@instruments.DownOut, 95.0, 3.0, @valuation.Call, 90.0, 8.247, 0.5),
      (@instruments.DownOut, 95.0, 3.0, @valuation.Put, 90.0, 2.274, 0.5),
      (@instruments.DownIn, 95.0, 0.0, @valuation.Put, 90.0, 2.85, 0.5),
    ]
    for
      (barrier_type, barrier, rebate, option_type, strike, expected, tolerance) in cases {
      let market = quanto_test_market(
        today, 100.0, 0.04, 0.0212, 0.25, 0.05, 0.2, 0.3, dc,
      )
      let engine = @quanto.QuantoEngine::new(
        market.process,
        quanto_test_rate_handle(market.foreign_curve),
        quanto_test_vol_handle(market.fx_vol_curve),
        @quotes.quote_handle(market.correlation),
        process => @barrier.AnalyticBarrierEngine::new(process),
        concrete => @options.BarrierOptionEngine::core(concrete),
      )
      let option = @options.QuantoBarrierOption::new(
        barrier_type,
        barrier,
        rebate,
        @instruments.PlainVanillaPayoff::new(option_type, strike),
        @valuation.EuropeanExercise::new(today.add_days(180)),
      )
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "quantooption.cpp::testDoubleBarrierValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let cases = [
      (
        @instruments.KnockOut,
        50.0,
        150.0,
        @valuation.Call,
        100.0,
        0.25,
        0.15,
        3.4623,
      ),
      (
        @instruments.KnockOut,
        90.0,
        110.0,
        @valuation.Call,
        100.0,
        0.50,
        0.15,
        0.5236,
      ),
      (
        @instruments.KnockOut,
        90.0,
        110.0,
        @valuation.Put,
        100.0,
        0.25,
        0.15,
        1.1320,
      ),
      (
        @instruments.KnockIn,
        80.0,
        120.0,
        @valuation.Call,
        102.0,
        0.25,
        0.25,
        2.6313,
      ),
      (
        @instruments.KnockIn,
        80.0,
        120.0,
        @valuation.Call,
        102.0,
        0.50,
        0.15,
        1.9305,
      ),
    ]
    for
      (
        barrier_type,
        lower,
        upper,
        option_type,
        strike,
        term,
        volatility,
        expected,
      ) in cases {
      let market = quanto_test_market(
        today, 100.0, 0.0, 0.1, volatility, 0.05, 0.2, 0.3, dc,
      )
      let quanto_curve = @quanto_ts.QuantoTermStructure::new(
        market.process.dividend_yield(),
        market.process.risk_free_rate(),
        quanto_test_rate_handle(market.foreign_curve),
        market.process.black_volatility(),
        strike,
        quanto_test_vol_handle(market.fx_vol_curve),
        1.0,
        @quotes.Quote::value(market.correlation),
      )
      let adjusted_dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      adjusted_dividend.link_to(Some(quanto_curve))
      let adjusted_process = @equity.GeneralizedBlackScholesProcess::new(
        market.process.state_variable(),
        adjusted_dividend,
        market.process.risk_free_rate(),
        market.process.black_volatility(),
      )
      let option = @options.DoubleBarrierOption::new(
        barrier_type,
        lower,
        upper,
        0.0,
        @instruments.PlainVanillaPayoff::new(option_type, strike),
        @valuation.EuropeanExercise::new(
          today.add_days((term * 360.0).to_int()),
        ),
      )
      option.set_pricing_engine(
        @barrier.AnalyticDoubleBarrierEngine::new(adjusted_process),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}
