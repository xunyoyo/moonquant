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
test "europeanoption.cpp::testValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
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
    let cases = [
      (@valuation.Call, 65.0, 60.0, 0.0, 0.08, 0.25, 0.30, 2.1334),
      (@valuation.Put, 95.0, 100.0, 0.05, 0.10, 0.50, 0.20, 2.4648),
      (@valuation.Put, 19.0, 19.0, 0.10, 0.10, 0.75, 0.28, 1.7011),
      (@valuation.Call, 19.0, 19.0, 0.10, 0.10, 0.75, 0.28, 1.7011),
      (@valuation.Call, 1.60, 1.56, 0.08, 0.06, 0.50, 0.12, 0.0291),
      (@valuation.Put, 70.0, 75.0, 0.05, 0.10, 0.50, 0.35, 4.0870),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.10, 0.15, 0.0205),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.10, 0.15, 1.8734),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.10, 0.15, 9.9413),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.10, 0.25, 0.3150),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.10, 0.25, 3.1217),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.10, 0.25, 10.3556),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.10, 0.35, 0.9474),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.10, 0.35, 4.3693),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.10, 0.35, 11.1381),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.50, 0.15, 0.8069),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.50, 0.15, 4.0232),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.50, 0.15, 10.5769),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.50, 0.25, 2.7026),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.50, 0.25, 6.6997),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.50, 0.25, 12.7857),
      (@valuation.Call, 100.0, 90.0, 0.10, 0.10, 0.50, 0.35, 4.9329),
      (@valuation.Call, 100.0, 100.0, 0.10, 0.10, 0.50, 0.35, 9.3679),
      (@valuation.Call, 100.0, 110.0, 0.10, 0.10, 0.50, 0.35, 15.3086),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.10, 0.15, 9.9210),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.10, 0.15, 1.8734),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.10, 0.15, 0.0408),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.10, 0.25, 10.2155),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.10, 0.25, 3.1217),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.10, 0.25, 0.4551),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.10, 0.35, 10.8479),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.10, 0.35, 4.3693),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.10, 0.35, 1.2376),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.50, 0.15, 10.3192),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.50, 0.15, 4.0232),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.50, 0.15, 1.0646),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.50, 0.25, 12.2149),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.50, 0.25, 6.6997),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.50, 0.25, 3.2734),
      (@valuation.Put, 100.0, 90.0, 0.10, 0.10, 0.50, 0.35, 14.4452),
      (@valuation.Put, 100.0, 100.0, 0.10, 0.10, 0.50, 0.35, 9.3679),
      (@valuation.Put, 100.0, 110.0, 0.10, 0.10, 0.50, 0.35, 5.7963),
      (@valuation.Call, 40.0, 42.0, 0.08, 0.04, 0.75, 0.35, 5.0975),
    ]
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let fd_engine = FdBlackScholesVanillaEngine::new(
      process,
      t_grid=200,
      x_grid=400,
    )
    for (kind, strike, spot_value, q, r, time, vol, expected) in cases {
      spot.set_value(spot_value)
      dividend_rate.set_value(q)
      risk_free_rate.set_value(r)
      volatility.set_value(vol)
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        today.add_days((time * 360.0).round().to_int()),
      )
      let option = european_test_option(payoff, exercise, analytic_engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
      option.set_pricing_engine(fd_engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-3,
        rtol=0.0,
      )
    }
  })
}

///|
test "europeanoption.cpp::testDouglasVsCrankNicolson" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 10, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let q_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.02, dc,
    )
    let r_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.075, dc,
    )
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(),
      0.25,
      dc,
    )
    let process = european_test_process(spot, q_curve, r_curve, vol_curve)
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Put,
      102.0,
    )
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(6, @time.Months)),
    )
    let option = european_test_option(
      payoff,
      exercise,
      @vanilla_analytic.AnalyticEuropeanEngine::new(process),
    )
    let expected = @valuation.Instrument::npv(option)
    for theta in [0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8] {
      let crank = FdBlackScholesVanillaEngine::new(
        process,
        t_grid=500,
        x_grid=100,
        scheme_desc=@solvers.FdmSchemeDesc::new(
          @solvers.CrankNicolsonType,
          theta,
          0.0,
        ),
      )
      option.set_pricing_engine(crank)
      let crank_value = @valuation.Instrument::npv(option)
      @testkit.assert_golden(crank_value, expected, atol=0.01, rtol=0.0)
      let douglas = FdBlackScholesVanillaEngine::new(
        process,
        t_grid=500,
        x_grid=100,
        scheme_desc=@solvers.FdmSchemeDesc::new(
          @solvers.DouglasType,
          theta,
          0.0,
        ),
      )
      option.set_pricing_engine(douglas)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        crank_value,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "europeanoption.cpp::testPDESchemes" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 2, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let q_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.06, dc,
    )
    let r_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.10, dc,
    )
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(),
      0.35,
      dc,
    )
    let process = european_test_process(spot, q_curve, r_curve, vol_curve)
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(6, @time.Months)),
    )
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Put,
      100.0,
    )
    let option = european_test_option(
      payoff,
      exercise,
      @vanilla_analytic.AnalyticEuropeanEngine::new(process),
    )
    let expected = @valuation.Instrument::npv(option)
    let schemes = [
      (15, @solvers.FdmSchemeDesc::douglas()),
      (15, @solvers.FdmSchemeDesc::crank_nicolson()),
      (500, @solvers.FdmSchemeDesc::implicit_euler()),
      (1000, @solvers.FdmSchemeDesc::explicit_euler()),
      (1, @solvers.FdmSchemeDesc::method_of_lines()),
      (10, @solvers.FdmSchemeDesc::hundsdorfer()),
      (10, @solvers.FdmSchemeDesc::craig_sneyd()),
      (15, @solvers.FdmSchemeDesc::modified_craig_sneyd()),
      (15, @solvers.FdmSchemeDesc::tr_bdf2()),
    ]
    for (time_steps, scheme_desc) in schemes {
      option.set_pricing_engine(
        FdBlackScholesVanillaEngine::new(
          process,
          t_grid=time_steps,
          x_grid=100,
          scheme_desc~,
        ),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=0.006,
        rtol=0.0,
      )
    }
  })
}

///|
test "europeanoption.cpp::testFdEngineWithNonConstantParameters" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(190.0))
    let dates = [
      today,
      today.add_days(90),
      today.add_days(180),
      today.add_days(270),
      today.add_days(360),
    ]
    let rates = [0.0, 0.001, 0.002, 0.005, 0.01]
    let risk_free_curve : &@yield.YieldTermStructure = @yield.InterpolatedForwardCurve::new(
      dates, rates, dc,
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, dc,
    )
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(),
      0.20,
      dc,
    )
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, vol_curve,
    )
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      190.0,
    )
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      today.add_days(360),
    )
    let option = european_test_option(
      payoff,
      exercise,
      @vanilla_analytic.AnalyticEuropeanEngine::new(process),
    )
    let expected = @valuation.Instrument::npv(option)
    option.set_pricing_engine(
      FdBlackScholesVanillaEngine::new(process, t_grid=200, x_grid=201),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected,
      atol=0.01,
      rtol=0.0,
    )
  })
}

///|
fn european_test_consistency_market(
  today : @time.Date,
) -> (
  @quotes.SimpleQuote,
  @quotes.SimpleQuote,
  @quotes.SimpleQuote,
  @quotes.SimpleQuote,
  @equity.GeneralizedBlackScholesProcess,
) raise @base.QlError {
  let dc = @daycounters.Actual360::new().to_day_counter()
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let dividend = @quotes.SimpleQuote::new(Some(0.0))
  let risk_free = @quotes.SimpleQuote::new(Some(0.0))
  let volatility = @quotes.SimpleQuote::new(Some(0.0))
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    european_test_quote_handle(dividend),
    day_counter=dc,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    european_test_quote_handle(risk_free),
    day_counter=dc,
  )
  let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    @time.Calendar::new(),
    european_test_quote_handle(volatility),
    dc,
  )
  let process = european_test_process(
    spot, dividend_curve, risk_free_curve, volatility_curve,
  )
  (spot, dividend, risk_free, volatility, process)
}

///|
fn european_test_fd_consistency_cases() -> Array[
  (@valuation.OptionType, Double, Double, Double, Double),
] {
  [
    (@valuation.Call, 75.0, 0.00, 0.01, 0.11),
    (@valuation.Call, 125.0, 0.05, 0.15, 1.20),
    (@valuation.Put, 75.0, 0.05, 0.01, 1.20),
    (@valuation.Put, 125.0, 0.00, 0.15, 0.11),
    (@valuation.Call, 75.0, 0.05, 0.15, 0.11),
    (@valuation.Call, 125.0, 0.00, 0.01, 1.20),
    (@valuation.Put, 75.0, 0.00, 0.15, 0.11),
    (@valuation.Put, 125.0, 0.05, 0.01, 1.20),
  ]
}

///|
test "europeanoption.cpp::testFdEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let (spot, dividend, risk_free, volatility, process) = european_test_consistency_market(
      today,
    )
    let expiry = today.add_days(360)
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let fd_engine = FdBlackScholesVanillaEngine::new(
      process,
      t_grid=500,
      x_grid=500,
    )
    // Adapted under K0064 to eight extreme combinations while retaining the
    // original value and Greek checks at their source tolerances.
    for (kind, strike, q, r, vol) in european_test_fd_consistency_cases() {
      spot.set_value(100.0)
      dividend.set_value(q)
      risk_free.set_value(r)
      volatility.set_value(vol)
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        expiry,
      )
      let expected = european_test_option(payoff, exercise, analytic_engine)
      let calculated = european_test_option(payoff, exercise, fd_engine)
      let expected_npv = @valuation.Instrument::npv(expected)
      let actual_npv = @valuation.Instrument::npv(calculated)
      @testkit.assert_golden(actual_npv, expected_npv, atol=0.01, rtol=0.0)
      if actual_npv > 100.0e-5 {
        @testkit.assert_golden(
          calculated.option.delta(),
          expected.option.delta(),
          atol=1.0e-4,
          rtol=0.0,
        )
        @testkit.assert_golden(
          calculated.option.gamma(),
          expected.option.gamma(),
          atol=1.0e-4,
          rtol=0.0,
        )
        @testkit.assert_golden(
          calculated.option.theta(),
          expected.option.theta(),
          atol=0.1,
          rtol=0.0,
        )
      }
    }
  })
}

///|
fn european_test_mc_price(
  process : @equity.GeneralizedBlackScholesProcess,
  payoff : &@valuation.Payoff,
  expiry : Double,
  samples : Int32,
  seed : UInt64,
  low_discrepancy : Bool,
) -> Double raise {
  let process_1d : &@processes.StochasticProcess1D = process
  let process_view : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let grid = @lattice.TimeGrid::new(expiry, 1)
  let path_source = if low_discrepancy {
    let generator = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    ).make_sequence_generator(1, seed)
    @montecarlo.McPathSource::from_path_generator(
      @montecarlo.PathGenerator::with_time_grid(
        process_view, grid, generator, false,
      ),
    )
  } else {
    let generator = @montecarlo.SingleVariate::pseudo_random().make_sequence_generator(
      1, seed,
    )
    @montecarlo.McPathSource::from_path_generator(
      @montecarlo.PathGenerator::with_time_grid(
        process_view, grid, generator, false,
      ),
    )
  }
  let discount = @yield.YieldTermStructure::discount_time(
    process.risk_free_rate().get(),
    expiry,
  )
  let model = @montecarlo.MonteCarloModel::with_general_statistics(
    path_source,
    path => discount * @valuation.Payoff::evaluate(payoff, path.back()),
    false,
  )
  model.addSamples(samples)
  model.sampleAccumulator().mean()
}

///|
test "europeanoption.cpp::testMcEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let (spot, dividend, risk_free, volatility, process) = european_test_consistency_market(
      today,
    )
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let expiry = today.add_days(360)
    // Adapted under K0064 to eight extreme combinations, preserving 40000
    // paths and the original one-percent value tolerance.
    for (kind, strike, q, r, vol) in european_test_fd_consistency_cases() {
      spot.set_value(100.0)
      dividend.set_value(q)
      risk_free.set_value(r)
      volatility.set_value(vol)
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        expiry,
      )
      let reference = european_test_option(payoff, exercise, analytic_engine)
      @testkit.assert_golden(
        european_test_mc_price(process, payoff, 1.0, 40000, 42UL, false),
        @valuation.Instrument::npv(reference),
        atol=1.0,
        rtol=0.0,
      )
    }
  })
}

///|
test "europeanoption.cpp::testQmcEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let (spot, dividend, risk_free, volatility, process) = european_test_consistency_market(
      today,
    )
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let expiry = today.add_days(360)
    // Adapted under K0064 to eight extreme combinations, preserving 4095
    // low-discrepancy samples and the original one-percent value tolerance.
    for (kind, strike, q, r, vol) in european_test_fd_consistency_cases() {
      spot.set_value(100.0)
      dividend.set_value(q)
      risk_free.set_value(r)
      volatility.set_value(vol)
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        expiry,
      )
      let reference = european_test_option(payoff, exercise, analytic_engine)
      @testkit.assert_golden(
        european_test_mc_price(process, payoff, 1.0, 4095, 0UL, true),
        @valuation.Instrument::npv(reference),
        atol=1.0,
        rtol=0.0,
      )
    }
  })
}

///|
test "europeanoption.cpp::testFFTEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let (spot, dividend, risk_free, volatility, process) = european_test_consistency_market(
      today,
    )
    let expiry = today.add_days(360)
    let fft_engine = @variancegamma.FFTVanillaEngine::new(process)
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    // Adapted under K0064 to the same eight extreme market combinations.
    for (kind, strike, q, r, vol) in european_test_fd_consistency_cases() {
      spot.set_value(100.0)
      dividend.set_value(q)
      risk_free.set_value(r)
      volatility.set_value(vol)
      let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
        kind, strike,
      )
      let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
        expiry,
      )
      let reference = european_test_option(payoff, exercise, analytic_engine)
      let calculated = european_test_option(payoff, exercise, fft_engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(calculated),
        @valuation.Instrument::npv(reference),
        atol=1.0,
        rtol=0.0,
      )
    }
  })
}

///|
test "europeanoption.cpp::testLocalVolatility" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let rates = [0.0357, 0.0349, 0.0341, 0.0355, 0.0359, 0.0368, 0.0386, 0.0401]
    let dates = [
      settlement,
      settlement.add_days(13),
      settlement.add_days(41),
      settlement.add_days(75),
      settlement.add_days(165),
      settlement.add_days(256),
      settlement.add_days(345),
      settlement.add_days(524),
      settlement.add_days(703),
    ]
    let zero_rates = [0.0357, ..rates]
    let risk_free_curve : &@yield.YieldTermStructure = @yield.InterpolatedZeroCurve::new(
      dates, zero_rates, dc,
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      settlement, 0.0, dc,
    )
    let strikes = [
      100.0, 500.0, 2000.0, 3400.0, 3600.0, 3800.0, 4000.0, 4200.0, 4400.0, 4500.0,
      4600.0, 4800.0, 5000.0, 5200.0, 5400.0, 5600.0, 7500.0, 10000.0, 20000.0, 30000.0,
    ]
    let volatility_rows = [
      [
        1.015873, 1.015873, 1.015873, 0.89729, 0.796493, 0.730914, 0.631335, 0.568895,
      ],
      [
        0.711309, 0.711309, 0.711309, 0.641309, 0.635593, 0.583653, 0.508045, 0.463182,
      ],
      [
        0.516034, 0.500534, 0.500534, 0.500534, 0.448706, 0.416661, 0.375470, 0.353442,
      ],
      [
        0.516034, 0.482263, 0.447713, 0.387703, 0.355064, 0.337438, 0.316966, 0.306859,
      ],
      [
        0.497587, 0.464373, 0.430764, 0.374052, 0.344336, 0.328607, 0.310619, 0.301865,
      ],
      [
        0.479511, 0.446815, 0.414194, 0.361010, 0.334204, 0.320301, 0.304664, 0.297180,
      ],
      [
        0.461866, 0.429645, 0.398092, 0.348638, 0.324680, 0.312512, 0.299082, 0.292785,
      ],
      [
        0.444801, 0.413014, 0.382634, 0.337026, 0.315788, 0.305239, 0.293855, 0.288660,
      ],
      [
        0.428604, 0.397219, 0.368109, 0.326282, 0.307555, 0.298483, 0.288972, 0.284791,
      ],
      [
        0.420971, 0.389782, 0.361317, 0.321274, 0.303697, 0.295302, 0.286655, 0.282948,
      ],
      [
        0.413749, 0.382754, 0.354917, 0.316532, 0.300016, 0.292251, 0.284420, 0.281164,
      ],
      [
        0.400889, 0.370272, 0.343525, 0.307904, 0.293204, 0.286549, 0.280189, 0.277767,
      ],
      [
        0.390685, 0.360399, 0.334344, 0.300507, 0.287149, 0.281380, 0.276271, 0.274588,
      ],
      [
        0.383477, 0.353434, 0.327580, 0.294408, 0.281867, 0.276746, 0.272655, 0.271617,
      ],
      [
        0.379106, 0.349214, 0.323160, 0.289618, 0.277362, 0.272641, 0.269332, 0.268846,
      ],
      [
        0.377073, 0.347258, 0.320776, 0.286077, 0.273617, 0.269057, 0.266293, 0.266265,
      ],
      [
        0.399925, 0.369232, 0.338895, 0.289042, 0.265509, 0.255589, 0.249308, 0.249665,
      ],
      [
        0.423432, 0.406891, 0.373720, 0.314667, 0.281009, 0.263281, 0.246451, 0.242166,
      ],
      [
        0.453704, 0.453704, 0.453704, 0.381255, 0.334578, 0.305527, 0.268909, 0.251367,
      ],
      [
        0.517748, 0.517748, 0.517748, 0.416577, 0.364770, 0.331595, 0.287423, 0.264285,
      ],
    ]
    let matrix = @linear_algebra.Matrix::from_rows(volatility_rows[:])
    let expiry_dates = dates[1:].to_array()
    let surface = @equityfx.BlackVarianceSurface::new(
      settlement,
      @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
      expiry_dates,
      strikes,
      matrix,
      dc,
    )
    surface.set_interpolation(@interpolations.Bicubic::interpolate)
    let vol_curve : &@equityfx.BlackVolTermStructure = surface
    let spot = @quotes.SimpleQuote::new(Some(4500.0))
    let process = european_test_process(
      spot, dividend_curve, risk_free_curve, vol_curve,
    )
    for date_index in [2, 4, 6, 8] {
      for strike_index in [3, 8, 13] {
        let strike = strikes[strike_index]
        let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
          @valuation.Call,
          strike,
        )
        let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
          dates[date_index],
        )
        let option = european_test_option(
          payoff,
          exercise,
          @vanilla_analytic.AnalyticEuropeanEngine::new(process),
        )
        let expected_npv = @valuation.Instrument::npv(option)
        let expected_delta = option.option.delta()
        let expected_gamma = option.option.gamma()
        option.set_pricing_engine(
          FdBlackScholesVanillaEngine::new(process, t_grid=200, x_grid=400),
        )
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected_npv,
          atol=0.0,
          rtol=0.001,
        )
        @testkit.assert_golden(
          option.option.delta(),
          expected_delta,
          atol=0.0,
          rtol=0.001,
        )
        @testkit.assert_golden(
          option.option.gamma(),
          expected_gamma,
          atol=0.0,
          rtol=0.001,
        )
        for
          scheme_desc in [
            @solvers.FdmSchemeDesc::douglas(),
            @solvers.FdmSchemeDesc::crank_nicolson(),
            @solvers.FdmSchemeDesc::modified_craig_sneyd(),
          ] {
          option.set_pricing_engine(
            FdBlackScholesVanillaEngine::new(
              process,
              t_grid=25,
              x_grid=100,
              scheme_desc~,
              local_vol=true,
              illegal_local_vol_overwrite=0.35,
            ),
          )
          @testkit.assert_golden(
            @valuation.Instrument::npv(option),
            expected_npv,
            atol=0.0,
            rtol=0.001,
          )
        }
      }
    }
  })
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

///|
fn european_test_implied_volatility_recovery(
  with_dividends : Bool,
) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let max_evaluations = 100
    let tolerance = 1.0e-6
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let volatility = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.0))
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      european_test_quote_handle(volatility),
      day_counter,
    )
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
    let types = [@valuation.Call, @valuation.Put]
    let strikes = [90.0, 99.5, 100.0, 100.5, 110.0]
    let lengths = [36, 180, 360, 1080]
    let underlyings = [90.0, 95.0, 99.9, 100.0, 100.1, 105.0, 110.0]
    let dividend_rates = [0.01, 0.05, 0.10]
    let risk_free_rates = [0.01, 0.05, 0.10]
    let volatilities = [0.01, 0.20, 0.30, 0.70, 0.90]
    for kind in types {
      for strike in strikes {
        for length in lengths {
          let expiry = today.add_days(length)
          let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
            expiry,
          )
          let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
            kind, strike,
          )
          let process = european_test_process(
            spot, dividend_curve, risk_free_curve, volatility_curve,
          )
          let option = european_test_option(
            payoff,
            exercise,
            @vanilla_analytic.AnalyticEuropeanEngine::new(process),
          )
          let dividends : Array[&@core.Dividend] = if with_dividends {
            @core.dividend_vector([today.add_days(length / 2)], [1.0])
          } else {
            []
          }
          if with_dividends {
            option.set_pricing_engine(
              @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
                process, dividends,
              ),
            )
          }
          for underlying in underlyings {
            for q in dividend_rates {
              for r in risk_free_rates {
                for vol in volatilities {
                  spot.set_value(underlying)
                  dividend_rate.set_value(q)
                  risk_free_rate.set_value(r)
                  volatility.set_value(vol)
                  let value = @valuation.Instrument::npv(option)
                  if value != 0.0 {
                    volatility.set_value(vol * 0.5)
                    if (value - @valuation.Instrument::npv(option)).abs() >
                      1.0e-12 {
                      let implied = if with_dividends {
                        vanilla_option_implied_volatility_with_dividends(
                          option,
                          value,
                          process,
                          dividends,
                          accuracy=tolerance,
                          max_evaluations~,
                        )
                      } else {
                        vanilla_option_implied_volatility(
                          option,
                          value,
                          process,
                          accuracy=tolerance,
                          max_evaluations~,
                        )
                      }
                      if (implied - vol).abs() > tolerance {
                        volatility.set_value(implied)
                        @testkit.assert_golden(
                          @valuation.Instrument::npv(option),
                          value,
                          atol=tolerance * underlying,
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
  })
}

///|
test "europeanoption.cpp::testImpliedVol" {
  european_test_implied_volatility_recovery(false)
}

///|
test "europeanoption.cpp::testImpliedVolWithDividends" {
  european_test_implied_volatility_recovery(true)
}

///|
test "europeanoption.cpp::testImpliedVolContainment" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.05))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.03))
    let volatility = @quotes.SimpleQuote::new(Some(0.20))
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
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      100.0,
    )
    let engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let option1 = european_test_option(payoff, exercise, engine)
    let option2 = european_test_option(payoff, exercise, engine)
    let reference = @valuation.Instrument::npv(option2)
    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(option2))
    let before = observer.verify()
    ignore(
      vanilla_option_implied_volatility(
        option1,
        reference * 1.5,
        process,
        accuracy=1.0e-6,
        max_evaluations=100,
      ),
    )
    let after = observer.verify()
    assert_eq(after, before)
    @valuation.Instrument::recalculate(option2)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option2),
      reference,
      atol=1.0e-8,
      rtol=0.0,
    )
    let before_quote_update = observer.verify()
    volatility.set_value(0.30)
    let after_quote_update = observer.verify()
    assert_true(after_quote_update > before_quote_update)
    assert_true(
      (@valuation.Instrument::npv(option2) - reference).abs() > 1.0e-8,
    )
  })
}
