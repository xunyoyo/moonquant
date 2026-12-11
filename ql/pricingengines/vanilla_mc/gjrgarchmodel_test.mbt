// Ported from QuantLib v1.44 test-suite/gjrgarchmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Yee Man Chan

///|
fn vanilla_mc_test_flat_curves(
  today : @time.Date,
  day_counter : @time.DayCounter,
) -> (
  @observe.Handle[&@yield.YieldTermStructure],
  @observe.Handle[&@yield.YieldTermStructure],
) raise @base.QlError {
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend.link_to(Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)))
  (risk_free, dividend)
}

///|
test "gjrgarchmodel.cpp::testEngines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 12, 11)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let (risk_free, dividend) = vanilla_mc_test_flat_curves(today, day_counter)
    let strikes = [35.0, 40.0, 45.0, 50.0, 55.0, 60.0]
    let maturities = [90, 180]
    let lambdas = [0.0, 0.1, 0.2]
    let analytic = [
      15.4315, 10.5552, 5.9625, 2.3282, 0.5408, 0.0835, 15.8969, 11.2173, 6.9112,
      3.4788, 1.3769, 0.4357, 15.4556, 10.6929, 6.2381, 2.6831, 0.7822, 0.1738, 16.0587,
      11.5338, 7.3170, 3.9074, 1.7279, 0.6568, 15.8000, 11.2734, 7.0376, 3.6767,
      1.5871, 0.5934, 16.9286, 12.3170, 8.0405, 4.6348, 2.3429, 1.0590,
    ]
    let mc_values = [
      15.4332, 10.5453, 5.9351, 2.3521, 0.5597, 0.0776, 15.8910, 11.1772, 6.8827,
      3.5096, 1.4196, 0.4502, 15.4580, 10.6433, 6.2019, 2.7513, 0.8374, 0.1706, 15.9884,
      11.4139, 7.3103, 4.0497, 1.8862, 0.7322, 15.6619, 11.1263, 7.0968, 3.9152,
      1.8133, 0.7010, 16.5195, 12.3181, 8.6085, 5.5700, 3.3103, 1.8053,
    ]
    for k in 0..<3 {
      let lambda = lambdas[k]
      let m1 = 0.93 +
        (
          0.024 +
          0.059 *
          @distributions.CumulativeNormalDistribution::new().evaluate(lambda)
        ) *
        (1.0 + lambda * lambda) +
        0.059 *
        lambda *
        @math.exp(-lambda * lambda / 2.0) /
        (2.0 * @base.M_PI).sqrt()
      let v0 = 2.0e-6 / (1.0 - m1)
      let process = @heston.GJRGARCHProcess::new(
        risk_free,
        dividend,
        @quotes.quote_handle(@quotes.SimpleQuote::new(Some(50.0))),
        v0,
        2.0e-6,
        0.024,
        0.93,
        0.059,
        lambda,
        days_per_year=365.0,
      )
      let mc_engine = @vanilla_mc.MakeMCEuropeanGJRGARCHEngine::new(process)
        .withStepsPerYear(20)
        .withAbsoluteTolerance(0.02)
        .withSeed(1234UL)
        .operator()
      let analytic_engine = @analytic.AnalyticGJRGARCHEngine::new(
        @equity_models.GJRGARCHModel::new(process),
      )
      for i in 0..<2 {
        for j in 0..<6 {
          let index = k * 12 + i * 6 + j
          let payoff = @instruments.PlainVanillaPayoff::new(
            @valuation.Call,
            strikes[j],
          )
          let exercise = @valuation.EuropeanExercise::new(
            today.add_days(maturities[i]),
          )
          let option = @options.VanillaOption::new(payoff, exercise)
          option.set_pricing_engine(mc_engine)
          let calculated = @valuation.Instrument::npv(option)
          option.set_pricing_engine(analytic_engine)
          let expected = @valuation.Instrument::npv(option)
          let tolerance = 7.5e-2
          @testkit.assert_golden(
            expected,
            analytic[index],
            atol=2.0 * tolerance,
            rtol=0.0,
          )
          @testkit.assert_golden(
            calculated,
            mc_values[index],
            atol=2.0 * tolerance,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
test "gjrgarchmodel.cpp::testDAXCalibration" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar : @time.Calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let days = [13, 41, 75, 165, 256, 345, 524, 703]
    let rates = [0.0357, 0.0349, 0.0341, 0.0355, 0.0359, 0.0368, 0.0386, 0.0401]
    let dates = Array::new(capacity=9)
    let curve_rates = Array::new(capacity=9)
    dates.push(settlement)
    curve_rates.push(0.0357)
    for i in 0..<8 {
      dates.push(settlement.add_days(days[i]))
      curve_rates.push(rates[i])
    }
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    risk_free.link_to(
      Some(@yield.ZeroCurve::new(dates, curve_rates, day_counter)),
    )
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend.link_to(
      Some(@yield.FlatForward::with_rate(settlement, 0.0, day_counter)),
    )
    let volatilities = [
      0.6625, 0.4875, 0.4204, 0.3667, 0.3431, 0.3267, 0.3121, 0.3121, 0.6007, 0.4543,
      0.3967, 0.3511, 0.3279, 0.3154, 0.2984, 0.2921, 0.5084, 0.4221, 0.3718, 0.3327,
      0.3155, 0.3027, 0.2919, 0.2889, 0.4541, 0.3869, 0.3492, 0.3149, 0.2963, 0.2926,
      0.2819, 0.2800, 0.4060, 0.3607, 0.3330, 0.2999, 0.2887, 0.2811, 0.2751, 0.2775,
      0.3726, 0.3396, 0.3108, 0.2781, 0.2788, 0.2722, 0.2661, 0.2686, 0.3550, 0.3277,
      0.3012, 0.2781, 0.2781, 0.2661, 0.2661, 0.2681, 0.3428, 0.3209, 0.2958, 0.2740,
      0.2688, 0.2627, 0.2580, 0.2620, 0.3302, 0.3062, 0.2799, 0.2631, 0.2573, 0.2533,
      0.2504, 0.2544, 0.3343, 0.2959, 0.2705, 0.2540, 0.2504, 0.2464, 0.2448, 0.2462,
      0.3460, 0.2845, 0.2624, 0.2463, 0.2425, 0.2385, 0.2373, 0.2422, 0.3857, 0.2860,
      0.2578, 0.2399, 0.2357, 0.2327, 0.2312, 0.2351, 0.3976, 0.2860, 0.2607, 0.2356,
      0.2297, 0.2268, 0.2241, 0.2320,
    ]
    let strikes = [
      3400.0, 3600.0, 3800.0, 4000.0, 4200.0, 4400.0, 4500.0, 4600.0, 4800.0, 5000.0,
      5200.0, 5400.0, 5600.0,
    ]
    let spot = 4468.17
    let m1 = 0.93 +
      (
        0.024 +
        0.059 * @distributions.CumulativeNormalDistribution::new().evaluate(0.1)
      ) *
      (1.0 + 0.1 * 0.1) +
      0.059 * 0.1 * @math.exp(-0.1 * 0.1 / 2.0) / (2.0 * @base.M_PI).sqrt()
    let v0 = 2.0e-6 / (1.0 - m1)
    let process = @heston.GJRGARCHProcess::new(
      risk_free,
      dividend,
      @quotes.quote_handle(@quotes.SimpleQuote::new(Some(spot))),
      v0,
      2.0e-6,
      0.024,
      0.93,
      0.059,
      0.1,
      days_per_year=365.0,
    )
    let model = @equity_models.GJRGARCHModel::new(process)
    let pricing_engine = @analytic.AnalyticGJRGARCHEngine::new(model)
    let helpers : Array[&@models.CalibrationHelper] = []
    for s in 3..<10 {
      for m in 0..<3 {
        let volatility = @quotes.quote_handle(
          @quotes.SimpleQuote::new(Some(volatilities[s * 8 + m])),
        )
        let maturity = @time.Period::new((days[m] + 3) / 7, @time.Weeks)
        let helper = @equity_models.HestonModelHelper::new(
          maturity,
          calendar,
          spot,
          strikes[s],
          volatility,
          risk_free,
          dividend,
          error_type=@models.ImpliedVolError,
        )
        @models.BlackCalibrationHelper::set_pricing_engine(
          helper,
          Some(pricing_engine),
        )
        helpers.push(helper)
      }
    }
    let simplex : &@optimization.OptimizationMethod = @optimization.Simplex::new(
      0.05,
    )
    @models.CalibratedModel::calibrate(
      model,
      helpers.view(),
      simplex,
      @optimization.EndCriteria::new(400, 40, 1.0e-8, 1.0e-8, 1.0e-8),
    )
    let mut sum_squared_error = 0.0
    for helper in helpers {
      let difference = @models.CalibrationHelper::calibration_error(helper) *
        100.0
      sum_squared_error += difference * difference
    }
    assert_true(sum_squared_error <= 15.0)
  })
}
