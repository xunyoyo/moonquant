// Ported from QuantLib v1.44 test-suite/batesmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2008 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
fn bates_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn bates_flat_rate(
  rate : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  bates_yield_handle(
    @yield.FlatForward::with_settlement_days_rate(
      0, calendar, rate, day_counter,
    ),
  )
}

///|
test "batesmodel.cpp::testAnalyticVsBlack" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::todays_date()
    @observe.Settings::set(evaluation_date=Some(settlement))
    let dc = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let expiry = settlement.add_period(@time.Period::new(6, @time.Months))
    let risk_free = bates_flat_rate(0.1, dc)
    let dividend = bates_flat_rate(0.04, dc)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 30.0)
    let option = @options.VanillaOption::new(
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    let t = dc.year_fraction(settlement, expiry)
    let forward = 32.0 * @core_math.exp((0.1 - 0.04) * t)
    let expected = @formulas.black_formula_from_payoff(
        payoff,
        forward,
        (0.05 * t).sqrt(),
      ) *
      @core_math.exp(-0.1 * t)
    let process = @heston.BatesProcess::new(
      risk_free,
      dividend,
      @quotes.make_quote_handle(32.0),
      0.05,
      5.0,
      0.05,
      1.0e-4,
      0.0,
      0.0001,
      0.0,
      0.0001,
    )
    let engines : Array[&@instruments.OneAssetOptionEngine] = [
      @heston_engine.BatesEngine::new(
        @equity_models.BatesModel::new(process),
        integration_order=64,
      ),
      @heston_engine.BatesDetJumpEngine::new(
        @equity_models.BatesDetJumpModel::new(
          process,
          kappa_lambda=1.0,
          theta_lambda=0.0001,
        ),
        integration_order=64,
      ),
      @heston_engine.BatesDoubleExpEngine::new(
        @equity_models.BatesDoubleExpModel::new(
          process.heston,
          lambda=0.0001,
          nu_up=0.0001,
          nu_down=0.0001,
        ),
        integration_order=64,
      ),
      @heston_engine.BatesDoubleExpDetJumpEngine::new(
        @equity_models.BatesDoubleExpDetJumpModel::new(
          process.heston,
          lambda=0.0001,
          nu_up=0.0001,
          nu_down=0.0001,
          p=0.5,
          kappa_lambda=1.0,
          theta_lambda=0.0001,
        ),
        integration_order=64,
      ),
    ]
    for engine in engines {
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=2.0e-7,
        rtol=0.0,
      )
    }
  })
}

///|
fn bates_calibration_error(
  helpers : Array[&@models.CalibrationHelper],
) -> Double raise {
  let mut sse = 0.0
  for helper in helpers {
    let error = @models.CalibrationHelper::calibration_error(helper) * 100.0
    sse += error * error
  }
  sse
}

///|
test "batesmodel.cpp::testDAXCalibration" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let days = [13, 41, 75, 165, 256, 345, 524, 703]
    let rates = [0.0357, 0.0349, 0.0341, 0.0355, 0.0359, 0.0368, 0.0386, 0.0401]
    let dates = [settlement]
    let curve_rates = [0.0357]
    for i in 0..<8 {
      dates.push(settlement.add_days(days[i]))
      curve_rates.push(rates[i])
    }
    let risk_free = bates_yield_handle(
      @yield.ZeroCurve::new(dates, curve_rates, dc),
    )
    let dividend = bates_yield_handle(
      @yield.FlatForward::with_rate(settlement, 0.0, dc),
    )
    let volatilities = [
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
    let strikes = [
      3400.0, 3600.0, 3800.0, 4000.0, 4200.0, 4400.0, 4500.0, 4600.0, 4800.0, 5000.0,
      5200.0, 5400.0, 5600.0,
    ]
    let spot = @quotes.make_quote_handle(4468.17)
    let v0 = 0.0433
    let process = @heston.BatesProcess::new(
      risk_free, dividend, spot, v0, 1.0, v0, 1.0, 0.0, 1.1098, -0.1285, 0.1702,
    )
    let model = @equity_models.BatesModel::new(process)
    let analytic = @heston_engine.BatesEngine::new(model, integration_order=64)
    let helpers : Array[@equity_models.HestonModelHelper] = []
    let calibration_helpers : Array[&@models.CalibrationHelper] = []
    for s in 0..<strikes.length() {
      for m in 0..<days.length() {
        let maturity = @time.Period::new((days[m] + 3) / 7, @time.Weeks)
        let volatility = @quotes.make_quote_handle(volatilities[s][m])
        let helper = @equity_models.HestonModelHelper::new(
          maturity,
          calendar,
          spot.get().value(),
          strikes[s],
          volatility,
          risk_free,
          dividend,
          error_type=@models.ImpliedVolError,
        )
        @models.BlackCalibrationHelper::set_pricing_engine(
          helper,
          Some(analytic),
        )
        helpers.push(helper)
        calibration_helpers.push(helper)
      }
    }
    @models.CalibratedModel::calibrate(
      model,
      calibration_helpers[:],
      @optimization.LevenbergMarquardt::new(),
      @optimization.EndCriteria::new(400, 40, 1.0e-8, 1.0e-8, 1.0e-8),
    )
    @testkit.assert_golden(
      bates_calibration_error(calibration_helpers),
      36.6,
      atol=2.5,
      rtol=0.0,
    )

    let bates_process = @heston.BatesProcess::new(
      risk_free, dividend, spot, v0, 1.0, v0, 1.0, 0.0, 1.0, -0.1, 0.1,
    )
    let heston_process = @heston.HestonProcess::new(
      risk_free, dividend, spot, v0, 1.0, v0, 1.0, 0.0,
    )
    let engines : Array[(&@valuation.AbstractPricingEngine, Double)] = [
      (
        @heston_engine.BatesDetJumpEngine::new(
          @equity_models.BatesDetJumpModel::new(bates_process),
          integration_order=64,
        ),
        5896.37,
      ),
      (
        @heston_engine.BatesDoubleExpEngine::new(
          @equity_models.BatesDoubleExpModel::new(heston_process, lambda=1.0),
          integration_order=64,
        ),
        5499.29,
      ),
      (
        @heston_engine.BatesDoubleExpDetJumpEngine::new(
          @equity_models.BatesDoubleExpDetJumpModel::new(
            heston_process,
            lambda=1.0,
          ),
          integration_order=64,
        ),
        6497.89,
      ),
    ]
    for (engine, expected) in engines {
      for helper in helpers {
        @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
      }
      @testkit.assert_golden(
        bates_calibration_error(calibration_helpers).abs(),
        expected,
        atol=0.1,
        rtol=0.0,
      )
    }
  })
}
