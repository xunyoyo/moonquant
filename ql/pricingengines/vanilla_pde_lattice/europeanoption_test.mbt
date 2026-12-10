// Ported from QuantLib v1.44 test-suite/europeanoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl

///|
fn european_test_quote_handle(
  quote : &@quotes.Quote,
) -> @observe.Handle[&@quotes.Quote] raise @base.QlError {
  let handle = @observe.Handle::new(quote => @observe.Observable::node(quote))
  handle.link_to(Some(quote))
  handle
}

///|
fn european_test_process(
  spot : &@quotes.Quote,
  dividend_curve : &@yield.YieldTermStructure,
  risk_free_curve : &@yield.YieldTermStructure,
  volatility_curve : &@equityfx.BlackVolTermStructure,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let spot_handle = european_test_quote_handle(spot)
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
  @equity.GeneralizedBlackScholesProcess::new(
    spot_handle, dividend_handle, risk_free_handle, volatility_handle,
  )
}

///|
fn european_test_option(
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
  engine : &@instruments.OneAssetOptionEngine,
) -> @options.VanillaOption raise @base.QlError {
  let option = @options.VanillaOption::new(payoff, exercise)
  option.set_pricing_engine(engine)
  option
}

///|
fn european_test_error_message(operation : () -> Double raise) -> String raise {
  let _ = operation() catch {
    @base.QlError::Requirement(message)
    | @base.QlError::Failure(message)
    | @base.QlError::Postcondition(message)
    | @base.QlError::Assertion(message) => return message
    other => raise other
  }
  fail("expected a pricing error")
}

///|
fn european_test_crr_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.CoxRossRubinstein::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn european_test_jr_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.JarrowRudd::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn european_test_eqp_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.AdditiveEQPBinomialTree::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn european_test_tgeo_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.Trigeorgis::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn european_test_tian_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.Tian::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn european_test_lr_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.LeisenReimer::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn european_test_joshi_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.Joshi4::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn european_test_engine_consistency(
  tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError,
  steps : Int32,
  value_tolerance : Double,
  check_greeks : Bool,
) -> Unit raise {
  let today = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual360::new()
  let day_counter_value = day_counter.to_day_counter()
  @observe.Settings::set(evaluation_date=Some(today))
  let spot = @quotes.SimpleQuote::new(Some(0.0))
  let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
  let risk_free_rate = @quotes.SimpleQuote::new(Some(0.0))
  let volatility = @quotes.SimpleQuote::new(Some(0.0))
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    european_test_quote_handle(dividend_rate),
    day_counter=day_counter_value,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    european_test_quote_handle(risk_free_rate),
    day_counter=day_counter_value,
  )
  let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    @time.Calendar::new(),
    european_test_quote_handle(volatility),
    day_counter_value,
  )
  let process = european_test_process(
    spot, dividend_curve, risk_free_curve, volatility_curve,
  )
  let types = [@valuation.Call, @valuation.Put]
  let strikes = [75.0, 100.0, 125.0]
  let dividend_rates = [0.0, 0.05]
  let risk_free_rates = [0.01, 0.05, 0.15]
  let volatilities = [0.11, 0.50, 1.20]
  for kind in types {
    for strike in strikes {
      let expiry = today.add_days(360)
      let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        expiry,
      )
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(
        process,
      )
      let reference_option = european_test_option(
        payoff, exercise, analytic_engine,
      )
      let binomial_engine = BinomialVanillaEngine::new(
        process, steps, tree_factory,
      )
      let option = european_test_option(payoff, exercise, binomial_engine)
      for q in dividend_rates {
        for r in risk_free_rates {
          for vol in volatilities {
            spot.set_value(100.0)
            dividend_rate.set_value(q)
            risk_free_rate.set_value(r)
            volatility.set_value(vol)
            let expected_value = @valuation.Instrument::npv(reference_option)
            let actual_value = @valuation.Instrument::npv(option)
            @testkit.assert_golden(
              actual_value,
              expected_value,
              atol=value_tolerance * 100.0,
              rtol=0.0,
            )
            if check_greeks && actual_value > 100.0 * 1.0e-5 {
              @testkit.assert_golden(
                option.option.delta(),
                reference_option.option.delta(),
                atol=1.0e-3 * 100.0,
                rtol=0.0,
              )
              @testkit.assert_golden(
                option.option.gamma(),
                reference_option.option.gamma(),
                atol=1.0e-4 * 100.0,
                rtol=0.0,
              )
              @testkit.assert_golden(
                option.option.theta(),
                reference_option.option.theta(),
                atol=0.03 * 100.0,
                rtol=0.0,
              )
            }
          }
        }
      }
    }
  }
}

///|
test "europeanoption.cpp::testGreekValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.0))
    let volatility = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(dividend_rate),
      day_counter~,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(risk_free_rate),
      day_counter~,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      european_test_quote_handle(volatility),
      day_counter,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, volatility_curve,
    )
    let engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let cases = [
      (@valuation.Call, 100.0, 105.0, 0.10, 0.10, 180, 0.36, "delta", 0.5946),
      (@valuation.Put, 100.0, 105.0, 0.10, 0.10, 180, 0.36, "delta", -0.3566),
      (
        @valuation.Put,
        100.0,
        105.0,
        0.10,
        0.10,
        180,
        0.36,
        "elasticity",
        -4.8775,
      ),
      (@valuation.Call, 60.0, 55.0, 0.00, 0.10, 270, 0.30, "gamma", 0.0278),
      (@valuation.Put, 60.0, 55.0, 0.00, 0.10, 270, 0.30, "gamma", 0.0278),
      (@valuation.Call, 60.0, 55.0, 0.00, 0.10, 270, 0.30, "vega", 18.9358),
      (@valuation.Put, 60.0, 55.0, 0.00, 0.10, 270, 0.30, "vega", 18.9358),
      (@valuation.Put, 405.0, 430.0, 0.05, 0.07, 30, 0.20, "theta", -31.1924),
      (
        @valuation.Put,
        405.0,
        430.0,
        0.05,
        0.07,
        30,
        0.20,
        "theta_per_day",
        -0.0855,
      ),
      (@valuation.Call, 75.0, 72.0, 0.00, 0.09, 360, 0.19, "rho", 38.7325),
      (
        @valuation.Put,
        490.0,
        500.0,
        0.05,
        0.08,
        90,
        0.15,
        "dividend_rho",
        42.2254,
      ),
    ]
    for
      (kind, strike, spot_value, q, r, expiry_days, vol, greek, expected) in cases {
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let expiry = today.add_days(expiry_days)
      let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        expiry,
      )
      let option = european_test_option(payoff, exercise, engine)
      spot.set_value(spot_value)
      dividend_rate.set_value(q)
      risk_free_rate.set_value(r)
      volatility.set_value(vol)
      let calculated = match greek {
        "delta" => option.option.delta()
        "elasticity" => option.option.elasticity()
        "gamma" => option.option.gamma()
        "vega" => option.option.vega()
        "theta" => option.option.theta()
        "theta_per_day" => option.option.theta_per_day()
        "rho" => option.option.rho()
        _ => option.option.dividend_rho()
      }
      @testkit.assert_golden(calculated, expected, atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
test "europeanoption.cpp::testGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let day_counter = @daycounters.Actual360::new()
    let day_counter_value = day_counter.to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.0))
    let volatility = @quotes.SimpleQuote::new(Some(0.0))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
      0,
      calendar,
      european_test_quote_handle(dividend_rate),
      day_counter_value,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
      0,
      calendar,
      european_test_quote_handle(risk_free_rate),
      day_counter_value,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_settlement_days_quote(
      0,
      calendar,
      european_test_quote_handle(volatility),
      day_counter_value,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, volatility_curve,
    )
    let types = [@valuation.Call, @valuation.Put]
    let strikes = [50.0, 99.5, 100.0, 100.5, 150.0]
    let dividend_rates = [0.04, 0.05, 0.06]
    let risk_free_rates = [0.01, 0.05, 0.15]
    let residual_days = [360, 720]
    let volatilities = [0.11, 0.50, 1.20]
    for kind in types {
      for strike in strikes {
        for days in residual_days {
          let expiry = today.add_days(days)
          let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
            expiry,
          )
          for payoff_index in 0..<4 {
            let payoff : &@instruments.StrikedTypePayoff = match payoff_index {
              0 =>
                (
                  @instruments.PlainVanillaPayoff::new(kind, strike) :
                  &@instruments.StrikedTypePayoff)
              1 =>
                (
                  @instruments.CashOrNothingPayoff::new(kind, strike, 100.0) :
                  &@instruments.StrikedTypePayoff)
              2 =>
                (
                  @instruments.AssetOrNothingPayoff::new(kind, strike) :
                  &@instruments.StrikedTypePayoff)
              _ =>
                (
                  @instruments.GapPayoff::new(kind, strike, 100.0) :
                  &@instruments.StrikedTypePayoff)
            }
            let engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
            let option = european_test_option(payoff, exercise, engine)
            for q in dividend_rates {
              for r in risk_free_rates {
                for vol in volatilities {
                  spot.set_value(100.0)
                  dividend_rate.set_value(q)
                  risk_free_rate.set_value(r)
                  volatility.set_value(vol)
                  let value = @valuation.Instrument::npv(option)
                  if value > 100.0 * 1.0e-5 {
                    let delta = option.option.delta()
                    let gamma = option.option.gamma()
                    let theta = option.option.theta()
                    let rho = option.option.rho()
                    let dividend_rho = option.option.dividend_rho()
                    let vega = option.option.vega()

                    let spot_bump = 100.0 * 1.0e-4
                    spot.set_value(100.0 + spot_bump)
                    let value_up = @valuation.Instrument::npv(option)
                    let delta_up = option.option.delta()
                    spot.set_value(100.0 - spot_bump)
                    let value_down = @valuation.Instrument::npv(option)
                    let delta_down = option.option.delta()
                    spot.set_value(100.0)
                    let delta_expected = (value_up - value_down) /
                      (2.0 * spot_bump)
                    let gamma_expected = (delta_up - delta_down) /
                      (2.0 * spot_bump)

                    let rate_bump = r * 1.0e-4
                    risk_free_rate.set_value(r + rate_bump)
                    let value_up = @valuation.Instrument::npv(option)
                    risk_free_rate.set_value(r - rate_bump)
                    let value_down = @valuation.Instrument::npv(option)
                    risk_free_rate.set_value(r)
                    let rho_expected = (value_up - value_down) /
                      (2.0 * rate_bump)

                    let dividend_bump = q * 1.0e-4
                    dividend_rate.set_value(q + dividend_bump)
                    let value_up = @valuation.Instrument::npv(option)
                    dividend_rate.set_value(q - dividend_bump)
                    let value_down = @valuation.Instrument::npv(option)
                    dividend_rate.set_value(q)
                    let dividend_rho_expected = (value_up - value_down) /
                      (2.0 * dividend_bump)

                    let vol_bump = vol * 1.0e-4
                    volatility.set_value(vol + vol_bump)
                    let value_up = @valuation.Instrument::npv(option)
                    volatility.set_value(vol - vol_bump)
                    let value_down = @valuation.Instrument::npv(option)
                    volatility.set_value(vol)
                    let vega_expected = (value_up - value_down) /
                      (2.0 * vol_bump)

                    let time_bump = day_counter.year_fraction(
                      today.sub_days(1),
                      today.add_days(1),
                    )
                    @observe.Settings::set(
                      evaluation_date=Some(today.sub_days(1)),
                    )
                    let value_before = @valuation.Instrument::npv(option)
                    @observe.Settings::set(
                      evaluation_date=Some(today.add_days(1)),
                    )
                    let value_after = @valuation.Instrument::npv(option)
                    @observe.Settings::set(evaluation_date=Some(today))
                    let theta_expected = (value_after - value_before) /
                      time_bump

                    @testkit.assert_golden(
                      delta,
                      delta_expected,
                      atol=1.0e-5 * 100.0,
                      rtol=0.0,
                    )
                    @testkit.assert_golden(
                      gamma,
                      gamma_expected,
                      atol=1.0e-5 * 100.0,
                      rtol=0.0,
                    )
                    @testkit.assert_golden(
                      theta,
                      theta_expected,
                      atol=1.0e-5 * 100.0,
                      rtol=0.0,
                    )
                    @testkit.assert_golden(
                      rho,
                      rho_expected,
                      atol=1.0e-5 * 100.0,
                      rtol=0.0,
                    )
                    @testkit.assert_golden(
                      dividend_rho,
                      dividend_rho_expected,
                      atol=1.0e-5 * 100.0,
                      rtol=0.0,
                    )
                    @testkit.assert_golden(
                      vega,
                      vega_expected,
                      atol=1.0e-5 * 100.0,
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
  })
}

///|
test "europeanoption.cpp::testJRBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    european_test_engine_consistency(european_test_jr_tree, 251, 0.002, true)
  })
}

///|
test "europeanoption.cpp::testCRRBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    european_test_engine_consistency(european_test_crr_tree, 501, 0.02, true)
  })
}

///|
test "europeanoption.cpp::testEQPBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    european_test_engine_consistency(european_test_eqp_tree, 501, 0.02, true)
  })
}

///|
test "europeanoption.cpp::testTGEOBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    european_test_engine_consistency(european_test_tgeo_tree, 251, 0.002, true)
  })
}

///|
test "europeanoption.cpp::testTIANBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    european_test_engine_consistency(european_test_tian_tree, 251, 0.002, true)
  })
}

///|
test "europeanoption.cpp::testLRBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    european_test_engine_consistency(european_test_lr_tree, 251, 1.0e-6, true)
  })
}

///|
test "europeanoption.cpp::testJOSHIBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    european_test_engine_consistency(
      european_test_joshi_tree, 251, 1.0e-7, true,
    )
  })
}

///|
test "europeanoption.cpp::testFarOutOfTheMoneyBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 8, 15)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.01))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.03))
    let volatility = @quotes.SimpleQuote::new(Some(0.15))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(dividend_rate),
      day_counter~,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(risk_free_rate),
      day_counter~,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      european_test_quote_handle(volatility),
      day_counter,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, volatility_curve,
    )
    let expiry = today.add_days(1)
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Put,
      500.0,
    )
    let reference_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(
      process,
    )
    let expected = @valuation.Instrument::npv(
      european_test_option(payoff, exercise, reference_engine),
    )
    let lr_engine = BinomialVanillaEngine::new(
      process, 801, european_test_lr_tree,
    )
    let calculated = @valuation.Instrument::npv(
      european_test_option(payoff, exercise, lr_engine),
    )
    @testkit.assert_golden(
      calculated,
      expected,
      atol=1.0e-6 * expected,
      rtol=0.0,
    )

    let joshi_engine = BinomialVanillaEngine::new(
      process, 801, european_test_joshi_tree,
    )
    let joshi_message = european_test_error_message(fn() {
      @valuation.Instrument::npv(
        european_test_option(payoff, exercise, joshi_engine),
      )
    })
    assert_true(joshi_message.contains("invalid up probability"))

    let deep_payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      20.0,
    )
    let deep_option = european_test_option(deep_payoff, exercise, lr_engine)
    let deep_message = european_test_error_message(fn() {
      @valuation.Instrument::npv(deep_option)
    })
    assert_true(deep_message.contains("invalid up probability"))
  })
}

///|
test "europeanoption.cpp::testLargeDriftBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 8, 15)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.10))
    let volatility = @quotes.SimpleQuote::new(Some(0.02))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(dividend_rate),
      day_counter~,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(risk_free_rate),
      day_counter~,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      european_test_quote_handle(volatility),
      day_counter,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, volatility_curve,
    )
    let expiry = today.add_period(@time.Period::new(1, Years))
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      100.0,
    )
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let expected = @valuation.Instrument::npv(
      european_test_option(payoff, exercise, analytic_engine),
    )
    let too_few_steps = BinomialVanillaEngine::new(
      process, 10, european_test_eqp_tree,
    )
    let low_steps_message = european_test_error_message(fn() {
      @valuation.Instrument::npv(
        european_test_option(payoff, exercise, too_few_steps),
      )
    })
    assert_true(low_steps_message.contains("more steps are needed"))

    let enough_steps = BinomialVanillaEngine::new(
      process, 501, european_test_eqp_tree,
    )
    let calculated = @valuation.Instrument::npv(
      european_test_option(payoff, exercise, enough_steps),
    )
    @testkit.assert_golden(calculated, expected, atol=0.02 * expected, rtol=0.0)
  })
}

///|
test "europeanoption.cpp::testIntegralEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.0))
    let volatility = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(dividend_rate),
      day_counter~,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(risk_free_rate),
      day_counter~,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      european_test_quote_handle(volatility),
      day_counter,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, volatility_curve,
    )
    let types = [@valuation.Call, @valuation.Put]
    let strikes = [75.0, 100.0, 125.0]
    let dividend_rates = [0.0, 0.05]
    let risk_free_rates = [0.01, 0.05, 0.15]
    let volatilities = [0.11, 0.50, 1.20]
    for kind in types {
      for strike in strikes {
        let expiry = today.add_days(360)
        let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
          expiry,
        )
        let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
          kind, strike,
        )
        let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(
          process,
        )
        let integral_engine = @vanilla_analytic.IntegralEngine::new(process)
        let reference_option = european_test_option(
          payoff, exercise, analytic_engine,
        )
        let option = european_test_option(payoff, exercise, integral_engine)
        for q in dividend_rates {
          for r in risk_free_rates {
            for vol in volatilities {
              spot.set_value(100.0)
              dividend_rate.set_value(q)
              risk_free_rate.set_value(r)
              volatility.set_value(vol)
              @testkit.assert_golden(
                @valuation.Instrument::npv(option),
                @valuation.Instrument::npv(reference_option),
                atol=0.0001 * 100.0,
                rtol=0.0,
              )
            }
          }
        }
      }
    }
  })
}

///|
test "europeanoption.cpp::testAnalyticEngineDiscountCurve" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(1000.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.01))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.015))
    let volatility = @quotes.SimpleQuote::new(Some(0.02))
    let discount_rate = @quotes.SimpleQuote::new(Some(0.015))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(dividend_rate),
      day_counter~,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(risk_free_rate),
      day_counter~,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      european_test_quote_handle(volatility),
      day_counter,
    )
    let discount_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(discount_rate),
      day_counter~,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, volatility_curve,
    )
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      1025.0,
    )
    let expiry = today.add_period(@time.Period::new(1, Years))
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    let single_curve = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let multi_curve = @vanilla_analytic.AnalyticEuropeanEngine::with_discount_curve(
      process, discount_curve,
    )
    let option = european_test_option(payoff, exercise, single_curve)
    let single_value = @valuation.Instrument::npv(option)
    option.set_pricing_engine(multi_curve)
    let multi_value = @valuation.Instrument::npv(option)
    assert_eq(multi_value, single_value)
    discount_rate.set_value(0.023)
    let changed_value = @valuation.Instrument::npv(option)
    assert_true(single_value != changed_value)
  })
}

///|
test "europeanoption.cpp::testBinomialGreeksWithCoincidentNodes" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.0))
    let volatility = @quotes.SimpleQuote::new(Some(0.01))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(dividend_rate),
      day_counter~,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      european_test_quote_handle(risk_free_rate),
      day_counter~,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      european_test_quote_handle(volatility),
      day_counter,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, volatility_curve,
    )
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      20.0,
    )
    let expiry = today.add_period(@time.Period::new(1, Years))
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    let binomial_engine = BinomialVanillaEngine::new(
      process, 801, european_test_lr_tree,
    )
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let option = european_test_option(payoff, exercise, binomial_engine)
    let reference = european_test_option(payoff, exercise, analytic_engine)
    @testkit.assert_close_percent(
      @valuation.Instrument::npv(option),
      @valuation.Instrument::npv(reference),
      1.0e-8,
    )
    assert_true(
      european_test_error_message(fn() { option.option.delta() }).contains(
        "delta not provided",
      ),
    )
    assert_true(
      european_test_error_message(fn() { option.option.gamma() }).contains(
        "gamma not provided",
      ),
    )
    assert_true(
      european_test_error_message(fn() { option.option.theta() }).contains(
        "theta not provided",
      ),
    )
  })
}
