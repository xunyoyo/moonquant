// Ported from QuantLib v1.44 test-suite/forwardoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
struct Market {
  spot : @quotes.SimpleQuote
  r : @quotes.SimpleQuote
  q : @quotes.SimpleQuote
  vol : @quotes.SimpleQuote
  process : @equity.GeneralizedBlackScholesProcess
}

///|
fn market(
  spot : Double,
  q : Double,
  r : Double,
  vol : Double,
  fixed_date? : @time.Date,
) -> Market raise {
  let dc = @daycounters.Actual360::new().to_day_counter()
  let cal = @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
  let spot = @quotes.SimpleQuote::new(Some(spot))
  let q = @quotes.SimpleQuote::new(Some(q))
  let r = @quotes.SimpleQuote::new(Some(r))
  let vol = @quotes.SimpleQuote::new(Some(vol))
  fn curve(
    rate : @quotes.SimpleQuote,
  ) -> @observe.Handle[&@yield.YieldTermStructure] raise {
    let quote = @quotes.quote_handle(rate)
    let flat = match fixed_date {
      Some(date) => @yield.FlatForward::new(date, quote, day_counter=dc)
      None => @yield.FlatForward::with_settlement_days(0, cal, quote, dc)
    }
    let h : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(x => {
      @observe.Observable::node(x)
    })
    h.link_to(Some(flat))
    h
  }
  let quote = @quotes.quote_handle(vol)
  let flat = match fixed_date {
    Some(date) =>
      @equityfx.BlackConstantVol::with_reference_date_quote(
        date, cal, quote, dc,
      )
    None =>
      @equityfx.BlackConstantVol::with_settlement_days_quote(0, cal, quote, dc)
  }
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(x => {
      @observe.Observable::node(x)
    },
  )
  volatility.link_to(Some(flat))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    curve(q),
    curve(r),
    volatility,
  )
  { spot, q, r, vol, process, }
}

///|
fn with_market_date(f : (@time.Date) -> Unit raise) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    f(today)
  })
}

///|
fn bs_engine(
  market : Market,
  performance~ : Bool = false,
) -> &@options.ForwardVanillaOptionEngine raise {
  let original : (@equity.GeneralizedBlackScholesProcess) -> &@instruments.OneAssetOptionEngine raise = p => {
    @analytic.AnalyticEuropeanEngine::new(p)
  }
  if performance {
    return @forward.ForwardPerformanceVanillaEngine::new(
      market.process,
      make_original_engine=original,
    )
  } else {
    @forward.ForwardVanillaEngine::new(
      market.process,
      make_original_engine=original,
    )
  }
}

///|
fn contract(
  option_type : @valuation.OptionType,
  m : Double,
  reset : @time.Date,
  expiry : @time.Date,
) -> @options.ForwardVanillaOption raise {
  @options.ForwardVanillaOption::new(
    m,
    reset,
    @instruments.PlainVanillaPayoff::new(option_type, 0.0),
    @valuation.EuropeanExercise::new(expiry),
  )
}

///|
fn price(
  option : @options.ForwardVanillaOption,
  engine : &@options.ForwardVanillaOptionEngine,
) -> Double raise {
  option.set_pricing_engine(engine)
  @valuation.Instrument::npv(option)
}

///|
fn test_values(performance : Bool) -> Unit raise {
  with_market_date(today => {
    let engine = bs_engine(
      market(60.0, 0.04, 0.08, 0.30, fixed_date=today),
      performance~,
    )
    for
      (kind, expected) in [(@valuation.Call, 4.4064), (@valuation.Put, 8.2971)] {
      let option = contract(kind, 1.1, today.add_days(90), today.add_days(360))
      let expected = if performance {
        expected / 60.0 * @math.exp(-0.04 * 0.25)
      } else {
        expected
      }
      @testkit.assert_golden(
        price(option, engine),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "forwardoption.cpp::testValues" {
  test_values(false)
}

///|
test "forwardoption.cpp::testPerformanceValues" {
  test_values(true)
}

///|
fn quote_derivative(
  option : @options.ForwardVanillaOption,
  quote : @quotes.SimpleQuote,
  x : Double,
) -> Double raise {
  let bump = x * 1.0e-4
  quote.set_value(x + bump)
  let up = @valuation.Instrument::npv(option)
  quote.set_value(x - bump)
  let down = @valuation.Instrument::npv(option)
  quote.set_value(x)
  (up - down) / (2.0 * bump)
}

///|
fn test_forward_greeks(performance : Bool) -> Unit raise {
  with_market_date(today => {
    let market = market(100.0, 0.0, 0.0, 0.0)
    let engine = bs_engine(market, performance~)
    let dc = @daycounters.Actual360::new().to_day_counter()
    let yesterday = today.sub_days(1)
    let tomorrow = today.add_days(1)
    let dt = dc.year_fraction(yesterday, tomorrow)
    let u = 100.0
    for kind in [@valuation.Call, @valuation.Put] {
      for m in [0.9, 1.0, 1.1] {
        for years in [1, 2] {
          for months in [6, 9] {
            let option = contract(
              kind,
              m,
              today.add_period(@time.Period::new(months, @time.Months)),
              today.add_period(@time.Period::new(years, @time.Years)),
            )
            option.set_pricing_engine(engine)
            for q in [0.04, 0.05, 0.06] {
              for r in [0.01, 0.05, 0.15] {
                for v in [0.11, 0.50, 1.20] {
                  market.spot.set_value(u)
                  market.q.set_value(q)
                  market.r.set_value(r)
                  market.vol.set_value(v)
                  let value = @valuation.Instrument::npv(option)
                  let greeks = option.option
                  let delta = greeks.delta()
                  let gamma = greeks.gamma()
                  let rho = greeks.rho()
                  let div_rho = greeks.dividend_rho()
                  let vega = greeks.vega()
                  let theta = greeks.theta()
                  if value > u * 1.0e-5 {
                    let du = u * 1.0e-4
                    market.spot.set_value(u + du)
                    let up = @valuation.Instrument::npv(option)
                    let up_delta = greeks.delta()
                    market.spot.set_value(u - du)
                    let down = @valuation.Instrument::npv(option)
                    let down_delta = greeks.delta()
                    market.spot.set_value(u)
                    let expected_rho = quote_derivative(option, market.r, r)
                    let expected_div_rho = quote_derivative(option, market.q, q)
                    let expected_vega = quote_derivative(option, market.vol, v)
                    @observe.Settings::set(evaluation_date=Some(yesterday))
                    let before = @valuation.Instrument::npv(option)
                    @observe.Settings::set(evaluation_date=Some(tomorrow))
                    let after = @valuation.Instrument::npv(option)
                    @observe.Settings::set(evaluation_date=Some(today))
                    for
                      (actual, expected) in [
                        (delta, (up - down) / (2.0 * du)),
                        (gamma, (up_delta - down_delta) / (2.0 * du)),
                        (rho, expected_rho),
                        (div_rho, expected_div_rho),
                        (vega, expected_vega),
                        (theta, (after - before) / dt),
                      ] {
                      @testkit.assert_golden(
                        (actual - expected) / u,
                        0.0,
                        atol=1.0e-5,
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
  })
}

///|
test "forwardoption.cpp::testGreeks" {
  test_forward_greeks(false)
}

///|
test "forwardoption.cpp::testPerformanceGreeks" {
  test_forward_greeks(true)
}

///|
test "forwardoption.cpp::testGreeksInitialization" {
  with_market_date(today => {
    let market = market(100.0, 0.04, 0.01, 0.11)
    fn crr(
      process : @equity.GeneralizedBlackScholesProcess,
    ) -> &@instruments.OneAssetOptionEngine raise {
      @binomial.BinomialVanillaEngine::new(process, 300, (p, t, n, k) => {
        @lattices.CoxRossRubinstein::new(p, t, n, k)
      })
    }
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let reset = today.add_period(@time.Period::new(6, @time.Months))
    let option = contract(@valuation.Call, 0.9, reset, expiry)
    option.set_pricing_engine(
      @forward.ForwardVanillaEngine::new(
        market.process,
        make_original_engine=crr,
      ),
    )
    let control = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    control.set_pricing_engine(crr(market.process))
    let getters : Array[(@instruments.OneAssetOption) -> Double raise] = [
      @instruments.OneAssetOption::delta,
      @instruments.OneAssetOption::rho,
      @instruments.OneAssetOption::dividend_rho,
      @instruments.OneAssetOption::vega,
    ]
    for get in getters {
      fn available(instrument : @instruments.OneAssetOption) -> Bool raise {
        try {
          ignore(get(instrument))
          true
        } catch {
          @base.QlError::Requirement(_)
          | @base.QlError::Failure(_)
          | @base.QlError::Postcondition(_)
          | @base.QlError::Assertion(_) => false
          other => raise other
        }
      }
      if !available(control.option) {
        assert_false(available(option.option))
      }
    }
  })
}

///|
fn check_price(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  // All MC comparisons in forwardoption.cpp use relativeError(..., spot=100).
  @testkit.assert_golden(
    (actual - expected) / 100.0,
    0.0,
    atol=tolerance,
    rtol=0.0,
  )
}

///|
test "forwardoption.cpp::testMCPrices" {
  with_market_date(today => {
    let market = market(100.0, 0.04, 0.01, 0.11)
    let analytic = bs_engine(market)
    let mc = @forward.MakeMCForwardEuropeanBSEngine::new(market.process)
      .withSteps(100)
      .withSamples(5000)
      .withSeed(42UL)
      .build()
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let reset = today.add_period(@time.Period::new(6, @time.Months))
    for
      (m, tol) in [
        (0.8, 0.002),
        (0.9, 0.001),
        (1.0, 0.0006),
        (1.1, 5.0e-4),
        (1.2, 5.0e-4),
      ] {
      let option = contract(@valuation.Call, m, reset, expiry)
      let expected = price(option, analytic)
      check_price(price(option, mc), expected, tol)
    }
  })
}

///|
fn sobol_engine(
  process : @heston.HestonProcess,
) -> &@options.ForwardVanillaOptionEngine raise {
  @forward.MakeMCForwardEuropeanHestonEngine::with_policy(
    process,
    @montecarlo.MultiVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    ),
    @statistics.GenericRiskStatistics::new,
    risk_free_rate=() => process.risk_free_rate(),
    make_control_engine=() => {
      @vanilla_heston.AnalyticHestonEngine::new(
        @models.HestonModel::new(process),
      )
    },
  )
  .withSteps(50)
  .withSamples(4095)
  .withSeed(42UL)
  .build()
}

///|
test "forwardoption.cpp::testHestonMCPrices" {
  with_market_date(today => {
    let vol = 0.245
    let market = market(100.0, 0.04, 0.01, vol)
    let bs = bs_engine(market)
    let process = market.process
    let flat = @heston.HestonProcess::new(
      process.risk_free_rate(),
      process.dividend_yield(),
      process.state_variable(),
      vol * vol,
      1.0e-8,
      vol * vol,
      1.0e-8,
      -0.93,
    )
    let smile = @heston.HestonProcess::new(
      process.risk_free_rate(),
      process.dividend_yield(),
      process.state_variable(),
      vol * vol,
      1.0,
      0.08,
      0.39,
      -0.93,
    )
    let mc_flat = sobol_engine(flat)
    let mc_smile = sobol_engine(smile)
    let control = @vanilla_heston.AnalyticHestonEngine::new(
      @models.HestonModel::new(smile),
      integration_order=96,
    )
    let analytic = @experimental.AnalyticHestonForwardEuropeanEngine::new(smile)
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let reset = today.add_period(@time.Period::new(6, @time.Months))
    let flat_tol = [
      [7.0e-4, 8.0e-4, 6.0e-4, 5.0e-4, 5.0e-4],
      [6.0e-4, 5.0e-4, 6.0e-4, 1.0e-3, 1.0e-3],
    ]
    let smile_tol = [
      [9.0e-4, 9.0e-4, 6.0e-4, 5.0e-4, 5.0e-4],
      [6.0e-4, 5.0e-4, 8.0e-4, 2.0e-3, 2.0e-3],
    ]
    let moneyness = [0.8, 0.9, 1.0, 1.1, 1.2]
    for i, kind in [@valuation.Call, @valuation.Put] {
      for j in 0..<moneyness.length() {
        let m = moneyness[j]
        let option = contract(kind, m, reset, expiry)
        let expected = price(option, bs)
        check_price(price(option, mc_flat), expected, flat_tol[i][j])
        let vanilla = @options.VanillaOption::new(
          @instruments.PlainVanillaPayoff::new(kind, 100.0 * m),
          @valuation.EuropeanExercise::new(expiry),
        )
        vanilla.set_pricing_engine(control)
        let expected = @valuation.Instrument::npv(vanilla)
        let option = contract(kind, m, today, expiry)
        check_price(price(option, mc_smile), expected, smile_tol[i][j])
        check_price(price(option, analytic), expected, 5.0e-4)
      }
    }
  })
}

///|
test "forwardoption.cpp::testHestonAnalyticalVsMCPrices" {
  with_market_date(today => {
    let market = market(100.0, 0.03, 0.005, 0.3)
    let bs = market.process
    let process = @heston.HestonProcess::new(
      bs.risk_free_rate(),
      bs.dividend_yield(),
      bs.state_variable(),
      0.3 * 0.3,
      11.35,
      0.022,
      0.618,
      -0.5,
    )
    let analytic = @experimental.AnalyticHestonForwardEuropeanEngine::new(
      process,
    )
    let builder = @forward.MakeMCForwardEuropeanHestonEngine::new(process)
      .withSteps(50)
      .withSamples(5000)
      .withSeed(42UL)
    let mc = builder.build()
    let mc_cv = builder.withControlVariate(enabled=true).build()
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let reset = today.add_period(@time.Period::new(6, @time.Months))
    let moneyness = [0.8, 1.0, 1.2]
    let tolerances = [
      [0.002, 0.002, 0.001, 0.001, 0.001, 0.001],
      [0.001, 0.001, 0.003, 0.003, 0.003, 0.003],
    ]
    for i, kind in [@valuation.Call, @valuation.Put] {
      // QuantLib increments j in the control-variate comparison and again in the loop.
      for j = 0; j < moneyness.length(); j = j + 2 {
        let option = contract(kind, moneyness[j], reset, expiry)
        let expected = price(option, analytic)
        check_price(price(option, mc), expected, tolerances[i][j])
        check_price(price(option, mc_cv), expected, tolerances[i][j + 1])
      }
    }
  })
}
