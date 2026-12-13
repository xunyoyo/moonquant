// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytichestonengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytichestonengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2008 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
fn analytic_heston_test_model() -> @equity.HestonModel raise @base.QlError {
  let today = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  analytic_heston_test_model_with_day_counters(today, day_counter, day_counter)
}

///|
fn analytic_heston_test_model_with_day_counters(
  today : @time.Date,
  risk_free_day_counter : @time.DayCounter,
  dividend_day_counter : @time.DayCounter,
) -> @equity.HestonModel raise @base.QlError {
  let risk_free_curve = @yield.FlatForward::with_rate(
    today, 0.05, risk_free_day_counter,
  )
  let dividend_curve = @yield.FlatForward::with_rate(
    today, 0.02, dividend_day_counter,
  )
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(Some(risk_free_curve))
  dividend.link_to(Some(dividend_curve))
  let process = @heston.HestonProcess::new(
    risk_free,
    dividend,
    @quotes.make_quote_handle(100.0),
    0.04,
    1.5,
    0.04,
    0.3,
    -0.7,
  )
  @equity.HestonModel::new(process)
}

///|
test "AnalyticHestonEngine publishes itself through erased engine casts" {
  let model = analytic_heston_test_model()
  let engines = [
    AnalyticHestonEngine::with_integration(
      model,
      Gatheral,
      @integrals.FourierIntegration::gauss_laguerre(integration_order=16),
    ),
    AnalyticHestonEngine::new(model, integration_order=16),
    AnalyticHestonEngine::with_tolerance(model, 1.0e-6, 64),
  ]
  let results = engines.map(engine => {
    @instruments.OneAssetOptionEngine::core(engine).get_results().instrument_results
  })
  for result in results {
    result.set_values(value=1.0)
  }
  for index, engine in engines {
    let erased : &@valuation.AbstractPricingEngine = engine
    guard @instruments.as_one_asset_option_engine(erased) is Some(restored) else {
      fail("expected the erased analytic Heston engine to be recoverable")
    }
    @valuation.AbstractPricingEngine::reset(restored)
    for i, result in results {
      assert_eq(result.value, if i <= index { None } else { Some(1.0) })
    }
  }
}

///|
test "AnalyticHestonEngine date pricing discounts each curve by date" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let risk_free_dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let dividend_dc = @daycounters.Actual360::new().to_day_counter()
    let model = analytic_heston_test_model_with_day_counters(
      today, risk_free_dc, dividend_dc,
    )
    let engine = AnalyticHestonEngine::new(model, integration_order=64)
    let maturity = today.add_days(365)
    let call = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let put = @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0)
    let date_value = engine.price_vanilla_payoff_at_date(call, maturity)
    let time_value = engine.price_vanilla_payoff(call, 1.0)
    assert_true((date_value - time_value).abs() > 5.0e-3)
    let put_value = engine.price_vanilla_payoff_at_date(put, maturity)
    let parity = 100.0 *
      (@core_math.exp(-0.02 * (365.0 / 360.0)) - @core_math.exp(-0.05))
    assert_true((date_value - put_value - parity).abs() < 1.0e-10)

    let option = @instruments.OneAssetOption::new(
      call,
      @valuation.EuropeanExercise::new(maturity),
    )
    option.set_pricing_engine(engine)
    assert_true(
      (@valuation.Instrument::npv(option) - date_value).abs() < 1.0e-10,
    )
  })
}

///|
test "AnalyticHestonEngine rejects cash-or-nothing payoffs" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @instruments.OneAssetOption::new(
      @instruments.CashOrNothingPayoff::new(@valuation.Call, 100.0, 10.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    option.set_pricing_engine(
      AnalyticHestonEngine::new(analytic_heston_test_model()),
    )
    let result : Result[Double, Error] = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    match result {
      Err(@base.QlError::Requirement(message)) =>
        assert_true(message.contains("non plain vanilla payoff given"))
      _ => fail("expected non-plain-vanilla payoff rejection")
    }
  })
}

///|
test "AnalyticHestonEngine characteristic function normalizes at zero" {
  let engine = AnalyticHestonEngine::new(analytic_heston_test_model())
  let zero = @complex.Complex::new(0.0)
  let log_value = engine.ln_chf(zero, 1.0)
  let value = engine.chf(zero, 1.0)
  assert_true(@math.close_enough(log_value.real(), 0.0))
  assert_true(@math.close_enough(log_value.imag(), 0.0))
  assert_true(@math.close_enough(value.real(), 1.0))
  assert_true(@math.close_enough(value.imag(), 0.0))
}

///|
test "AnalyticHestonEngine chooses optimal control variate by parameters" {
  assert_true(
    AnalyticHestonEngine::optimal_control_variate(
      1.0, 0.04, 1.5, 0.04, 0.3, -0.7,
    ) ==
    AngledContour,
  )
  assert_true(
    AnalyticHestonEngine::optimal_control_variate(
      0.3, 0.001, 0.2, 0.001, 0.8, 0.1,
    ) ==
    AsymptoticChF,
  )
}

///|
test "OptimalAlpha moment bounds and minimum searches" {
  let engine = AnalyticHestonEngine::new(analytic_heston_test_model())
  let optimizer = OptimalAlpha::new(1.0, engine)
  let lower_moment_root = optimizer.k(2.0 * @base.M_PI, -1)
  let upper_moment_root = optimizer.k(2.0 * @base.M_PI, 1)
  assert_true(optimizer.k(0.0, -1) < optimizer.k(0.0, 1))
  assert_true(lower_moment_root < optimizer.k(0.0, -1))
  assert_true(upper_moment_root > optimizer.k(0.0, 1))

  let maximum_alpha = optimizer.alpha_max(100.0)
  let minimum_alpha = optimizer.alpha_min(100.0)
  assert_true(maximum_alpha >= 0.0)
  assert_true(minimum_alpha <= -1.0)
  let right_minimum = optimizer.alpha_greater_zero(100.0)
  let right_evaluations = optimizer.number_of_evaluations()
  let left_minimum = optimizer.alpha_smaller_minus_one(100.0)
  let both_search_evaluations = optimizer.number_of_evaluations()
  assert_true(right_minimum.0 > 0.0)
  assert_true(left_minimum.0 < -1.0)
  assert_true(right_evaluations > 0 && right_evaluations < 66)
  let left_evaluations = both_search_evaluations - right_evaluations
  assert_true(left_evaluations > 0 && left_evaluations < 66)
  let alpha = optimizer.operator(100.0)
  assert_eq(optimizer.number_of_evaluations(), 2 * both_search_evaluations)
  assert_true(alpha.is_finite())
  assert_true(alpha <= -1.0 || alpha >= 0.0 || @math.close_enough(alpha, -0.5))
}

///|
test "AndersenPiterbarg control variate helper evaluates finite values" {
  let engine = AnalyticHestonEngine::new(analytic_heston_test_model())
  let helper = APHelper::new(1.0, 103.0, 100.0, AndersenPiterbarg, engine)
  assert_true(helper.control_variate_value() > 0.0)
  assert_true(helper.evaluate(0.5).is_finite())
}

///|
test "AnalyticHestonEngine control variates cover all formulas" {
  let engine = AnalyticHestonEngine::new(analytic_heston_test_model())
  for
    formula in [
      @vanilla_heston.AndersenPiterbargOptCV,
      @vanilla_heston.AsymptoticChF,
      @vanilla_heston.AngledContour,
      @vanilla_heston.AngledContourNoCV,
    ] {
    let helper = @vanilla_heston.APHelper::new(
      1.0, 103.0, 100.0, formula, engine,
    )
    assert_true(helper.control_variate_value().is_finite())
    assert_true(helper.evaluate(0.5).is_finite())
  }
}

///|
fn flat_curve_handle(
  reference : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve = @yield.FlatForward::with_rate(
    reference,
    rate,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
/// Regression: the Gatheral/BranchCorrection log-moneyness must be
/// ln(s0) - ln(ratio) - ln(strike) with ratio = riskFreeDiscount /
/// dividendDiscount (C++ Fj_Helper dd_ - sx_). The sign of ln(ratio) was
/// wrong, which is invisible whenever r == q.
///
/// Expected values come from QuantLib-Python 1.44, engine
/// AnalyticHestonEngine(model, Gatheral, FourierIntegration.gaussLaguerre(144)):
/// r = 6%, q = 0 (EquityOption example) and r = 6%, q = 2%.
test "AnalyticHestonEngine Gatheral and BranchCorrection match QuantLib when r differs from q" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(1998, 5, 15)
    let settlement = @time.Date::new(1998, 5, 17)
    let maturity = @time.Date::new(1999, 5, 17)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.make_quote_handle(36.0)
    let cases : Array[
      (Double, Double, Double, Double, Double, Double, Double, Double),
    ] = [
      // q, v0, kappa, theta, sigma, rho, call, put
      (0.0, 0.04, 1.0, 0.04, 0.001, 0.0, 2.1737250135163144, 3.844306356886257),
      (0.02, 0.04, 1.5, 0.05, 0.4, -0.7, 1.628724309373938, 4.012153413700691),
    ]
    for case in cases {
      let (q, v0, kappa, theta, sigma, rho, expected_call, expected_put) = case
      let process = @heston.HestonProcess::new(
        flat_curve_handle(settlement, 0.06),
        flat_curve_handle(settlement, q),
        spot,
        v0,
        kappa,
        theta,
        sigma,
        rho,
      )
      let model = @equity.HestonModel::new(process)
      for
        formula in [
          @vanilla_heston.ComplexLogFormula::Gatheral,
          @vanilla_heston.ComplexLogFormula::BranchCorrection,
        ] {
        let engine = AnalyticHestonEngine::with_integration(
          model,
          formula,
          @integrals.FourierIntegration::gauss_laguerre(integration_order=144),
        )
        for
          kind in [
            (@valuation.Call, expected_call),
            (@valuation.Put, expected_put),
          ] {
          let option = @instruments.OneAssetOption::new(
            @instruments.PlainVanillaPayoff::new(kind.0, 40.0),
            @valuation.EuropeanExercise::new(maturity),
          )
          option.set_pricing_engine(engine)
          let value = @valuation.Instrument::npv(option)
          assert_true((value - kind.1).abs() / kind.1 < 1.0e-8)
        }
      }
    }
  })
}
