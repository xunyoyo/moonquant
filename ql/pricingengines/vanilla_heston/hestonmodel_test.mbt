// Ported from QuantLib v1.44 test-suite/hestonmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007, 2009, 2010, 2012, 2014, 2017 Klaus Spanderen
// Copyright (C) 2022 Ignacio Anguita

///|
test "hestonmodel.cpp::testAnalyticVsBlack" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let exercise_date = settlement.add_period(
      @time.Period::new(6, @time.Months),
    )
    let risk_free_curve = @yield.FlatForward::with_rate(
      settlement, 0.1, day_counter,
    )
    let dividend_curve = @yield.FlatForward::with_rate(
      settlement, 0.04, day_counter,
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
      @quotes.make_quote_handle(32.0),
      0.05,
      5.0,
      0.05,
      1.0e-4,
      0.0,
    )
    let model = @equity.HestonModel::new(process)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 30.0)
    let exercise = @valuation.EuropeanExercise::new(exercise_date)
    let option = @instruments.OneAssetOption::new(payoff, exercise)
    let maturity = @processes.StochasticProcess::time(process, exercise_date)
    let forward = 32.0 * @core_math.exp((0.1 - 0.04) * maturity)
    let discount = @core_math.exp(-0.1 * maturity)
    let expected = @formulas.black_formula(
      @valuation.Put,
      30.0,
      forward,
      (0.05 * maturity).sqrt(),
      discount~,
    )

    option.set_pricing_engine(
      AnalyticHestonEngine::new(model, integration_order=144),
    )
    let analytic_value = @valuation.Instrument::npv(option)
    assert_true((analytic_value - expected).abs() <= 2.0e-7)

    option.set_pricing_engine(
      FdHestonVanillaEngine::new(model, t_grid=200, x_grid=200, v_grid=100),
    )
    let fd_value = @valuation.Instrument::npv(option)
    assert_true((fd_value - expected).abs() <= 1.0e-3)
  })
}

///|
test "hestonmodel.cpp::testOptimalControlVariateChoice" {
  let t = 2.0
  let calculated = AnalyticHestonEngine::optimal_control_variate(
    t, 0.0225, 0.1, 0.01, 2.0, 0.5,
  )
  assert_true(calculated == AsymptoticChF)

  let calculated = AnalyticHestonEngine::optimal_control_variate(
    t, 0.0225, 0.1, 0.01, 0.05, 0.5,
  )
  assert_true(calculated == AngledContour)

  let calculated = AnalyticHestonEngine::optimal_control_variate(
    t, 0.5, 0.1, 0.01, 2.0, 0.5,
  )
  assert_true(calculated == AngledContour)
}

///|
test "hestonmodel.cpp::testAnalyticVsCached" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let exercise_date = @time.Date::new(2005, 3, 28)
    let risk_free_curve = @yield.FlatForward::with_rate(
      settlement, 0.0225, day_counter,
    )
    let dividend_curve = @yield.FlatForward::with_rate(
      settlement, 0.02, day_counter,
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
      @quotes.make_quote_handle(1.0),
      0.1,
      3.16,
      0.09,
      0.4,
      -0.2,
    )
    let model = @equity.HestonModel::new(process)
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 1.05),
      @valuation.EuropeanExercise::new(exercise_date),
    )
    option.set_pricing_engine(
      AnalyticHestonEngine::new(model, integration_order=64),
    )
    assert_true(
      (@valuation.Instrument::npv(option) - 0.0404774515).abs() <= 1.0e-8,
    )

    let strikes = [0.9, 1.0, 1.1]
    let expected = [0.1330371, 0.0641016, 0.0270645]
    let prices = Array::make(6, 0.0)
    for i in 0..<6 {
      let date = @time.Date::new(2005, 9, 8 + i / 3)
      let risk_free_curve = @yield.FlatForward::with_rate(
        settlement, 0.05, day_counter,
      )
      let dividend_curve = @yield.FlatForward::with_rate(
        settlement, 0.02, day_counter,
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
      let spot = @yield.YieldTermStructure::discount_time(risk_free_curve, 0.7) /
        @yield.YieldTermStructure::discount_time(dividend_curve, 0.7)
      let process = @heston.HestonProcess::new(
        risk_free,
        dividend,
        @quotes.make_quote_handle(spot),
        0.09,
        1.2,
        0.08,
        1.8,
        -0.45,
      )
      let model = @equity.HestonModel::new(process)
      let option = @instruments.OneAssetOption::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, strikes[i % 3]),
        @valuation.EuropeanExercise::new(date),
      )
      option.set_pricing_engine(AnalyticHestonEngine::new(model))
      prices[i] = @valuation.Instrument::npv(option)
    }
    let t1 = @time.DayCounter::year_fraction(
      day_counter,
      settlement,
      @time.Date::new(2005, 9, 8),
    )
    let t2 = @time.DayCounter::year_fraction(
      day_counter,
      settlement,
      @time.Date::new(2005, 9, 9),
    )
    for i in 0..<3 {
      let interpolated = prices[i] +
        (prices[i + 3] - prices[i]) / (t2 - t1) * (0.7 - t1)
      assert_true((interpolated - expected[i]).abs() <= 100.0e-8)
    }
  })
}

///|
test "hestonmodel.cpp::testCharacteristicFct" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2017, 3, 30)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free_curve = @yield.FlatForward::with_rate(
      settlement, 0.35, day_counter,
    )
    let dividend_curve = @yield.FlatForward::with_rate(
      settlement, 0.17, day_counter,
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
      0.1,
      2.0,
      0.15,
      0.8,
      -0.85,
    )
    let model = @equity.HestonModel::new(process)
    let cos_engine = COSHestonEngine::new(model)
    let analytic_engine = AnalyticHestonEngine::new(model)
    let tolerance = 100.0 * @base.QL_EPSILON
    for u in [1.0, 0.45, 3.0, 4.0] {
      for t in [0.01, 23.2, 3.2] {
        let cos_value = cos_engine.chF(u, t)
        let analytic_value = analytic_engine.chf(@complex.Complex::new(u), t)
        assert_true(
          @complex.Complex::abs(analytic_value - cos_value) <= tolerance,
        )
      }
    }
  })
}

///|
test "hestonmodel.cpp::testHestonEngineIntegration" {
  let integration = @integrals.FourierIntegration::gauss_lobatto(
    1.0e-12, 1.0e-12,
  )
  let value_with_bound = integration.calculate_with_bound(1.0, x => x * x, 1.0)
  let calls = @ref.Ref::new(0)
  let value_with_callback = integration.calculate(1.0, x => x * x, max_bound=() => {
    calls.val += 1
    1.0
  })
  assert_true(calls.val > 0)
  assert_true((value_with_bound - 1.0 / 3.0).abs() <= 1.0e-10)
  assert_true((value_with_callback - 1.0 / 3.0).abs() <= 1.0e-10)
}

///|
test "hestonmodel.cpp::testOptimalAlphaKmax" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2022, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let zero_curve = @yield.FlatForward::with_rate(today, 0.0, day_counter)
    let zero_rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    zero_rate.link_to(Some(zero_curve))
    let spot = @quotes.make_quote_handle(75.0)
    let cases = [
      (0.1, 1.2, 0.2, 0.2, -0.8, 3.22615),
      (0.1, 1.2, 0.2, 1.5, 0.9, 0.31137),
      (0.1, 1.2, 0.2, 2.25, 0.9, 0.11940),
      (0.1, 1.0, 0.2, 2.0, 0.5, 0.28006),
    ]
    for row in cases {
      let (v0, kappa, theta, sigma, rho, expected) = row
      let process = @heston.HestonProcess::new(
        zero_rate, zero_rate, spot, v0, kappa, theta, sigma, rho,
      )
      let model = @equity.HestonModel::new(process)
      let alpha = OptimalAlpha::new(2.0, AnalyticHestonEngine::new(model)).alpha_greater_zero(
          100.0,
        ).0
      assert_true((alpha - expected).abs() <= 1.0e-4)
    }
  })
}

///|
test "hestonmodel.cpp::testOptimalAlphaKmin" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2023, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let zero_curve = @yield.FlatForward::with_rate(today, 0.0, day_counter)
    let zero_rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    zero_rate.link_to(Some(zero_curve))
    let process = @heston.HestonProcess::new(
      zero_rate,
      zero_rate,
      @quotes.make_quote_handle(150.0),
      0.01,
      0.1,
      0.01,
      2.0,
      0.8,
    )
    let model = @equity.HestonModel::new(process)
    let analytic_engine = AnalyticHestonEngine::with_integration(
      model,
      Gatheral,
      @integrals.FourierIntegration::gauss_lobatto(
        @base.null(),
        1.0e-12,
        max_evaluations=100000,
      ),
      andersen_piterbarg_epsilon=1.0e-40,
    )
    let alpha_star = OptimalAlpha::new(1.0, analytic_engine).alpha_smaller_minus_one(
        100.0,
      ).0
    assert_true((alpha_star + 3.71).abs() <= 0.0051)

    let maturity = today.add_period(@time.Period::new(15, @time.Months))
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let option = @instruments.OneAssetOption::new(payoff, exercise)
    option.set_pricing_engine(analytic_engine)
    let expected = @valuation.Instrument::npv(option)

    let angled_contour_engine = AnalyticHestonEngine::with_integration(
      model,
      AngledContour,
      @integrals.FourierIntegration::gauss_lobatto(
        @base.null(),
        1.0e-12,
        max_evaluations=5000,
      ),
      andersen_piterbarg_epsilon=1.0e-40,
    )
    option.set_pricing_engine(angled_contour_engine)
    let angled_value = @valuation.Instrument::npv(option)
    assert_true((angled_value - expected).abs() / expected <= 1.0e-10)

    option.set_pricing_engine(ExponentialFittingHestonEngine::new(model))
    let fitted_value = @valuation.Instrument::npv(option)
    assert_true(
      (fitted_value - expected).abs() / expected <= 1.0e-8,
      msg="Exponential fitting NPV \{fitted_value}, Gatheral NPV \{expected}",
    )
  })
}

///|
fn heston_reference_curve(
  today : @time.Date,
  rate : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, rate, day_counter,
  )
  let handle = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  handle
}

///|
test "hestonmodel.cpp::testCosHestonEngine" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2017, 2, 7)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let process = @heston.HestonProcess::new(
      heston_reference_curve(today, 0.15, dc),
      heston_reference_curve(today, 0.07, dc),
      @quotes.make_quote_handle(100.0),
      0.1,
      4.0,
      0.22,
      1.8,
      -0.75,
    )
    let model = @equity.HestonModel::new(process)
    let engine = COSHestonEngine::new(model, l=25.0, n=600)
    let exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(1, @time.Years)),
    )
    let cases : Array[(@valuation.OptionType, Double, Double)] = [
      (Call, 120.0, 9.364410588426075),
      (Call, 250.0, 0.01036797658132471),
      (Put, 80.0, 5.319092971836708),
      (Put, 10.0, 0.01032681906278383),
    ]
    for row in cases {
      let (option_type, strike, expected) = row
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "hestonmodel.cpp::testCosHestonEngineTruncation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 8, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free = heston_reference_curve(today, 0.0, dc)
    let dividend = heston_reference_curve(today, 0.0, dc)
    let process = @heston.HestonProcess::new(
      risk_free,
      dividend,
      @quotes.make_quote_handle(100.0),
      0.007,
      0.8,
      0.007,
      0.1,
      -0.2,
    )
    let model = @equity.HestonModel::new(process)
    let payoff = @instruments.PlainVanillaPayoff::new(Call, 200.0)
    let exercise = @valuation.EuropeanExercise::new(
      @time.Date::new(2022, 8, 23),
    )
    let option = @options.VanillaOption::new(payoff, exercise)
    option.set_pricing_engine(COSHestonEngine::new(model))
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      0.0,
      atol=1.0e-7,
      rtol=0.0,
    )
  })
}

///|
fn heston_cached_model(
  today : @time.Date,
  dc : @time.DayCounter,
  spot : Double,
  r : Double,
  q : Double,
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
) -> @equity.HestonModel raise {
  @equity.HestonModel::new(
    @heston.HestonProcess::new(
      heston_reference_curve(today, r, dc),
      heston_reference_curve(today, q, dc),
      @quotes.make_quote_handle(spot),
      v0,
      kappa,
      theta,
      sigma,
      rho,
    ),
  )
}

///|
fn heston_isda() -> @time.DayCounter {
  @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter()
}

///|
test "hestonmodel.cpp::testFdVanillaVsCached" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = heston_cached_model(
      today,
      heston_isda(),
      1.05,
      0.7,
      0.4,
      0.3,
      1.16,
      0.2,
      0.8,
      0.8,
    )
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 1.05),
      @valuation.EuropeanExercise::new(@time.Date::new(2005, 3, 28)),
    )
    option.set_pricing_engine(
      MakeFdHestonVanillaEngine::new(model)
      .withTGrid(100)
      .withXGrid(200)
      .withVGrid(100)
      .build(),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      0.06325,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "hestonmodel.cpp::testFdVanillaWithDividendsVsCached" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = heston_cached_model(
      today,
      heston_isda(),
      100.0,
      0.05,
      0.0,
      0.04,
      1.0,
      0.04,
      0.001,
      0.0,
    )
    let maturity = @time.Date::new(2006, 3, 28)
    let dates = []
    let amounts = []
    let first_dividend = today.add_period(@time.Period::new(3, @time.Months))
    for payment = first_dividend; payment < maturity; {
      dates.push(payment)
      amounts.push(1.0)
      continue payment.add_period(@time.Period::new(6, @time.Months))
    }
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 95.0),
      @valuation.EuropeanExercise::new(maturity),
    )
    option.set_pricing_engine(
      MakeFdHestonVanillaEngine::new(model)
      .withCashDividends(dates, amounts)
      .withTGrid(200)
      .withXGrid(400)
      .withVGrid(100)
      .build(),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      12.946,
      atol=5.0e-3,
      rtol=0.0,
    )
  })
}

///|
test "hestonmodel.cpp::testMultipleStrikesEngine" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = @valuation.EuropeanExercise::new(
      @time.Date::new(2006, 3, 28),
    )
    let model = heston_cached_model(
      today,
      heston_isda(),
      1.05,
      0.06,
      0.02,
      0.16,
      2.5,
      0.09,
      0.8,
      -0.8,
    )
    let strikes = [1.0, 0.5, 0.75, 1.5, 2.0]
    let single = FdHestonVanillaEngine::new(
      model,
      t_grid=20,
      x_grid=400,
      v_grid=50,
    )
    let multi = FdHestonVanillaEngine::new(
      model,
      t_grid=20,
      x_grid=400,
      v_grid=50,
    )
    multi.enableMultipleStrikesCaching(strikes)
    for strike in strikes {
      let option = @instruments.OneAssetOption::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, strike),
        exercise,
      )
      option.set_pricing_engine(multi)
      let npv = @valuation.Instrument::npv(option)
      let delta = option.delta()
      let gamma = option.gamma()
      let theta = option.theta()
      option.set_pricing_engine(single)
      let expected_npv = @valuation.Instrument::npv(option)
      let expected_delta = option.delta()
      let expected_gamma = option.gamma()
      let expected_theta = option.theta()
      let relative_tolerance = 5.0e-3
      assert_true(
        (npv - expected_npv).abs() / expected_npv <= relative_tolerance,
      )
      assert_true(
        (delta - expected_delta).abs() / expected_delta <= relative_tolerance,
      )
      assert_true(
        (gamma - expected_gamma).abs() / expected_gamma <= relative_tolerance,
      )
      assert_true(
        (theta - expected_theta).abs() / expected_theta <= relative_tolerance,
      )
    }
  })
}

///|
test "hestonmodel.cpp::testCosHestonCumulants" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2017, 2, 7)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let model = heston_cached_model(
      today, dc, 100.0, 0.15, 0.075, 0.1, 4.0, 0.25, 0.4, -0.75,
    )
    let engine = COSHestonEngine::new(model)
    for t = 0.01; t < 41.0; t = t + t {
      let imaginary_unit = @complex.Complex::new(0.0, imag=1.0)
      for
        (order, step, points, actual, tolerance) in [
          (1, 1.0e-5, 5, engine.c1(t), 1.0e-7),
          (2, 1.0e-2, 5, engine.c2(t), 1.0e-7),
          (3, 5.0e-3, 7, engine.c3(t), 1.0e-7),
          (4, 5.0e-2, 9, engine.c4(t), 10.0 * 1.0e-7),
        ] {
        let alpha = for n = 1, alpha = imaginary_unit; n < order; {
          continue n + 1, alpha * imaginary_unit
        } nobreak {
          alpha
        }
        let log_cf = u => (engine.chF(u, t).log() / alpha).real()
        let expected = @grid.NumericalDifferentiation::with_scheme(
          u => log_cf(u),
          order,
          step,
          points,
          @grid.Central,
        ).evaluate(0.0)
        @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
      }
    }
  })
}

///|
test "hestonmodel.cpp::testAndersenPiterbargConvergence" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let model = heston_cached_model(
      today, dc, 100.0, 0.01, 0.02, 0.04, 4.0, 0.25, 1.0, -0.5,
    )
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(@time.Date::new(2003, 7, 5)),
    )
    let reference = 16.070154917028834278213466703938231827658768230714
    let diffs = [
      0.0892433814611486298, 0.00013096156482816923, 1.34107015270501506e-07, 1.22913235145460931e-10,
      1.24344978758017533e-13,
    ]
    for i, diff in diffs {
      option.set_pricing_engine(
        AnalyticHestonEngine::with_integration(
          model,
          AndersenPiterbarg,
          @integrals.FourierIntegration::discrete_trapezoid(
            evaluations=10 * (i + 1),
          ),
          andersen_piterbarg_epsilon=1.0e-13,
        ),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        reference,
        atol=1.25 * diff,
        rtol=0.0,
      )
    }
  })
}

///|
fn heston_constant_parameter(
  value : Double,
  constraint : @optimization.Constraint,
) -> @models.Parameter raise {
  @models.ParameterLike::parameter(
    @models.ConstantParameter::with_value(value, constraint),
  )
}

///|
fn heston_ptd_constant_model(
  r : @observe.Handle[&@yield.YieldTermStructure],
  q : @observe.Handle[&@yield.YieldTermStructure],
  spot : @observe.Handle[&@quotes.Quote],
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
  grid : @lattice.TimeGrid,
) -> @equity.PiecewiseTimeDependentHestonModel raise {
  let positive = @optimization.PositiveConstraint::new()
  @equity.PiecewiseTimeDependentHestonModel::new(
    r,
    q,
    spot,
    v0,
    heston_constant_parameter(theta, positive),
    heston_constant_parameter(kappa, positive),
    heston_constant_parameter(sigma, positive),
    heston_constant_parameter(
      rho,
      @optimization.BoundaryConstraint::new(-1.0, 1.0),
    ),
    grid,
  )
}

///|
test "hestonmodel.cpp::testPiecewiseTimeDependentChFvsHestonChF" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2017, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = @time.Date::new(2018, 7, 5)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let r = heston_reference_curve(today, 0.01, dc)
    let q = heston_reference_curve(today, 0.02, dc)
    let spot = @quotes.make_quote_handle(100.0)
    let constant = AnalyticHestonEngine::new(
      @equity.HestonModel::new(
        @heston.HestonProcess::new(r, q, spot, 0.04, 4.0, 0.25, 1.0, -0.5),
      ),
    )
    let ptd = AnalyticPTDHestonEngine::new(
      heston_ptd_constant_model(
        r,
        q,
        spot,
        0.04,
        4.0,
        0.25,
        1.0,
        -0.5,
        @lattice.TimeGrid::new(dc.year_fraction(today, maturity), 10),
      ),
    )
    for radius = 0.1; radius < 4.0; radius = radius + 0.25 {
      for phi = 0.0; phi < 360.0; phi = phi + 60.0 {
        let z = @complex.Complex::new(0.0, imag=phi).exp() *
          @complex.Complex::new(radius)
        for t = 0.1; t <= 1.0; t = t + 0.3 {
          @testkit.assert_golden(
            (constant.chf(z, t) - ptd.chf(z, t)).abs(),
            0.0,
            atol=100.0 * @base.QL_EPSILON,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
test "hestonmodel.cpp::testAnalyticPiecewiseTimeDependent" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = heston_isda()
    let dates = [today, @time.Date::new(2007, 1, 1)]
    let r : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let q : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    r.link_to(Some(@yield.InterpolatedZeroCurve::new(dates, [0.0, 0.2], dc)))
    q.link_to(Some(@yield.InterpolatedZeroCurve::new(dates, [0.0, 0.3], dc)))
    let spot = @quotes.make_quote_handle(1.0)
    let constant = AnalyticHestonEngine::new(
      @equity.HestonModel::new(
        @heston.HestonProcess::new(r, q, spot, 0.1, 3.16, 0.09, 4.4, -0.8),
      ),
    )
    let model = heston_ptd_constant_model(
      r,
      q,
      spot,
      0.1,
      3.16,
      0.09,
      4.4,
      -0.8,
      @lattice.TimeGrid::new(20.0, 2),
    )
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 1.0),
      @valuation.EuropeanExercise::new(@time.Date::new(2005, 3, 28)),
    )
    option.set_pricing_engine(constant)
    let expected = @valuation.Instrument::npv(option)
    option.set_pricing_engine(
      AnalyticPTDHestonEngine::new(model, integration_order=192),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected,
      atol=1.0e-7,
      rtol=0.0,
    )
    option.set_pricing_engine(
      AnalyticPTDHestonEngine::with_integration(
        model,
        PTDHestonComplexLogFormula::AndersenPiterbarg,
        @integrals.FourierIntegration::gauss_lobatto(
          1.0e-12,
          @base.null(),
          max_evaluations=100000,
        ),
      ),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|

///|

///|
// Prices the Black-Scholes reference with continuous dividend yield and no cash dividends.
fn heston_fd_black_scholes_npv(
  process : @equity_processes.GeneralizedBlackScholesProcess,
  payoff : @instruments.PlainVanillaPayoff,
  exercise : &@valuation.Exercise,
  t_grid~ : Int32,
  x_grid~ : Int32,
  damping_steps~ : Int32 = 0,
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
) -> Double raise {
  let maturity = @processes.StochasticProcess1D::time(
    process,
    @valuation.Exercise::last_date(exercise),
  )
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let equity_mesher = @fdm_models.FdmBlackScholesMesher::new(
    x_grid,
    process,
    maturity,
    strike,
    eps=0.0001,
    scale_factor=1.5,
    c_point=(strike, 0.1),
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(equity_mesher)
  let calculator = @fdm_models.FdmLogInnerValue::new(payoff, mesher, 0)
  let risk_free = process.risk_free_rate().get()
  let conditions = @fdm_models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator,
    @curvebase.TermStructure::reference_date(risk_free),
    @curvebase.TermStructure::day_counter(risk_free),
  )
  let solver_desc = @fdm_models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    t_grid,
    damping_steps,
  )
  let process_handle = @observe.Handle::new(@observe.Observable::node)
  process_handle.link_to(Some(process))
  let solver = @fdm_solvers.FdmBlackScholesSolver::new(
    process_handle,
    strike,
    solver_desc,
    scheme_desc=@fdm_solvers.FdmSchemeDesc::douglas(),
    local_vol~,
    illegal_local_vol_overwrite~,
  )
  solver.valueAt(@processes.StochasticProcess1D::x0(process))
}

///|
test "hestonmodel.cpp::testFdAmerican" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = heston_isda()
    let model = heston_cached_model(
      today, dc, 100.0, 0.05, 0.03, 0.04, 1.0, 0.04, 0.001, 0.0,
    )
    let process = model.process()
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 95.0)
    let exercise = @valuation.AmericanExercise::new(
      today,
      @time.Date::new(2006, 3, 28),
    )
    let option = @instruments.OneAssetOption::new(payoff, exercise)
    option.set_pricing_engine(
      MakeFdHestonVanillaEngine::new(model)
      .withTGrid(200)
      .withXGrid(400)
      .withVGrid(100)
      .build(),
    )
    let npv = @valuation.Instrument::npv(option)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today, calendar, 0.2, dc,
    )
    let vol_handle = @observe.Handle::new(@observe.Observable::node)
    vol_handle.link_to(Some(vol))
    let bsm = @equity_processes.GeneralizedBlackScholesProcess::new(
      process.s0(),
      process.dividend_yield(),
      process.risk_free_rate(),
      vol_handle,
    )
    let expected = heston_fd_black_scholes_npv(
      bsm,
      payoff,
      exercise,
      t_grid=200,
      x_grid=400,
    )
    @testkit.assert_golden(npv, expected, atol=1.0e-3, rtol=0.0)
  })
}

///|
fn heston_reference_model(
  risk_free : @observe.Handle[&@yield.YieldTermStructure],
  dividend : @observe.Handle[&@yield.YieldTermStructure],
  spot : Double,
  params : (Double, Double, Double, Double, Double),
) -> @equity.HestonModel raise {
  let (v0, kappa, theta, sigma, rho) = params
  @equity.HestonModel::new(
    @heston.HestonProcess::new(
      risk_free,
      dividend,
      @quotes.make_quote_handle(spot),
      v0,
      kappa,
      theta,
      sigma,
      rho,
    ),
  )
}

///|
fn heston_reference_option(
  option_type : @valuation.OptionType,
  strike : Double,
  maturity : @time.Date,
) -> @instruments.OneAssetOption raise {
  @instruments.OneAssetOption::new(
    @instruments.PlainVanillaPayoff::new(option_type, strike),
    @valuation.EuropeanExercise::new(maturity),
  )
}

///|
fn heston_reference_npv(
  option : @instruments.OneAssetOption,
  engine : &@instruments.OneAssetOptionEngine,
) -> Double raise {
  option.set_pricing_engine(engine)
  @valuation.Instrument::npv(option)
}

///|
test "hestonmodel.cpp::testSmallSigmaExpansion" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2020, 3, 20)
    @observe.Settings::set(evaluation_date=Some(today))
    let end = today.add_period(@time.Period::new(2, @time.Years))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = heston_reference_curve(today, 0.0, dc)
    let t = dc.year_fraction(today, end)
    let theta = 0.1 * 0.1
    let v0 = theta + 0.02
    let kappa = 1.25
    let sigma = 1.0e-9
    let model = heston_reference_model(
      curve,
      curve,
      100.0,
      (v0, kappa, theta, sigma, -0.9),
    )
    let chf = AnalyticHestonEngine::new(model).chf(
      @complex.Complex::new(0.55, imag=-0.5),
      t,
    )
    let expected_chf = @complex.Complex::new(
      0.990463578538352651,
      imag=2.60693475987521132e-12,
    )
    @testkit.assert_golden(
      (chf - expected_chf).abs(),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
    let option = heston_reference_option(@valuation.Call, 120.0, end)
    let price = heston_reference_npv(
      option,
      AnalyticHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::gauss_laguerre(integration_order=192),
      ),
    )
    let std_dev = ((
      (1.0 - @core_math.exp(-kappa * t)) * (v0 - theta) / (kappa * t) + theta
    ) *
    t).sqrt()
    let expected = @formulas.black_formula(
      @valuation.Call,
      120.0,
      100.0,
      std_dev,
    )
    @testkit.assert_golden(price, expected, atol=50.0 * sigma, rtol=0.0)
  })
}

///|
test "hestonmodel.cpp::testSmallSigmaExpansion4ExpFitting" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2020, 3, 13)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let rate = heston_reference_curve(today, 0.05, dc)
    let dividend = heston_reference_curve(today, 0.075, dc)
    let end = @time.Date::new(2021, 3, 14)
    let t = dc.year_fraction(today, end)
    let df = @yield.YieldTermStructure::discount_time(rate.get(), t)
    let fwd = 100.0 *
      @yield.YieldTermStructure::discount_time(dividend.get(), t) /
      df
    let strike = @core_math.exp(-0.1 * (0.04 * t).sqrt()) * fwd
    let expected = @formulas.black_formula(
      @valuation.Call,
      strike,
      fwd,
      (0.04 * t).sqrt(),
      discount=df,
    )
    let option = heston_reference_option(@valuation.Call, strike, end)
    for sigma = 1.0e-4; sigma > 1.0e-12; sigma = sigma * 0.1 {
      let model = heston_reference_model(
        rate,
        dividend,
        100.0,
        (0.04, 4.0, 0.04, sigma, -0.5),
      )
      let price = heston_reference_npv(
        option,
        ExponentialFittingHestonEngine::new(model),
      )
      @testkit.assert_golden(price, expected, atol=0.01 * sigma, rtol=0.0)
    }
    for days in [1, 31, 182, 1850] {
      let end = today.add_period(@time.Period::new(days, @time.Days))
      let df = @yield.YieldTermStructure::discount(rate.get(), end)
      let fwd = 100.0 *
        @yield.YieldTermStructure::discount(dividend.get(), end) /
        df
      let t = dc.year_fraction(today, end)
      let mut option_type : @valuation.OptionType = @valuation.Call
      for kappa in [0.5, 1.0, 4.0] {
        for theta in [0.04, 0.09] {
          for v0 in [0.025, 0.20] {
            let model = heston_reference_model(
              rate,
              dividend,
              100.0,
              (v0, kappa, theta, 1.0e-13, -0.8),
            )
            let engine = ExponentialFittingHestonEngine::new(model)
            let std = ((
              (1.0 - @core_math.exp(-kappa * t)) * (v0 - theta) / (kappa * t) +
              theta
            ) *
            t).sqrt()
            let upper = 100.0 * @core_math.exp(10.0 * std)
            for strike = 100.0 * @core_math.exp(-10.0 * std)
                strike < upper
                strike = strike * 1.2 {
              let option = heston_reference_option(option_type, strike, end)
              let price = heston_reference_npv(option, engine)
              let expected = @formulas.black_formula(
                option_type,
                strike,
                fwd,
                std,
                discount=df,
              )
              @testkit.assert_golden(price, expected, atol=1.0e-10, rtol=0.0)
              option_type = if option_type == @valuation.Call {
                @valuation.Put
              } else {
                @valuation.Call
              }
            }
          }
        }
      }
    }
  })
}

///|
test "hestonmodel.cpp::testAsymptoticControlVariate" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2020, 8, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = heston_reference_curve(today, 0.0, dc)
    let end = today.add_period(@time.Period::new(2, @time.Years))
    let t = dc.year_fraction(today, end)
    let model = heston_reference_model(
      curve,
      curve,
      1.0,
      (0.0225, 0.1, 0.01, 2.0, 0.5),
    )
    let analytic_engines = [
      AnalyticHestonEngine::with_integration(
        model,
        OptimalCV,
        @integrals.FourierIntegration::gauss_lobatto(
          1.0e-10,
          1.0e-10,
          max_evaluations=100000,
        ),
      ),
      AnalyticHestonEngine::with_integration(
        model,
        OptimalCV,
        @integrals.FourierIntegration::gauss_laguerre(integration_order=96),
      ),
    ]
    let fitting = ExponentialFittingHestonEngine::new(model)
    for
      row in [
        (-15.0, 0.0074676425640918),
        (-10.0, 0.008680823863233695),
        (-5.0, 0.010479611906112223),
        (0.0, 0.023590088942038945),
        (5.0, 0.0019575784806211706),
        (10.0, 0.0005490310253748906),
        (15.0, 0.0001657118753134695),
      ] {
      let (moneyness, expected) = row
      let strike = @core_math.exp(-moneyness * (0.01 * t).sqrt())
      let option_type : @valuation.OptionType = if strike > 1.0 {
        @valuation.Call
      } else {
        @valuation.Put
      }
      let option = heston_reference_option(option_type, strike, end)
      for engine in analytic_engines {
        let price = heston_reference_npv(option, engine)
        assert_true(engine.number_of_evaluations() <= 5000)
        @testkit.assert_golden(price, expected, atol=5.0e-8, rtol=0.0)
      }
      @testkit.assert_golden(
        heston_reference_npv(option, fitting),
        expected,
        atol=5.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
test "hestonmodel.cpp::testAlanLewisReferencePrices" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let rate = heston_reference_curve(today, 0.01, dc)
    let dividend = heston_reference_curve(today, 0.02, dc)
    let model = heston_reference_model(
      rate,
      dividend,
      100.0,
      (0.04, 4.0, 0.25, 1.0, -0.5),
    )
    let end = @time.Date::new(2003, 7, 5)
    let integration = @integrals.FourierIntegration::gauss_lobatto(
      @base.null(),
      1.0e-14,
      max_evaluations=1000000,
    )
    let engines : Array[&@instruments.OneAssetOptionEngine] = [
      AnalyticHestonEngine::new(model, integration_order=128),
      AnalyticHestonEngine::with_tolerance(model, @base.QL_EPSILON, 100000),
      COSHestonEngine::new(model, l=20.0, n=400),
      AnalyticHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        integration,
        andersen_piterbarg_epsilon=@base.QL_EPSILON,
      ),
      ExponentialFittingHestonEngine::new(model),
      AnalyticHestonEngine::with_integration(
        model,
        AngledContour,
        integration,
        andersen_piterbarg_epsilon=@base.QL_EPSILON,
      ),
      AnalyticHestonEngine::with_integration(
        model,
        OptimalCV,
        integration,
        andersen_piterbarg_epsilon=@base.QL_EPSILON,
      ),
    ]
    for
      row in [
        (
          80.0, 7.958878113256768285213263077598987193482161301733, 26.774758743998854221382195325726949201687074848341,
        ),
        (
          90.0, 12.017966707346304987709573290236471654992071308187, 20.933349000596710388139445766564068085476194042256,
        ),
        (
          100.0, 17.055270961270109413522653999411000974895436309183, 16.070154917028834278213466703938231827658768230714,
        ),
        (
          110.0, 23.017825898442800538908781834822560777763225722188, 12.132211516709844867860534767549426052805766831181,
        ),
        (
          120.0, 29.811026202682471843340682293165857439167301370697, 9.024913483457835636553375454092357136489051667150,
        ),
      ] {
      let (strike, put, call) = row
      let prices : Array[(@valuation.OptionType, Double)] = [
        (@valuation.Put, put),
        (@valuation.Call, call),
      ]
      for (option_type, expected) in prices {
        let option = heston_reference_option(option_type, strike, end)
        for engine in engines {
          @testkit.assert_golden(
            heston_reference_npv(option, engine),
            expected,
            atol=0.0,
            rtol=1.0e-12,
          )
        }
      }
    }
  })
}

///|
test "hestonmodel.cpp::testAllIntegrationMethods" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2017, 2, 7)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let rate = heston_reference_curve(today, 0.05, dc)
    let dividend = heston_reference_curve(today, 0.075, dc)
    let model = heston_reference_model(
      rate,
      dividend,
      100.0,
      (0.1, 4.0, 0.05, 0.4, -0.75),
    )
    let end = today.add_period(@time.Period::new(1, @time.Years))
    let option = heston_reference_option(@valuation.Put, 100.0, end)
    let tol = 1.0e-8
    let rows : Array[
      (@integrals.FourierIntegration, ComplexLogFormula, Double, Int32?),
    ] = [
      (
        @integrals.FourierIntegration::gauss_laguerre(),
        Gatheral,
        tol,
        Some(256),
      ),
      (
        @integrals.FourierIntegration::gauss_laguerre(),
        BranchCorrection,
        tol,
        Some(256),
      ),
      (
        @integrals.FourierIntegration::gauss_laguerre(),
        AndersenPiterbarg,
        tol,
        Some(128),
      ),
      (
        @integrals.FourierIntegration::gauss_legendre(),
        Gatheral,
        tol,
        Some(256),
      ),
      (
        @integrals.FourierIntegration::gauss_legendre(),
        BranchCorrection,
        tol,
        Some(256),
      ),
      (
        @integrals.FourierIntegration::gauss_legendre(integration_order=256),
        AndersenPiterbarg,
        1.0e-4,
        Some(256),
      ),
      (
        @integrals.FourierIntegration::gauss_chebyshev(integration_order=512),
        Gatheral,
        1.0e-4,
        Some(1024),
      ),
      (
        @integrals.FourierIntegration::gauss_chebyshev(integration_order=512),
        BranchCorrection,
        1.0e-4,
        Some(1024),
      ),
      (
        @integrals.FourierIntegration::gauss_chebyshev(integration_order=512),
        AndersenPiterbarg,
        1.0e-4,
        Some(512),
      ),
      (
        @integrals.FourierIntegration::gauss_chebyshev2nd(integration_order=512),
        Gatheral,
        2.0e-4,
        Some(1024),
      ),
      (
        @integrals.FourierIntegration::gauss_chebyshev2nd(integration_order=512),
        BranchCorrection,
        2.0e-4,
        Some(1024),
      ),
      (
        @integrals.FourierIntegration::gauss_chebyshev2nd(integration_order=512),
        AndersenPiterbarg,
        2.0e-4,
        Some(512),
      ),
      (
        @integrals.FourierIntegration::discrete_simpson(evaluations=512),
        Gatheral,
        tol,
        Some(1024),
      ),
      (
        @integrals.FourierIntegration::discrete_simpson(evaluations=64),
        AndersenPiterbarg,
        tol,
        Some(64),
      ),
      (
        @integrals.FourierIntegration::discrete_trapezoid(evaluations=512),
        Gatheral,
        2.0e-4,
        Some(1024),
      ),
      (
        @integrals.FourierIntegration::discrete_trapezoid(evaluations=64),
        AndersenPiterbarg,
        tol,
        Some(64),
      ),
      (
        @integrals.FourierIntegration::gauss_lobatto(tol, @base.null()),
        Gatheral,
        tol,
        None,
      ),
      (
        @integrals.FourierIntegration::gauss_lobatto(tol, @base.null()),
        AndersenPiterbarg,
        tol,
        None,
      ),
      (@integrals.FourierIntegration::gauss_kronrod(tol), Gatheral, tol, None),
      (
        @integrals.FourierIntegration::gauss_kronrod(tol),
        AndersenPiterbarg,
        tol,
        None,
      ),
      (@integrals.FourierIntegration::simpson(tol), Gatheral, 1.0e-6, None),
      (
        @integrals.FourierIntegration::simpson(tol),
        AndersenPiterbarg,
        1.0e-6,
        None,
      ),
      (@integrals.FourierIntegration::trapezoid(tol), Gatheral, 1.0e-6, None),
      (
        @integrals.FourierIntegration::trapezoid(tol),
        AndersenPiterbarg,
        1.0e-6,
        None,
      ),
      (
        @integrals.FourierIntegration::gauss_laguerre(),
        AngledContour,
        tol,
        Some(128),
      ),
      (
        @integrals.FourierIntegration::gauss_laguerre(integration_order=192),
        AngledContourNoCV,
        tol,
        Some(192),
      ),
      (@integrals.FourierIntegration::exp_sinh(), AngledContour, tol, None),
      (@integrals.FourierIntegration::tanh_sinh(), AngledContour, tol, None),
    ]
    for i, row in rows {
      let (integration, formula, tolerance, count) = row
      assert_eq(integration.is_adaptive_integration(), count is None)
      let engine = AnalyticHestonEngine::with_integration(
        model,
        formula,
        integration,
        andersen_piterbarg_epsilon=1.0e-9,
      )
      let price = heston_reference_npv(option, engine) catch {
        @base.QlError::Failure(message) =>
          fail("integration row \{i}: \{message}")
        error => raise error
      }
      assert_true(
        (price - 10.147041515497).abs() <= tolerance,
        msg="integration row \{i}, price \{price}",
      )
      if count is Some(expected) {
        assert_eq(engine.number_of_evaluations(), expected)
      }
    }
  })
}

///|
test "hestonmodel.cpp::testDifferentIntegrals" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let rate = heston_reference_curve(today, 0.05, dc)
    let dividend = heston_reference_curve(today, 0.03, dc)
    for
      (params, tolerance) in [
        ((0.07, 2.0, 0.04, 0.55, -0.8), 1.0e-3),
        ((0.07, 1.0, 0.04, 0.55, 0.995), 1.0e-3),
        ((0.07, 1.0, 0.04, 0.025, -0.75), 0.2),
        ((0.07, 1.0, 0.04, 5.0, -0.75), 0.01),
        ((0.07, 0.4, 0.04, 0.5, 0.8), 1.0e-3),
      ] {
      let model = heston_reference_model(rate, dividend, 1.0, params)
      let lobatto = AnalyticHestonEngine::with_tolerance(
        model, 1.0e-10, 1000000,
      )
      let engines = [
        AnalyticHestonEngine::new(model, integration_order=128),
        AnalyticHestonEngine::with_integration(
          model,
          Gatheral,
          @integrals.FourierIntegration::gauss_legendre(integration_order=512),
        ),
        AnalyticHestonEngine::with_integration(
          model,
          Gatheral,
          @integrals.FourierIntegration::gauss_chebyshev(integration_order=512),
        ),
        AnalyticHestonEngine::with_integration(
          model,
          Gatheral,
          @integrals.FourierIntegration::gauss_chebyshev2nd(
            integration_order=512,
          ),
        ),
      ]
      let mut max_difference = 0.0
      let types : Array[@valuation.OptionType] = [
        @valuation.Put,
        @valuation.Call,
      ]
      for months in [1, 2, 3, 12, 60, 120, 360] {
        let end = today.add_period(@time.Period::new(months, @time.Months))
        for strike in [0.5, 0.7, 1.0, 1.25, 1.5, 2.0] {
          for option_type in types {
            let option = heston_reference_option(option_type, strike, end)
            let expected = heston_reference_npv(option, lobatto)
            for engine in engines {
              let price = heston_reference_npv(option, engine)
              max_difference = max_difference.max((price - expected).abs())
            }
          }
        }
      }
      @testkit.assert_golden(max_difference, 0.0, atol=tolerance, rtol=0.0)
    }
  })
}

///|
test "hestonmodel.cpp::testAndersenPiterbargPricing" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2017, 3, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let rate = heston_reference_curve(today, 0.10, dc)
    let dividend = heston_reference_curve(today, 0.06, dc)
    let model = heston_reference_model(
      rate,
      dividend,
      100.0,
      (0.1, 1.0, 0.1, 0.75, 0.8),
    )
    let reference = AnalyticHestonEngine::new(model, integration_order=192)
    let engines : Array[&@instruments.OneAssetOptionEngine] = [
      AnalyticHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::gauss_laguerre(),
      ),
      AnalyticHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::gauss_lobatto(
          @base.null(),
          1.0e-9,
          max_evaluations=10000,
        ),
        andersen_piterbarg_epsilon=1.0e-9,
      ),
      AnalyticHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::discrete_simpson(evaluations=256),
        andersen_piterbarg_epsilon=1.0e-8,
      ),
      AnalyticHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::discrete_trapezoid(evaluations=164),
        andersen_piterbarg_epsilon=1.0e-8,
      ),
      AnalyticHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::trapezoid(1.0e-8, max_evaluations=256),
        andersen_piterbarg_epsilon=1.0e-8,
      ),
      ExponentialFittingHestonEngine::new(model),
    ]
    let types : Array[@valuation.OptionType] = [@valuation.Call, @valuation.Put]
    let periods = [
      @time.Period::new(1, @time.Days),
      @time.Period::new(1, @time.Weeks),
      @time.Period::new(1, @time.Years),
      @time.Period::new(10, @time.Years),
    ]
    for period in periods {
      let end = today.add_period(period)
      for option_type in types {
        for strike in [50.0, 75.0, 90.0, 100.0, 110.0, 130.0, 150.0, 200.0] {
          let option = heston_reference_option(option_type, strike, end)
          let expected = heston_reference_npv(option, reference)
          for engine in engines {
            @testkit.assert_golden(
              heston_reference_npv(option, engine),
              expected,
              atol=1.0e-8,
              rtol=0.0,
            )
          }
        }
      }
    }
  })
}

///|
test "hestonmodel.cpp::testAndersenPiterbargControlVariateIntegrand" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2017, 4, 17)
    @observe.Settings::set(evaluation_date=Some(today))
    let end = today.add_period(@time.Period::new(2, @time.Years))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let r = 0.075
    let q = 0.05
    let rate = heston_reference_curve(today, r, dc)
    let dividend = heston_reference_curve(today, q, dc)
    let t = dc.year_fraction(today, end)
    let discount = @yield.YieldTermStructure::discount_time(rate.get(), t)
    let spot = 100.0
    let fwd = spot *
      @yield.YieldTermStructure::discount_time(dividend.get(), t) /
      discount
    let strike = 150.0
    let v0 = 0.08
    let theta = 0.05
    let kappa = 4.0
    let model = heston_reference_model(
      rate,
      dividend,
      spot,
      (v0, kappa, theta, 0.5, -0.8),
    )
    let cos_engine = COSHestonEngine::new(model)
    let engine = AnalyticHestonEngine::with_integration(
      model,
      AndersenPiterbarg,
      @integrals.FourierIntegration::gauss_laguerre(),
    )
    let option = heston_reference_option(@valuation.Call, strike, end)
    let implied = price => {
      @formulas.black_formula_implied_std_dev(
        @valuation.Call,
        strike,
        fwd,
        price,
        discount~,
      )
    }
    let implied_std = implied(heston_reference_npv(option, engine))
    let variance = cos_engine.variance(t)
    let std = variance.sqrt()
    let d = (@core_math.ln(spot / strike) + (r - q) * t + 0.5 * variance) / std
    let normal = @distributions.NormalDistribution::new().evaluate(d)
    let skew = cos_engine.skew(t)
    let kurt = cos_engine.kurtosis(t)
    let q3 = spot * std * (2.0 * std - d) * normal / 6.0
    let q4 = spot * std * (d * d - 3.0 * d * std - 1.0) * normal / 24.0
    let q5 = spot *
      std *
      (
        d * d * d * d -
        5.0 * d * d * d * std -
        6.0 * d * d +
        15.0 * d * std +
        3.0
      ) *
      normal /
      72.0
    let black = @formulas.black_formula(
      @valuation.Call,
      strike,
      fwd,
      std,
      discount~,
    )
    let std3 = implied(black + skew * q3)
    let std4 = implied(black + skew * q3 + kurt * q4)
    let std5 = implied(black + skew * q3 + kurt * q4 + skew * skew * q5)
    let variances = [
      v0 * t,
      ((1.0 - @core_math.exp(-kappa * t)) * (v0 - theta) / (kappa * t) + theta) *
      t,
      variance,
      std3 * std3,
      std4 * std4,
      std5 * std5,
      implied_std * implied_std,
      -8.0 *
      @core_math.ln(engine.chf(@complex.Complex::new(0.0, imag=-0.5), t).real()),
    ]
    let log_moneyness = @core_math.ln(fwd) - @core_math.ln(strike)
    for i, variance in variances {
      let sigma_bs = (variance / t).sqrt()
      for u = 0.001; u < 15.0; u = u * 1.05 {
        let z = @complex.Complex::new(u, imag=-0.5)
        let phi_bs = (@complex.Complex::new(-0.5 * sigma_bs * sigma_bs * t) *
        (z * z + @complex.Complex::new(0.5, imag=u))).exp()
        let phase = @complex.Complex::new(0.0, imag=u * log_moneyness).exp()
        let chf = engine.chf(z, t)
        let denominator = @complex.Complex::new(u * u + 0.25)
        let original = (-phase * chf / denominator).real()
        let cv = (phase * (phi_bs - chf) / denominator).real()
        assert_true(
          cv.abs() <= 0.03,
          msg="variance row \{i}, u \{u}, CV \{cv}, original \{original}",
        )
      }
    }
  })
}

///|
fn heston_piecewise_parameter(
  times : ArrayView[Double],
  values : ArrayView[Double],
  constraint : @optimization.Constraint,
) -> @models.Parameter raise {
  let parameter = @models.ParameterLike::parameter(
    @models.PiecewiseConstantParameter::new(times, constraint~),
  )
  for i in 0..<values.length() {
    parameter.set_param(i, values[i])
  }
  parameter
}

///|
test "hestonmodel.cpp::testPiecewiseTimeDependentChFAsymtotic" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2017, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let end = today.add_period(@time.Period::new(13, @time.Months))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let t = dc.year_fraction(today, end)
    let rate = heston_reference_curve(today, 0.0, dc)
    let times = [0.01, 0.5, 2.0]
    let grid = @lattice.TimeGrid::from_iter(times.iter())
    let knots = times[0:2]
    let sigmas = [0.01, 0.2, 0.6]
    let thetas = [0.16, 0.06, 0.36]
    let kappas = [1.0, 0.3, 4.0]
    let rhos = [0.5, -0.75, -0.25]
    let v0 = 0.1
    let spot = 100.0
    let positive = @optimization.PositiveConstraint::new()
    let model = @equity.PiecewiseTimeDependentHestonModel::new(
      rate,
      rate,
      @quotes.make_quote_handle(spot),
      v0,
      heston_piecewise_parameter(knots, thetas[:], positive),
      heston_piecewise_parameter(knots, kappas[:], positive),
      heston_piecewise_parameter(knots, sigmas[:], positive),
      heston_piecewise_parameter(
        knots,
        rhos[:],
        @optimization.BoundaryConstraint::new(-1.0, 1.0),
      ),
      grid,
    )
    let eps = 1.0e-8
    let engine = AnalyticPTDHestonEngine::with_integration(
      model,
      AndersenPiterbarg,
      @integrals.FourierIntegration::discrete_trapezoid(evaluations=128),
      andersen_piterbarg_epsilon=eps,
    )
    let v = rho => @complex.Complex::new((1.0 - rho * rho).sqrt(), imag=rho)
    let d_inf = -v(rhos[0]) / @complex.Complex::new(sigmas[0])
    let dd = @complex.Complex::new(
        kappas[0],
        imag=(2.0 * kappas[0] * rhos[0] - sigmas[0]) / (2.0 * v(rhos[0]).real()),
      ) /
      @complex.Complex::new(sigmas[0] * sigmas[0])
    let mut c_inf = @complex.Complex::new(0.0)
    let mut cc = @complex.Complex::new(0.0)
    let mut clog = @complex.Complex::new(0.0)
    for i in 0..<3 {
      let kappa = kappas[i]
      let theta = thetas[i]
      let sigma = sigmas[i]
      let rho = rhos[i]
      let tau = t.min(grid[i + 1]) - grid[i]
      c_inf += @complex.Complex::new(-kappa * theta * tau / sigma) * v(rho)
      cc += @complex.Complex::new(kappa * tau * theta / (2.0 * sigma * sigma)) *
        @complex.Complex::new(
          2.0 * kappa,
          imag=(2.0 * kappa * rho - sigma) / v(rho).real(),
        )
      let di = if i < 2 {
        @complex.Complex::new(sigma / sigmas[i + 1]) * v(rhos[i + 1])
      } else {
        @complex.Complex::new(0.0)
      }
      clog += @complex.Complex::new(2.0 * kappa * theta / (sigma * sigma)) *
        (@complex.Complex::new(1.0) - (di - v(rho)) / (di + v(-rho))).log()
    }
    let bound = @integrals.FourierIntegration::andersen_piterbarg_integration_limit(
      -(c_inf + d_inf * @complex.Complex::new(v0)).real(),
      eps * @base.M_PI / spot,
      v0,
      t,
    )
    @testkit.assert_golden(bound, 18.6918883427, atol=1.0e-5, rtol=0.0)
    let u = @complex.Complex::new(1.0e8)
    let asymptotic = (d_inf * u + dd) * @complex.Complex::new(v0) +
      c_inf * u +
      cc +
      clog
    @testkit.assert_golden(
      (engine.ln_chf(u, t) - asymptotic).abs(),
      0.0,
      atol=0.01,
      rtol=0.0,
    )
    let option = heston_reference_option(@valuation.Call, spot, end)
    @testkit.assert_golden(
      heston_reference_npv(option, engine),
      17.43851162589377,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
fn heston_dax_market(
  today : @time.Date,
) -> (
  @observe.Handle[&@yield.YieldTermStructure],
  @observe.Handle[&@yield.YieldTermStructure],
  Array[@equity.HestonModelHelper],
  Array[&@models.CalibrationHelper],
) raise {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let dates = [today]
  let rates = [0.0357]
  let maturities = [13, 41, 75, 165, 256, 345, 524, 703]
  let zero_rates = [
    0.0357, 0.0349, 0.0341, 0.0355, 0.0359, 0.0368, 0.0386, 0.0401,
  ]
  for i in 0..<8 {
    dates.push(today.add_days(maturities[i]))
    rates.push(zero_rates[i])
  }
  let actual_risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  actual_risk_free.link_to(Some(@yield.ZeroCurve::new(dates, rates, dc)))
  let dividend = heston_reference_curve(today, 0.0, dc)
  let spot = @quotes.make_quote_handle(4468.17)
  let strikes = [
    3400.0, 3600.0, 3800.0, 4000.0, 4200.0, 4400.0, 4500.0, 4600.0, 4800.0, 5000.0,
    5200.0, 5400.0, 5600.0,
  ]
  let vols = [
    [0.6625, 0.4875, 0.4204, 0.3667, 0.3431, 0.3267, 0.3121, 0.3121],
    [0.6007, 0.4543, 0.3967, 0.3511, 0.3279, 0.3154, 0.2984, 0.2921],
    [0.5084, 0.4221, 0.3718, 0.3327, 0.3155, 0.3027, 0.2919, 0.2889],
    [0.4541, 0.3869, 0.3492, 0.3149, 0.2963, 0.2926, 0.2819, 0.2800],
    [0.4060, 0.3607, 0.3330, 0.2999, 0.2887, 0.2811, 0.2751, 0.2775],
    [0.3726, 0.3396, 0.3108, 0.2781, 0.2788, 0.2722, 0.2661, 0.2686],
    [0.3550, 0.3277, 0.3012, 0.2781, 0.2781, 0.2661, 0.2661, 0.2681],
    [0.3428, 0.3209, 0.2958, 0.2740, 0.2688, 0.2627, 0.2580, 0.2620],
    [0.3302, 0.3062, 0.2799, 0.2631, 0.2573, 0.2533, 0.2504, 0.2544],
    [0.3343, 0.2959, 0.2705, 0.2540, 0.2504, 0.2464, 0.2448, 0.2462],
    [0.3460, 0.2845, 0.2624, 0.2463, 0.2425, 0.2385, 0.2373, 0.2422],
    [0.3857, 0.2860, 0.2578, 0.2399, 0.2357, 0.2327, 0.2312, 0.2351],
    [0.3976, 0.2860, 0.2607, 0.2356, 0.2297, 0.2268, 0.2241, 0.2320],
  ]
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let helpers : Array[@equity.HestonModelHelper] = []
  let calibration : Array[&@models.CalibrationHelper] = []
  for s in 0..<13 {
    for m in 0..<8 {
      let vol = @quotes.make_quote_handle(vols[s][m])
      let helper = @equity.HestonModelHelper::new(
        @time.Period::new((maturities[m] + 3) / 7, @time.Weeks),
        calendar,
        spot.get().value(),
        strikes[s],
        vol,
        actual_risk_free,
        dividend,
        error_type=@models.ImpliedVolError,
      )
      helpers.push(helper)
      calibration.push(helper)
    }
  }
  (actual_risk_free, dividend, helpers, calibration)
}

///|
test "hestonmodel.cpp::testDAXCalibration" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let (risk_free, dividend, helpers, calibration) = heston_dax_market(today)
    let spot = 4468.17
    let model = heston_reference_model(
      risk_free,
      dividend,
      spot,
      (0.1, 1.0, 0.1, 0.5, -0.5),
    )
    let engines : Array[&@valuation.AbstractPricingEngine] = [
      AnalyticHestonEngine::new(model, integration_order=64),
      COSHestonEngine::new(model, l=12.0, n=75),
      ExponentialFittingHestonEngine::new(model),
    ]
    let initial = @models.CalibratedModel::params(model)
    for engine in engines {
      @models.CalibratedModel::set_params(model, initial)
      for helper in helpers {
        @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
      }
      @models.CalibratedModel::calibrate(
        model,
        calibration[:],
        @optimization.LevenbergMarquardt::new(
          epsfcn=1.0e-8,
          xtol=1.0e-8,
          gtol=1.0e-8,
        ),
        @optimization.EndCriteria::new(400, 40, 1.0e-8, 1.0e-8, 1.0e-8),
      )
      let mut sse = 0.0
      for helper in helpers {
        let error = @models.BlackCalibrationHelper::calibration_error(helper) *
          100.0
        sse += error * error
      }
      @testkit.assert_golden(sse, 177.2, atol=1.0, rtol=0.0)
    }
  })
}

///|
test "hestonmodel.cpp::testBlackCalibration" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let risk_free = heston_reference_curve(today, 0.04, dc)
    let dividend = heston_reference_curve(today, 0.50, dc)
    let spot = @quotes.make_quote_handle(1.0)
    let vol = @quotes.make_quote_handle(0.1)
    let helpers : Array[@equity.HestonModelHelper] = []
    let calibration : Array[&@models.CalibrationHelper] = []
    for months in [1, 2, 3, 6, 9, 12, 24] {
      let period = if months < 12 {
        @time.Period::new(months, @time.Months)
      } else {
        @time.Period::new(months / 12, @time.Years)
      }
      let tau = dc.year_fraction(today, calendar.advance_period(today, period))
      let forward = dividend.get().discount_time(tau) /
        risk_free.get().discount_time(tau)
      for moneyness in [-1.0, 0.0, 1.0] {
        let strike = forward * @core_math.exp(-moneyness * 0.1 * tau.sqrt())
        let helper = @equity.HestonModelHelper::with_quote(
          period, calendar, spot, strike, vol, risk_free, dividend,
        )
        helpers.push(helper)
        calibration.push(helper)
      }
    }
    let variance = 0.1 * 0.1
    for sigma = 0.1; sigma < 0.7; sigma = sigma + 0.2 {
      let model = @equity.HestonModel::new(
        @heston.HestonProcess::new(
          risk_free, dividend, spot, 0.01, 0.2, 0.02, sigma, -0.75,
        ),
      )
      let engine = AnalyticHestonEngine::new(model, integration_order=96)
      for helper in helpers {
        @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
      }
      @models.CalibratedModel::calibrate(
        model,
        calibration[:],
        @optimization.LevenbergMarquardt::new(
          epsfcn=1.0e-8,
          xtol=1.0e-8,
          gtol=1.0e-8,
        ),
        @optimization.EndCriteria::new(400, 40, 1.0e-8, 1.0e-8, 1.0e-8),
      )
      assert_true(model.sigma() <= 3.0e-3)
      @testkit.assert_golden(
        model.kappa() * (model.theta() - variance),
        0.0,
        atol=3.0e-3,
        rtol=0.0,
      )
      @testkit.assert_golden(model.v0(), variance, atol=3.0e-3, rtol=0.0)
    }
  })
}

///|
test "hestonmodel.cpp::testDAXCalibrationOfTimeDependentModel" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let (risk_free, dividend, helpers, calibration) = heston_dax_market(today)
    let positive = @optimization.PositiveConstraint::new()
    let model = @equity.PiecewiseTimeDependentHestonModel::new(
      risk_free,
      dividend,
      @quotes.make_quote_handle(4468.17),
      0.1,
      heston_constant_parameter(0.1, positive),
      heston_piecewise_parameter([0.25][:], [10.0, 10.0][:], positive),
      heston_constant_parameter(0.5, positive),
      heston_constant_parameter(
        -0.5,
        @optimization.BoundaryConstraint::new(-1.0, 1.0),
      ),
      @lattice.TimeGrid::from_iter([0.25, 10.0].iter()),
    )
    let engines = [
      AnalyticPTDHestonEngine::new(model),
      AnalyticPTDHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::gauss_laguerre(integration_order=64),
      ),
      AnalyticPTDHestonEngine::with_integration(
        model,
        AndersenPiterbarg,
        @integrals.FourierIntegration::discrete_trapezoid(evaluations=72),
      ),
    ]
    for engine in engines {
      for helper in helpers {
        @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
      }
      @models.CalibratedModel::calibrate(
        model,
        calibration[:],
        @optimization.LevenbergMarquardt::new(
          epsfcn=1.0e-8,
          xtol=1.0e-8,
          gtol=1.0e-8,
        ),
        @optimization.EndCriteria::new(400, 40, 1.0e-8, 1.0e-8, 1.0e-8),
      )
      let mut sse = 0.0
      for helper in helpers {
        let error = @models.BlackCalibrationHelper::calibration_error(helper) *
          100.0
        sse += error * error
      }
      @testkit.assert_golden(sse, 74.4, atol=1.0, rtol=0.0)
    }
  })
}

///|
test "hestonmodel.cpp::testExponentialFitting4StrikesAndMaturities" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2020, 5, 13)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free = heston_reference_curve(today, 0.0507, dc)
    let dividend = heston_reference_curve(today, 0.0469, dc)
    let theta = 0.06
    let model = heston_reference_model(
      risk_free,
      dividend,
      1.0,
      (0.04, 2.5, theta, 0.75, -0.6),
    )
    let engine = ExponentialFittingHestonEngine::new(model)
    let moneyness = [
      -20.0, -10.0, -5.0, 2.5, 1.0, 0.0, 1.0, 2.5, 5.0, 10.0, 20.0,
    ]
    let maturities = [
      @time.Period::new(1, @time.Days),
      @time.Period::new(1, @time.Months),
      @time.Period::new(1, @time.Years),
      @time.Period::new(10, @time.Years),
    ]
    let references = [
      1.1631865252540813e-58, 1.06426822273258466e-49, 6.92896489110422086e-16, 8.19515526286263236e-06,
      0.000625608178476390504, 0.00417261379371945684, 0.000625608178476390504, 8.19515526286263236e-06,
      1.92308901296741414e-10, 1.57327901822368115e-23, 5.7830515043285098e-58, 3.56081886910098813e-48,
      2.9489071194212509e-23, 1.54181757781090727e-11, 0.000367960011879847279, 0.00493886106106039818,
      0.0227152343265593776, 0.00493886106106039818, 0.000367960011879847279, 3.06653474407784574e-06,
      8.86665241279348934e-11, 1.51206812371708868e-20, 4.18506719865401643e-29,
      2.46637786897559908e-15, 1.75338784910563671e-08, 0.00284789176080218294, 0.0199133097064688458,
      0.0776848755698912041, 0.0199133097064688458, 0.00284789176080218294, 0.00012462190796343504,
      2.59755319566692257e-07, 1.13853114743124721e-12, 4.27612073892114211e-39,
      1.08387452075906664e-25, 4.15179522944463802e-11, 0.00134157732880653131, 0.029018582813884912,
      0.176405213088554197, 0.029018582813884912, 0.00134157732880653131, 5.43674074281991917e-06,
      6.51443921040230507e-11, 9.25756999394709285e-21,
    ]
    for i, maturity in maturities {
      let end = today.add_period(maturity)
      let t = dc.year_fraction(today, end)
      let df = risk_free.get().discount_time(t)
      let forward = dividend.get().discount_time(t) / df
      for j, m in moneyness {
        let strike = @core_math.exp(-m * (theta * t).sqrt()) * forward
        let otm = references[i * moneyness.length() + j]
        for option_type in [@valuation.Call, @valuation.Put] {
          let intrinsic = if option_type == @valuation.Call {
            (forward - strike).max(0.0)
          } else {
            (strike - forward).max(0.0)
          }
          let option = heston_reference_option(option_type, strike, end)
          @testkit.assert_golden(
            heston_reference_npv(option, engine),
            otm + intrinsic * df,
            atol=1.0e-8,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|

///|
test "hestonmodel.cpp::testPiecewiseTimeDependentComparison" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2017, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let end = @time.Date::new(2018, 7, 5)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let maturity = dc.year_fraction(today, end)
    let rate = heston_reference_curve(today, 0.05, dc)
    let dividend = heston_reference_curve(today, 0.08, dc)
    let spot = @quotes.make_quote_handle(100.0)
    let positive = @optimization.PositiveConstraint::new()
    let knots = [0.25, 0.75]
    let sigmas = [0.30, 0.15, 1.25]
    let model = @equity.PiecewiseTimeDependentHestonModel::new(
      rate,
      dividend,
      spot,
      0.1,
      heston_constant_parameter(0.1, positive),
      heston_constant_parameter(1.0, positive),
      heston_piecewise_parameter(knots[:], sigmas[:], positive),
      heston_constant_parameter(
        -0.75,
        @optimization.BoundaryConstraint::new(-1.0, 1.0),
      ),
      @lattice.TimeGrid::from_iter([0.25, 0.75, 10.0].iter()),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let option = @instruments.OneAssetOption::new(
      payoff,
      @valuation.EuropeanExercise::new(end),
    )
    let gatheral = heston_reference_npv(
      option,
      AnalyticPTDHestonEngine::new(model),
    )
    let ap = AnalyticPTDHestonEngine::with_integration(
      model,
      AndersenPiterbarg,
      @integrals.FourierIntegration::discrete_trapezoid(evaluations=128),
      andersen_piterbarg_epsilon=1.0e-12,
    )
    @testkit.assert_golden(
      heston_reference_npv(option, ap),
      gatheral,
      atol=1.0e-10,
      rtol=0.0,
    )

    let process = fn(spot, variance, sigma) raise {
      @heston.HestonProcess::new(
        rate,
        dividend,
        spot,
        variance,
        1.0,
        0.1,
        sigma,
        -0.75,
        discretization=@heston.QuadraticExponentialMartingale,
      )
    }
    let rng = @montecarlo.MultiVariate::pseudo_random()
    let first = @montecarlo.MultiPathGenerator::new(
      process(spot, 0.1, sigmas[0]),
      @lattice.TimeGrid::new(knots[0], 6),
      rng.make_sequence_generator(12, 1234UL),
    )
    let seed_rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=5678UL)
    let second_grid = @lattice.TimeGrid::new(knots[1] - knots[0], 12)
    let third_grid = @lattice.TimeGrid::new(maturity - knots[1], 6)
    let stats = @statistics.GeneralStatistics::new()
    let discount = rate.get().discount(end)
    for _ in 0..<10000 {
      let mut price = 0.0
      for j in 0..<2 {
        let first_path = (if j == 0 {
            first.next()
          } else {
            first.antithetic()
          }).value
        let second = @montecarlo.MultiPathGenerator::new(
          process(
            @quotes.make_quote_handle(first_path[0].back()),
            first_path[1].back(),
            sigmas[1],
          ),
          second_grid,
          rng.make_sequence_generator(24, seed_rng.nextInt32().to_uint64()),
        )
        let second_path = second.next().value
        let third = @montecarlo.MultiPathGenerator::new(
          process(
            @quotes.make_quote_handle(second_path[0].back()),
            second_path[1].back(),
            sigmas[2],
          ),
          third_grid,
          rng.make_sequence_generator(12, seed_rng.nextInt32().to_uint64()),
        )
        let third_path = third.next().value
        price += 0.5 * @valuation.Payoff::evaluate(payoff, third_path[0].back())
      }
      stats.add(price * discount)
    }
    @testkit.assert_golden(
      stats.mean(),
      gatheral,
      atol=3.0 * stats.error_estimate(),
      rtol=0.0,
    )
  })
}
