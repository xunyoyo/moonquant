// Ported from QuantLib v1.44 test-suite/dividendoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2007 StatPro Italia srl

///|
struct DividendTestMarket {
  spot : @quotes.SimpleQuote
  dividend_rate : @quotes.SimpleQuote
  risk_free_rate : @quotes.SimpleQuote
  volatility : @quotes.SimpleQuote
  process : @equity.GeneralizedBlackScholesProcess
}

///|
fn DividendTestMarket::new(
  today : @time.Date,
  day_counter : @time.DayCounter,
  spot_value : Double,
  dividend_rate_value : Double,
  risk_free_rate_value : Double,
  volatility_value : Double,
) -> DividendTestMarket raise {
  let spot = @quotes.SimpleQuote::new(Some(spot_value))
  let dividend_rate = @quotes.SimpleQuote::new(Some(dividend_rate_value))
  let risk_free_rate = @quotes.SimpleQuote::new(Some(risk_free_rate_value))
  let volatility = @quotes.SimpleQuote::new(Some(volatility_value))
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    @quotes.quote_handle(dividend_rate),
    day_counter~,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    @quotes.quote_handle(risk_free_rate),
    day_counter~,
  )
  let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(volatility),
    day_counter,
  )
  let dividend_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  dividend_handle.link_to(Some(dividend_curve))
  let risk_free_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  risk_free_handle.link_to(Some(risk_free_curve))
  let volatility_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  volatility_handle.link_to(Some(volatility_curve))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_handle,
    risk_free_handle,
    volatility_handle,
  )
  { spot, dividend_rate, risk_free_rate, volatility, process, }
}

///|
fn dividend_test_months(today : @time.Date, months : Int32) -> @time.Date raise {
  today.add_period(@time.Period::new(months, @time.Months))
}

///|
fn dividend_test_option(
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
  engine : &@instruments.OneAssetOptionEngine,
) -> @options.VanillaOption raise {
  let option = @options.VanillaOption::new(payoff, exercise)
  option.set_pricing_engine(engine)
  option
}

///|
fn dividend_test_fd_engine(
  process : @equity.GeneralizedBlackScholesProcess,
  dates : Array[@time.Date],
  amounts : Array[Double],
  model : CashDividendModel,
  t_grid : Int32,
  x_grid : Int32,
) -> FdBlackScholesVanillaEngine raise {
  MakeFdBlackScholesVanillaEngine::new(process)
  .withTGrid(t_grid)
  .withXGrid(x_grid)
  .withCashDividends(dates, amounts)
  .withCashDividendModel(model)
  .build()
}

///|
fn dividend_test_degenerate(
  today : @time.Date,
  exercise : &@valuation.Exercise,
  model : CashDividendModel,
) -> Unit raise {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let market = DividendTestMarket::new(
    today, day_counter, 54.625, 0.0, 0.052706, 0.282922,
  )
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 55.0)
  let reference_option = dividend_test_option(
    payoff,
    exercise,
    dividend_test_fd_engine(market.process, [], [], model, 100, 300),
  )
  let reference = @valuation.Instrument::npv(reference_option)
  for count in 0..<=6 {
    let dates : Array[@time.Date] = []
    let amounts : Array[Double] = []
    for index in 1..<=count {
      dates.push(today.add_days(index))
      amounts.push(0.0)
    }
    let option = dividend_test_option(
      payoff,
      exercise,
      dividend_test_fd_engine(market.process, dates, amounts, model, 100, 300),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      reference,
      atol=1.0e-6,
      rtol=0.0,
    )
  }
}

///|
fn dividend_test_compare_american_cash_models(
  today : @time.Date,
  dividend_date : @time.Date,
  option_type : @valuation.OptionType,
) -> Unit raise {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let market = DividendTestMarket::new(
    today, day_counter, 100.0, 0.05, 0.15, 0.3,
  )
  let expiry = dividend_test_months(today, 18)
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, 95.0)
  let exercise = @valuation.AmericanExercise::from_latest(expiry)
  let dates = [dividend_date]
  let amounts = [5.0]
  let escrowed_option = dividend_test_option(
    payoff,
    exercise,
    dividend_test_fd_engine(market.process, dates, amounts, Escrowed, 100, 400),
  )
  let escrowed_value = @valuation.Instrument::npv(escrowed_option)
  let first_period = day_counter.year_fraction(today, dividend_date)
  let maturity_time = day_counter.year_fraction(today, expiry)
  let adjusted_volatility = ((
    0.3 * 0.3 * first_period * ((100.0 - 5.0) / 100.0) * ((100.0 - 5.0) / 100.0) +
    0.3 * 0.3 * (maturity_time - first_period)
  ) /
  maturity_time).sqrt()
  market.volatility.set_value(adjusted_volatility)
  let spot_option = dividend_test_option(
    payoff,
    exercise,
    dividend_test_fd_engine(market.process, dates, amounts, Spot, 100, 400),
  )
  @testkit.assert_golden(
    @valuation.Instrument::npv(spot_option),
    escrowed_value,
    atol=0.1,
    rtol=0.0,
  )
}

///|
test "dividendoption.cpp::testEuropeanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let market = DividendTestMarket::new(
      today, day_counter, 100.0, 0.0, 0.01, 0.05,
    )
    let reference_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(
      market.process,
    )
    let types = [@valuation.Call, @valuation.Put]
    let strikes = [50.0, 99.5, 100.0, 100.5, 150.0]
    let lengths = [1, 2]
    let q_rates = [0.0, 0.1, 0.3]
    let r_rates = [0.01, 0.05, 0.15]
    let vols = [0.05, 0.2, 0.7]
    for option_type in types {
      for strike in strikes {
        for length in lengths {
          let exercise_date = today.add_period(
            @time.Period::new(length, @time.Years),
          )
          let exercise = @valuation.EuropeanExercise::new(exercise_date)
          let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
          let dates : Array[@time.Date] = []
          let amounts : Array[Double] = []
          for index in 0..<(length * 2) {
            let date = dividend_test_months(today, 3 + 6 * index)
            if date < exercise_date {
              dates.push(date)
              amounts.push(0.0)
            }
          }
          let schedule = @core.dividend_vector(dates[:], amounts[:])
          let dividend_engine = @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
            market.process,
            schedule,
          )
          let option = dividend_test_option(payoff, exercise, dividend_engine)
          let after_maturity_engine = @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
            market.process,
            @core.dividend_vector(
              [exercise_date.add_period(@time.Period::new(6, @time.Months))][:],
              [1.0][:],
            ),
          )
          let after_maturity_option = dividend_test_option(
            payoff, exercise, after_maturity_engine,
          )
          for q in q_rates {
            for r in r_rates {
              for volatility in vols {
                market.dividend_rate.set_value(q)
                market.risk_free_rate.set_value(r)
                market.volatility.set_value(volatility)
                let expected = @valuation.Instrument::npv(
                  dividend_test_option(payoff, exercise, reference_engine),
                )
                @testkit.assert_golden(
                  @valuation.Instrument::npv(option),
                  expected,
                  atol=1.0e-5,
                  rtol=0.0,
                )
                @testkit.assert_golden(
                  @valuation.Instrument::npv(after_maturity_option),
                  expected,
                  atol=1.0e-5,
                  rtol=0.0,
                )
              }
            }
          }
        }
      }
    }
  })
}

///|
test "dividendoption.cpp::testEuropeanKnownValue" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let market = DividendTestMarket::new(
      today, day_counter, 40.0, 0.0, 0.09, 0.3,
    )
    let expiry = today.add_days(180)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 40.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let dates = [today.add_days(60), today.add_days(150)]
    let schedule = @core.dividend_vector(dates[:], [0.5, 0.5][:])
    let engine = @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
      market.process,
      schedule,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(dividend_test_option(payoff, exercise, engine)),
      3.67,
      atol=1.0e-2,
      rtol=0.0,
    )
  })
}

///|
test "dividendoption.cpp::testEuropeanStartLimit" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let market = DividendTestMarket::new(
      today, day_counter, 100.0, 0.0, 0.01, 0.05,
    )
    let reference_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(
      market.process,
    )
    let types = [@valuation.Call, @valuation.Put]
    let strikes = [50.0, 99.5, 100.0, 100.5, 150.0]
    let lengths = [1, 2]
    let q_rates = [0.0, 0.1, 0.3]
    let r_rates = [0.01, 0.05, 0.15]
    let vols = [0.05, 0.2, 0.7]
    for option_type in types {
      for strike in strikes {
        for length in lengths {
          let expiry = today.add_period(@time.Period::new(length, @time.Years))
          let exercise = @valuation.EuropeanExercise::new(expiry)
          let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
          let schedule = @core.dividend_vector([today][:], [10.0][:])
          let engine = @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
            market.process,
            schedule,
          )
          let option = dividend_test_option(payoff, exercise, engine)
          let reference = dividend_test_option(
            payoff, exercise, reference_engine,
          )
          for q in q_rates {
            for r in r_rates {
              for volatility in vols {
                market.spot.set_value(100.0)
                market.dividend_rate.set_value(q)
                market.risk_free_rate.set_value(r)
                market.volatility.set_value(volatility)
                let calculated = @valuation.Instrument::npv(option)
                market.spot.set_value(90.0)
                let expected = @valuation.Instrument::npv(reference)
                @testkit.assert_golden(
                  calculated,
                  expected,
                  atol=1.0e-5,
                  rtol=0.0,
                )
              }
            }
          }
        }
      }
    }
  })
}

///|
test "dividendoption.cpp::testFdEuropeanDegenerate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2005, 2, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = @valuation.EuropeanExercise::new(
      @time.Date::new(2005, 4, 13),
    )
    dividend_test_degenerate(today, exercise, Spot)
    dividend_test_degenerate(today, exercise, Escrowed)
  })
}

///|
test "dividendoption.cpp::testFdAmericanDegenerate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2005, 2, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = @valuation.AmericanExercise::from_latest(
      @time.Date::new(2005, 4, 13),
    )
    dividend_test_degenerate(today, exercise, Spot)
    dividend_test_degenerate(today, exercise, Escrowed)
  })
}

///|
test "dividendoption.cpp::testFdAmericanWithDividendToday" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2005, 2, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let market = DividendTestMarket::new(
      today, day_counter, 54.625, 0.0, 0.0, 0.282922,
    )
    let expiry = @time.Date::new(2005, 4, 13)
    let exercise = @valuation.AmericanExercise::from_latest(expiry)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 55.0)
    let spot_option = dividend_test_option(
      payoff,
      exercise,
      dividend_test_fd_engine(market.process, [today], [1.0], Spot, 50, 400),
    )
    let spot_value = @valuation.Instrument::npv(spot_option)
    let theta_error = european_test_error_message(fn() {
      spot_option.option.theta()
    })
    assert_true(!theta_error.is_empty())

    let european_exercise = @valuation.EuropeanExercise::new(expiry)
    let analytic_option = dividend_test_option(
      payoff,
      european_exercise,
      @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
        market.process,
        @core.dividend_vector([today][:], [1.0][:]),
      ),
    )
    @testkit.assert_golden(
      spot_value,
      @valuation.Instrument::npv(analytic_option),
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "dividendoption.cpp::testAmericanOptionsWithEscrowedDividends" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 10, 26)
    @observe.Settings::set(evaluation_date=Some(today))
    let dates = [
      today,
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2027, 1, 1),
      dividend_test_months(today, 18),
    ]
    for option_type in [@valuation.Call, @valuation.Put] {
      for dividend_date in dates {
        dividend_test_compare_american_cash_models(
          today, dividend_date, option_type,
        )
      }
    }
  })
}

///|
test "dividendoption.cpp::testCashDividendEuropeanEngine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let risk_free_curve = @yield.InterpolatedZeroCurve::new(
      [
        today,
        @time.Date::new(2024, 5, 1),
        @time.Date::new(2024, 11, 1),
        @time.Date::new(2027, 1, 1),
      ],
      [0.3, 0.15, 0.1, 0.15],
      day_counter,
    )
    let dividend_curve = @yield.InterpolatedZeroCurve::new(
      [
        today,
        @time.Date::new(2024, 5, 1),
        @time.Date::new(2025, 11, 1),
        @time.Date::new(2027, 1, 1),
      ],
      [0.05, 0.03, 0.1, 0.05],
      day_counter,
    )
    let volatility_curve = @equityfx.BlackVarianceCurve::new(
      today,
      [
        @time.Date::new(2024, 1, 2),
        @time.Date::new(2024, 7, 1),
        @time.Date::new(2024, 8, 1),
        @time.Date::new(2027, 1, 1),
      ],
      [0.3, 0.4, 0.42, 0.5],
      day_counter,
    )
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    risk_free.link_to(Some(risk_free_curve))
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend.link_to(Some(dividend_curve))
    let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility.link_to(Some(volatility_curve))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      dividend,
      risk_free,
      volatility,
    )
    let dates = [
      @time.Date::new(2024, 4, 1),
      @time.Date::new(2024, 11, 1),
      @time.Date::new(2024, 10, 1),
      @time.Date::new(2026, 4, 1),
      @time.Date::new(2028, 3, 27),
      @time.Date::new(2023, 10, 1),
    ]
    let amounts = [4.0, 10.0, 2.0, 5.0, 25.0, 15.0]
    let schedule = @core.dividend_vector(dates[:], amounts[:])
    for model in [@vanilla_pde_lattice.Spot, @vanilla_pde_lattice.Escrowed] {
      let fd_engine = dividend_test_fd_engine(
        process, dates, amounts, model, 100, 800,
      )
      let cash_engine = @vanilla_analytic.CashDividendEuropeanEngine::new(
        process,
        schedule,
        cash_dividend_model=match model {
          @vanilla_pde_lattice.Spot => @vanilla_analytic.CashDividendModel::Spot
          @vanilla_pde_lattice.Escrowed =>
            @vanilla_analytic.CashDividendModel::Escrowed
        },
      )
      for option_type in [@valuation.Call, @valuation.Put] {
        for expiry in [@time.Date::new(2026, 4, 1), @time.Date::new(2027, 1, 1)] {
          for strike in [50.0, 100.0, 125.0, 175.0] {
            let payoff = @instruments.PlainVanillaPayoff::new(
              option_type, strike,
            )
            let exercise = @valuation.EuropeanExercise::new(expiry)
            let fd_option = dividend_test_option(payoff, exercise, fd_engine)
            let expected = @valuation.Instrument::npv(
              dividend_test_option(payoff, exercise, cash_engine),
            )
            @testkit.assert_golden(
              @valuation.Instrument::npv(fd_option),
              expected,
              atol=0.005,
              rtol=0.0,
            )
          }
        }
      }
    }
  })
}

///|
test "dividendoption.cpp::testEuropeanGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let q = @quotes.SimpleQuote::new(Some(0.1))
    let r = @quotes.SimpleQuote::new(Some(0.05))
    let vol = @quotes.SimpleQuote::new(Some(0.2))
    let q_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
      0,
      calendar,
      @quotes.quote_handle(q),
      dc,
    )
    let r_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
      0,
      calendar,
      @quotes.quote_handle(r),
      dc,
    )
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_settlement_days_quote(
      0,
      calendar,
      @quotes.quote_handle(vol),
      dc,
    )
    let q_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    q_handle.link_to(Some(q_curve))
    let r_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    r_handle.link_to(Some(r_curve))
    let vol_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    vol_handle.link_to(Some(vol_curve))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      q_handle,
      r_handle,
      vol_handle,
    )
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let dates = [dividend_test_months(today, 3), dividend_test_months(today, 9)]
    let amounts = [5.0, 5.0]
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let engine = @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
      process,
      @core.dividend_vector(dates[:], amounts[:]),
    )
    let option = dividend_test_option(payoff, exercise, engine)
    let value = @valuation.Instrument::npv(option)
    assert_true(value > 100.0 * 1.0e-5)
    let calculated_delta = option.option.delta()
    let calculated_gamma = option.option.gamma()
    let calculated_rho = option.option.rho()
    let calculated_vega = option.option.vega()

    let step = 100.0 * 1.0e-4
    spot.set_value(100.0 + step)
    let value_up = @valuation.Instrument::npv(option)
    let delta_up = option.option.delta()
    spot.set_value(100.0 - step)
    let value_down = @valuation.Instrument::npv(option)
    let delta_down = option.option.delta()
    spot.set_value(100.0)
    let checks = [
      (calculated_delta, (value_up - value_down) / (2.0 * step)),
      (calculated_gamma, (delta_up - delta_down) / (2.0 * step)),
    ]
    for (calculated, expected) in checks {
      @testkit.assert_golden(
        (calculated - expected).abs() / 100.0,
        0.0,
        atol=1.0e-5,
        rtol=0.0,
      )
    }

    let rate_step = 0.05 * 1.0e-4
    r.set_value(0.05 + rate_step)
    let value_up = @valuation.Instrument::npv(option)
    r.set_value(0.05 - rate_step)
    let value_down = @valuation.Instrument::npv(option)
    r.set_value(0.05)
    @testkit.assert_golden(
      (calculated_rho - (value_up - value_down) / (2.0 * rate_step)).abs() /
      100.0,
      0.0,
      atol=1.0e-5,
      rtol=0.0,
    )

    let vol_step = 0.2 * 1.0e-4
    vol.set_value(0.2 + vol_step)
    let value_up = @valuation.Instrument::npv(option)
    vol.set_value(0.2 - vol_step)
    let value_down = @valuation.Instrument::npv(option)
    vol.set_value(0.2)
    @testkit.assert_golden(
      (calculated_vega - (value_up - value_down) / (2.0 * vol_step)).abs() /
      100.0,
      0.0,
      atol=1.0e-5,
      rtol=0.0,
    )

    let before = today.sub_days(1)
    let after = today.add_days(1)
    @observe.Settings::set(evaluation_date=Some(before))
    let before_market = DividendTestMarket::new(
      before, dc, 100.0, 0.1, 0.05, 0.2,
    )
    let before_option = dividend_test_option(
      payoff,
      exercise,
      @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
        before_market.process,
        @core.dividend_vector(dates[:], amounts[:]),
      ),
    )
    let value_before = @valuation.Instrument::npv(before_option)
    @observe.Settings::set(evaluation_date=Some(after))
    let after_market = DividendTestMarket::new(after, dc, 100.0, 0.1, 0.05, 0.2)
    let after_option = dividend_test_option(
      payoff,
      exercise,
      @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
        after_market.process,
        @core.dividend_vector(dates[:], amounts[:]),
      ),
    )
    let value_after = @valuation.Instrument::npv(after_option)
    @observe.Settings::set(evaluation_date=Some(today))
    let theta_market = DividendTestMarket::new(today, dc, 100.0, 0.1, 0.05, 0.2)
    let theta_option = dividend_test_option(
      payoff,
      exercise,
      @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
        theta_market.process,
        @core.dividend_vector(dates[:], amounts[:]),
      ),
    )
    let calculated_theta = theta_option.option.theta()
    let expected_theta = (value_after - value_before) /
      dc.year_fraction(before, after)
    @testkit.assert_golden(
      (calculated_theta - expected_theta).abs() / 100.0,
      0.0,
      atol=1.0e-5,
      rtol=0.0,
    )
  })
}

///|
test "dividendoption.cpp::testFdEuropeanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let market = DividendTestMarket::new(
      today, day_counter, 100.0, 0.1, 0.05, 0.2,
    )
    let types = [@valuation.Call, @valuation.Put]
    let strikes = [50.0, 99.5, 100.0, 100.5, 150.0]
    let lengths = [1, 2]
    for option_type in types {
      for strike in strikes {
        for length in lengths {
          let expiry = today.add_period(@time.Period::new(length, @time.Years))
          let exercise = @valuation.EuropeanExercise::new(expiry)
          let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
          let dates : Array[@time.Date] = []
          let amounts : Array[Double] = []
          for index in 0..<(length * 2) {
            let date = dividend_test_months(today, 3 + 6 * index)
            if date < expiry {
              dates.push(date)
              amounts.push(5.0)
            }
          }
          let schedule = @core.dividend_vector(dates[:], amounts[:])
          let reference_engine = @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
            market.process,
            schedule,
          )
          let fd_engine = dividend_test_fd_engine(
            market.process,
            dates,
            amounts,
            Escrowed,
            40,
            400,
          )
          let expected = @valuation.Instrument::npv(
            dividend_test_option(payoff, exercise, reference_engine),
          )
          let calculated = @valuation.Instrument::npv(
            dividend_test_option(payoff, exercise, fd_engine),
          )
          @testkit.assert_golden(calculated, expected, atol=1.0e-2, rtol=0.0)
        }
      }
    }
  })
}

///|
test "dividendoption.cpp::testZeroStrikeCallWithCashDividends" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 10, 26)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let market = DividendTestMarket::new(
      today, day_counter, 100.0, 0.063, 0.094, 0.3,
    )
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0)
    let european_exercise = @valuation.EuropeanExercise::new(expiry)
    let risk_free = market.process.risk_free_rate().get()
    let dividend_yield = market.process.dividend_yield().get()
    for dividend_date in [today, @time.Date::new(2026, 1, 1), expiry] {
      let dates = [dividend_date]
      let amounts = [5.0]
      let fd_engine = dividend_test_fd_engine(
        market.process,
        dates,
        amounts,
        Escrowed,
        100,
        400,
      )
      let european_option = dividend_test_option(
        payoff, european_exercise, fd_engine,
      )
      let expected = 100.0 *
        @yield.YieldTermStructure::discount(dividend_yield, expiry) -
        5.0 *
        @yield.YieldTermStructure::discount(risk_free, dividend_date) /
        @yield.YieldTermStructure::discount(dividend_yield, dividend_date) *
        @yield.YieldTermStructure::discount(dividend_yield, expiry)
      @testkit.assert_golden(
        @valuation.Instrument::npv(european_option),
        expected,
        atol=1.0e-3,
        rtol=0.0,
      )
      let cash_dividend_option = dividend_test_option(
        payoff,
        european_exercise,
        @vanilla_analytic.CashDividendEuropeanEngine::new(
          market.process,
          @core.dividend_vector(dates[:], amounts[:]),
        ),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(cash_dividend_option),
        expected,
        atol=1.0e-3,
        rtol=0.0,
      )
      let american_option = dividend_test_option(
        payoff,
        @valuation.AmericanExercise::from_latest(expiry),
        fd_engine,
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(american_option),
        100.0,
        atol=1.0e-3,
        rtol=0.0,
      )
    }
  })
}

///|
test "dividendoption.cpp::testCashDividendEuropeanEngineWithSingleDividends" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 11, 11)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let market = DividendTestMarket::new(today, dc, 100.0, 0.025, 0.05, 0.3)
    let expiry = dividend_test_months(today, 18)
    let dates = [
      today.add_days(-1),
      today,
      today.add_days(1),
      dividend_test_months(today, 6),
      expiry,
      expiry.add_days(1),
    ]
    for date in dates {
      for model in [@vanilla_pde_lattice.Spot, @vanilla_pde_lattice.Escrowed] {
        let div_dates = [date]
        let div_amounts = [5.0]
        let fd_engine = dividend_test_fd_engine(
          market.process,
          div_dates,
          div_amounts,
          model,
          200,
          400,
        )
        let analytic_model = match model {
          Spot => @vanilla_analytic.CashDividendModel::Spot
          Escrowed => @vanilla_analytic.CashDividendModel::Escrowed
        }
        let cash_engine = @vanilla_analytic.CashDividendEuropeanEngine::new(
          market.process,
          @core.dividend_vector(div_dates[:], div_amounts[:]),
          cash_dividend_model=analytic_model,
        )
        for option_type in [@valuation.Call, @valuation.Put] {
          let payoff = @instruments.PlainVanillaPayoff::new(option_type, 95.0)
          let exercise = @valuation.EuropeanExercise::new(expiry)
          let expected = @valuation.Instrument::npv(
            dividend_test_option(payoff, exercise, fd_engine),
          )
          let calculated = @valuation.Instrument::npv(
            dividend_test_option(payoff, exercise, cash_engine),
          )
          @testkit.assert_golden(calculated, expected, atol=0.001, rtol=0.0)
        }
      }
    }
  })
}

///|
test "dividendoption.cpp::testCashDividendEuropeanEngineWithManyDividends" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 11, 9)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@time.Period::new(2, @time.Years))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, dc,
    )
    let risk_free_curve = @yield.InterpolatedZeroCurve::new(
      [
        today,
        @time.Date::new(2026, 5, 1),
        @time.Date::new(2027, 11, 1),
        @time.Date::new(2032, 1, 1),
      ],
      [0.05, 0.075, 0.04, 0.06],
      dc,
    )
    let volatility_curve = @equityfx.BlackVarianceCurve::new(
      today,
      [
        @time.Date::new(2026, 1, 2),
        @time.Date::new(2026, 7, 1),
        @time.Date::new(2027, 8, 1),
        @time.Date::new(2032, 1, 1),
      ],
      [0.3, 0.4, 0.42, 0.5],
      dc,
    )
    let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend_handle.link_to(Some(dividend_curve))
    let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    risk_free_handle.link_to(Some(risk_free_curve))
    let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility_handle.link_to(Some(volatility_curve))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      dividend_handle,
      risk_free_handle,
      volatility_handle,
    )
    let dates = [today.add_period(@time.Period::new(-1, @time.Months))]
    let amounts = [1.0]
    let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
    let last_dividend_date = expiry.add_period(
      @time.Period::new(1, @time.Months),
    )
    while dates.length() < 17 && dates[dates.length() - 1] < last_dividend_date {
      dates.push(
        dates[dates.length() - 1].add_days(1 + (rng.nextInt32() % 5U).to_int()),
      )
      amounts.push(0.1 * rng.nextReal())
    }
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 110.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let fd_engine = dividend_test_fd_engine(
      process,
      dates,
      amounts,
      Spot,
      10,
      500,
    )
    let cash_engine = @vanilla_analytic.CashDividendEuropeanEngine::new(
      process,
      @core.dividend_vector(dates[:], amounts[:]),
      cash_dividend_model=@vanilla_analytic.CashDividendModel::Spot,
    )
    let fd_price = @valuation.Instrument::npv(
      dividend_test_option(payoff, exercise, fd_engine),
    )
    let analytic_price = @valuation.Instrument::npv(
      dividend_test_option(payoff, exercise, cash_engine),
    )
    @testkit.assert_golden(analytic_price, fd_price, atol=0.04, rtol=0.0)
  })
}

///|
fn dividend_test_fd_greeks(
  today : @time.Date,
  exercise : &@valuation.Exercise,
  model : CashDividendModel,
  check_theta : Bool,
) -> Unit raise {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let market = DividendTestMarket::new(today, dc, 100.0, 0.1, 0.05, 0.2)
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
  let dates = [dividend_test_months(today, 3), dividend_test_months(today, 9)]
  let amounts = [5.0, 5.0]
  let option = dividend_test_option(
    payoff,
    exercise,
    dividend_test_fd_engine(market.process, dates, amounts, model, 100, 100),
  )
  let value = @valuation.Instrument::npv(option)
  if value > 100.0 * 1.0e-5 {
    let calculated_delta = option.option.delta()
    let calculated_gamma = option.option.gamma()
    let up = 100.0 + 100.0e-4
    let down = 100.0 - 100.0e-4
    market.spot.set_value(up)
    let value_up = @valuation.Instrument::npv(option)
    let delta_up = option.option.delta()
    market.spot.set_value(down)
    let value_down = @valuation.Instrument::npv(option)
    let delta_down = option.option.delta()
    market.spot.set_value(100.0)
    let expected_delta = (value_up - value_down) / (up - down)
    let expected_gamma = (delta_up - delta_down) / (up - down)
    @testkit.assert_golden(
      (calculated_delta - expected_delta).abs() / 100.0,
      0.0,
      atol=0.005,
      rtol=0.0,
    )
    @testkit.assert_golden(
      (calculated_gamma - expected_gamma).abs() / 100.0,
      0.0,
      atol=0.007,
      rtol=0.0,
    )
    if check_theta {
      let _ = option.option.theta()
    }
  }
}

///|
test "dividendoption.cpp::testFdEuropeanGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(1, @time.Years)),
    )
    dividend_test_fd_greeks(today, exercise, Spot, false)
    dividend_test_fd_greeks(today, exercise, Escrowed, false)
  })
}

///|
test "dividendoption.cpp::testFdAmericanGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = @valuation.AmericanExercise::from_latest(
      today.add_period(@time.Period::new(1, @time.Years)),
    )
    dividend_test_fd_greeks(today, exercise, Spot, false)
  })
}
