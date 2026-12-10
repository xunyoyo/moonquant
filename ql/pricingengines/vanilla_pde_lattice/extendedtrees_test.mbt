// Ported from QuantLib v1.44 test-suite/extendedtrees.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2007 Ferdinando Ametrano
// Copyright (C) 2003, 2007, 2008 StatPro Italia srl

///|
fn extendedtrees_adapter(
  tree : &@extended_lattices.ExtendedBinomialTree,
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let adapter = @extended_lattices.ExtendedBinomialTreeAdapter::new(
    tree, process, maturity, steps,
  )
  let tree : &@methods_lattices.BinomialTree = adapter
  tree
}

///|
fn extendedtrees_jr_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@extended_lattices.ExtendedBinomialTree = @extended_lattices.ExtendedJarrowRudd::new(
    process, maturity, steps, strike,
  )
  extendedtrees_adapter(tree, process, maturity, steps)
}

///|
fn extendedtrees_crr_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@extended_lattices.ExtendedBinomialTree = @extended_lattices.ExtendedCoxRossRubinstein::new(
    process, maturity, steps, strike,
  )
  extendedtrees_adapter(tree, process, maturity, steps)
}

///|
fn extendedtrees_eqp_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@extended_lattices.ExtendedBinomialTree = @extended_lattices.ExtendedAdditiveEQPBinomialTree::new(
    process, maturity, steps, strike,
  )
  extendedtrees_adapter(tree, process, maturity, steps)
}

///|
fn extendedtrees_tgeo_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@extended_lattices.ExtendedBinomialTree = @extended_lattices.ExtendedTrigeorgis::new(
    process, maturity, steps, strike,
  )
  extendedtrees_adapter(tree, process, maturity, steps)
}

///|
fn extendedtrees_tian_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@extended_lattices.ExtendedBinomialTree = @extended_lattices.ExtendedTian::new(
    process, maturity, steps, strike,
  )
  extendedtrees_adapter(tree, process, maturity, steps)
}

///|
fn extendedtrees_lr_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@extended_lattices.ExtendedBinomialTree = @extended_lattices.ExtendedLeisenReimer::new(
    process, maturity, steps, strike,
  )
  extendedtrees_adapter(tree, process, maturity, steps)
}

///|
fn extendedtrees_joshi_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@extended_lattices.ExtendedBinomialTree = @extended_lattices.ExtendedJoshi4::new(
    process, maturity, steps, strike,
  )
  extendedtrees_adapter(tree, process, maturity, steps)
}

///|
fn extendedtrees_assert_relative_error(
  calculated : Double,
  expected : Double,
  reference : Double,
  tolerance : Double,
) -> Unit raise {
  let error = if reference != 0.0 {
    (expected - calculated).abs() / reference
  } else {
    (expected - calculated).abs()
  }
  @testkit.assert_golden(error, 0.0, atol=tolerance, rtol=0.0)
}

///|
fn extendedtrees_test_engine_consistency(
  tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError,
  steps : Int32,
  value_tolerance : Double,
  delta_tolerance : Double,
  gamma_tolerance : Double,
  theta_tolerance : Double,
) -> Unit raise {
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
  let analytic_process = european_test_process(
    spot, dividend_curve, risk_free_curve, volatility_curve,
  )
  let tree_process = european_test_process(
    spot, dividend_curve, risk_free_curve, volatility_curve,
  )
  let types = [@valuation.Call, @valuation.Put]
  let strikes = [75.0, 100.0, 125.0]
  let underlyings = [100.0]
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
        analytic_process,
      )
      let reference_option = european_test_option(
        payoff, exercise, analytic_engine,
      )
      let binomial_engine = BinomialVanillaEngine::new(
        tree_process, steps, tree_factory,
      )
      let option = european_test_option(payoff, exercise, binomial_engine)
      for underlying in underlyings {
        for q in dividend_rates {
          for r in risk_free_rates {
            for vol in volatilities {
              spot.set_value(underlying)
              dividend_rate.set_value(q)
              risk_free_rate.set_value(r)
              volatility.set_value(vol)
              let expected_value = @valuation.Instrument::npv(reference_option)
              let calculated_value = @valuation.Instrument::npv(option)
              extendedtrees_assert_relative_error(
                calculated_value, expected_value, underlying, value_tolerance,
              )
              if calculated_value > underlying * 1.0e-5 {
                extendedtrees_assert_relative_error(
                  option.option.delta(),
                  reference_option.option.delta(),
                  underlying,
                  delta_tolerance,
                )
                extendedtrees_assert_relative_error(
                  option.option.gamma(),
                  reference_option.option.gamma(),
                  underlying,
                  gamma_tolerance,
                )
                extendedtrees_assert_relative_error(
                  option.option.theta(),
                  reference_option.option.theta(),
                  underlying,
                  theta_tolerance,
                )
              }
            }
          }
        }
      }
    }
  }
}

///|
test "extendedtrees.cpp::testCRRBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    extendedtrees_test_engine_consistency(
      extendedtrees_crr_factory, 501, 0.02, 1.0e-3, 1.0e-4, 0.03,
    )
  })
}

///|
test "extendedtrees.cpp::testEQPBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    extendedtrees_test_engine_consistency(
      extendedtrees_eqp_factory, 501, 0.02, 1.0e-3, 1.0e-4, 0.03,
    )
  })
}

///|
test "extendedtrees.cpp::testJOSHIBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    extendedtrees_test_engine_consistency(
      extendedtrees_joshi_factory, 251, 1.0e-7, 1.0e-3, 1.0e-4, 0.03,
    )
  })
}

///|
test "extendedtrees.cpp::testJRBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    extendedtrees_test_engine_consistency(
      extendedtrees_jr_factory, 251, 0.002, 1.0e-3, 1.0e-4, 0.03,
    )
  })
}

///|
test "extendedtrees.cpp::testLRBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    extendedtrees_test_engine_consistency(
      extendedtrees_lr_factory, 251, 1.0e-6, 1.0e-3, 1.0e-4, 0.03,
    )
  })
}

///|
test "extendedtrees.cpp::testTGEOBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    extendedtrees_test_engine_consistency(
      extendedtrees_tgeo_factory, 251, 0.002, 1.0e-3, 1.0e-4, 0.03,
    )
  })
}

///|
test "extendedtrees.cpp::testTIANBinomialEngines" {
  @observe.with_saved_settings(fn() raise {
    extendedtrees_test_engine_consistency(
      extendedtrees_tian_factory, 251, 0.002, 1.0e-3, 1.0e-4, 0.03,
    )
  })
}
