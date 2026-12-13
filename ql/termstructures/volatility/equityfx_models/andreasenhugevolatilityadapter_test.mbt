// Ported from QuantLib v1.44 test-suite/andreasenhugevolatilityinterpl.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017, 2018 Klaus Spanderen

///|
priv struct AdapterCalibrationData {
  spot : @observe.Handle[&@quotes.Quote]
  risk_free : @observe.Handle[&@yield.YieldTermStructure]
  dividend : @observe.Handle[&@yield.YieldTermStructure]
  calibration_set : CalibrationSet
}

///|
priv struct AdapterCalibrationResults {
  calibration_type : CalibrationType
  interpolation_type : InterpolationType
  max_error : Double
  avg_error : Double
  lv_max_error : Double
  lv_avg_error : Double
}

///|
fn adapter_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn adapter_day_counter() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
fn adapter_flat_curve(
  today : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  adapter_yield_handle(
    @yield.FlatForward::with_rate(today, rate, adapter_day_counter()),
  )
}

///|
fn adapter_black_handle(
  surface : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(surface => {
    @observe.Observable::node(surface)
  })
  handle.link_to(Some(surface))
  handle
}

///|
fn adapter_local_handle(
  surface : &@equityfx.LocalVolTermStructure,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(surface => {
    @observe.Observable::node(surface)
  })
  handle.link_to(Some(surface))
  handle
}

///|
fn adapter_vanilla(
  maturity : @time.Date,
  strike : Double,
  option_type : @valuation.OptionType,
) -> @options.VanillaOption raise @base.QlError {
  @options.VanillaOption::new(
    @instruments.PlainVanillaPayoff::new(option_type, strike),
    @valuation.EuropeanExercise::new(maturity),
  )
}

///|
fn adapter_payoff(
  option : @options.VanillaOption,
) -> @instruments.PlainVanillaPayoff raise {
  guard @instruments.as_plain_vanilla_payoff(
      @valuation.OptionInstrument::payoff(option),
    )
    is Some(payoff) else {
    fail("expected a plain vanilla payoff")
  }
  payoff
}

///|
fn adapter_months(
  today : @time.Date,
  months : Int32,
) -> @time.Date raise @base.QlError {
  today.add_period(@time.Period::new(months, Months))
}

///|
fn andreasen_huge_example_data() -> AdapterCalibrationData raise {
  let spot_value = 2772.7
  let spot = @quotes.make_quote_handle(spot_value)
  let maturity_times = [
    0.025, 0.101, 0.197, 0.274, 0.523, 0.772, 1.769, 2.267, 2.784, 3.781, 4.778,
    5.774,
  ]
  let raw = [
    [
      0.5131, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.3366,
      0.3291, 0.0000, 0.0000,
    ],
    [
      0.5864, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.3178,
      0.3129, 0.3008, 0.0000,
    ],
    [
      0.6597, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.3019,
      0.2976, 0.2975, 0.0000,
    ],
    [
      0.7330, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.2863,
      0.2848, 0.2848, 0.0000,
    ],
    [
      0.7697, 0.0000, 0.0000, 0.0000, 0.3262, 0.3079, 0.3001, 0.2843, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      0.8063, 0.0000, 0.0000, 0.0000, 0.3058, 0.2936, 0.2876, 0.2753, 0.2713, 0.2711,
      0.2711, 0.2722, 0.2809,
    ],
    [
      0.8430, 0.0000, 0.0000, 0.0000, 0.2887, 0.2798, 0.2750, 0.2666, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      0.8613, 0.3365, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      0.8796, 0.3216, 0.2906, 0.2764, 0.2717, 0.2663, 0.2637, 0.2575, 0.2555, 0.2580,
      0.2585, 0.2611, 0.2693,
    ],
    [
      0.8979, 0.3043, 0.2797, 0.2672, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      0.9163, 0.2880, 0.2690, 0.2578, 0.2557, 0.2531, 0.2519, 0.2497, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      0.9346, 0.2724, 0.2590, 0.2489, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      0.9529, 0.2586, 0.2488, 0.2405, 0.2407, 0.2404, 0.2411, 0.2418, 0.2410, 0.2448,
      0.2469, 0.2501, 0.2584,
    ],
    [
      0.9712, 0.2466, 0.2390, 0.2329, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      0.9896, 0.2358, 0.2300, 0.2253, 0.2269, 0.2284, 0.2299, 0.2347, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.0079, 0.2247, 0.2213, 0.2184, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.0262, 0.2159, 0.2140, 0.2123, 0.2142, 0.2173, 0.2198, 0.2283, 0.2275, 0.2322,
      0.2384, 0.2392, 0.2486,
    ],
    [
      1.0445, 0.2091, 0.2076, 0.2069, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.0629, 0.2056, 0.2024, 0.2025, 0.2039, 0.2074, 0.2104, 0.2213, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.0812, 0.2045, 0.1982, 0.1984, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.0995, 0.2025, 0.1959, 0.1944, 0.1962, 0.1988, 0.2022, 0.2151, 0.2161, 0.2219,
      0.2269, 0.2305, 0.2399,
    ],
    [
      1.1178, 0.1933, 0.1929, 0.1920, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.1362, 0.0000, 0.0000, 0.0000, 0.1902, 0.1914, 0.1950, 0.2091, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.1728, 0.0000, 0.0000, 0.0000, 0.1885, 0.1854, 0.1888, 0.2039, 0.2058, 0.2122,
      0.2186, 0.2223, 0.2321,
    ],
    [
      1.2095, 0.0000, 0.0000, 0.0000, 0.1867, 0.1811, 0.1839, 0.1990, 0.0000, 0.0000,
      0.0000, 0.0000, 0.0000,
    ],
    [
      1.2461, 0.0000, 0.0000, 0.0000, 0.1871, 0.1785, 0.1793, 0.1945, 0.0000, 0.2054,
      0.2103, 0.2164, 0.2251,
    ],
    [
      1.3194, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.1988,
      0.2054, 0.2105, 0.2190,
    ],
    [
      1.3927, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.1930,
      0.2002, 0.2054, 0.2135,
    ],
    [
      1.4660, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.1849,
      0.1964, 0.2012, 0.0000,
    ],
  ]
  let today = @time.Date::new(2010, 3, 1)
  let risk_free = adapter_flat_curve(today, 0.0)
  let dividend = adapter_flat_curve(today, 0.0)
  let calibration_set : CalibrationSet = []
  for row in raw {
    let strike = spot_value * row[0]
    let option_type = if strike < spot_value {
      @valuation.Put
    } else {
      @valuation.Call
    }
    for j in 0..<maturity_times.length() {
      let vol = row[j + 1]
      if vol > @base.QL_EPSILON {
        let maturity = today.add_days((365.0 * maturity_times[j]).to_int())
        calibration_set.push(
          (
            adapter_vanilla(maturity, strike, option_type),
            @quotes.SimpleQuote::new(Some(vol)),
          ),
        )
      }
    }
  }
  { spot, risk_free, dividend, calibration_set, }
}

///|
fn check_adapter_calibration(
  data : AdapterCalibrationData,
  expected : AdapterCalibrationResults,
) -> Unit raise {
  let risk_free = data.risk_free.get()
  let dividend = data.dividend.get()
  let dc = @curvebase.TermStructure::day_counter(risk_free)
  let today = @curvebase.TermStructure::reference_date(risk_free)
  @observe.Settings::set(evaluation_date=Some(today))
  let interpl = AndreasenHugeVolatilityInterpl::new(
    data.calibration_set,
    data.spot,
    data.risk_free,
    data.dividend,
    interpolation_type=expected.interpolation_type,
    calibration_type=expected.calibration_type,
  )
  let (_, max_error, avg_error) = interpl.calibration_error()
  assert_true(
    max_error <= expected.max_error,
    msg="maximum calibration error \{max_error}",
  )
  assert_true(
    avg_error <= expected.avg_error,
    msg="average calibration error \{avg_error}",
  )
  let black_vol : &@equityfx.BlackVolTermStructure = AndreasenHugeVolatilityAdapter::new(
    interpl,
    eps=1.0e-12,
  )
  let local_vol = AndreasenHugeLocalVolAdapter::new(interpl)
  let process = @equity_process.GeneralizedBlackScholesProcess::with_local_volatility(
    data.spot,
    data.dividend,
    data.risk_free,
    adapter_black_handle(black_vol),
    adapter_local_handle(local_vol),
  )
  let mut lv_max_error = 0.0
  let mut lv_avg_error = 0.0
  for i, entry in data.calibration_set {
    let (option, quote) = entry
    let payoff = adapter_payoff(option)
    let strike = @instruments.StrikedTypePayoff::strike(payoff)
    let option_type = @instruments.TypePayoff::option_type(payoff)
    let maturity = @valuation.OptionInstrument::exercise(option).last_date()
    let time = dc.year_fraction(today, maturity)
    let expected_vol = quote.value()
    let calculated_vol = black_vol.black_vol_time(
      time,
      strike,
      extrapolate=true,
    )
    @testkit.assert_golden(
      calculated_vol,
      expected_vol,
      atol=Double::max(1.0e-10, 1.01 * max_error),
      rtol=0.0,
    )
    let spot = data.spot.get().value()
    let npv = adapter_local_vol_npv(
      process,
      time,
      spot,
      payoff,
      Int32::max(30, (100.0 * time).to_int()),
      200,
    )
    let discount = risk_free.discount_time(time)
    let forward = spot * dividend.discount_time(time) / discount
    let implied_vol = @formulas.black_formula_implied_std_dev_li_rs(
        option_type,
        strike,
        forward,
        npv,
        discount~,
        accuracy=1.0e-12,
      ) /
      time.sqrt()
    let error = (implied_vol - expected_vol).abs()
    lv_max_error = Double::max(error, lv_max_error)
    lv_avg_error = (i.to_double() * lv_avg_error + error) / (i + 1).to_double()
  }
  assert_true(
    lv_max_error <= expected.lv_max_error,
    msg="maximum local volatility calibration error \{lv_max_error}",
  )
  // QuantLib compares the implied calibration average here and reports the local average.
  assert_true(
    avg_error <= expected.lv_avg_error,
    msg="calibration average \{avg_error}, local volatility average \{lv_avg_error}",
  )
}

///|
test "andreasenhugevolatilityinterpl.cpp::testAndreasenHugeCall" {
  @testkit.with_saved_settings(fn() raise {
    check_adapter_calibration(andreasen_huge_example_data(), {
      calibration_type: Call,
      interpolation_type: CubicSpline,
      max_error: 0.0015,
      avg_error: 0.00035,
      lv_max_error: 0.0015,
      lv_avg_error: 0.00035,
    })
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testAndreasenHugeCallPut" {
  @testkit.with_saved_settings(fn() raise {
    check_adapter_calibration(andreasen_huge_example_data(), {
      calibration_type: CallPut,
      interpolation_type: CubicSpline,
      max_error: 0.0015,
      avg_error: 0.00035,
      lv_max_error: 0.0015,
      lv_avg_error: 0.00035,
    })
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testAndreasenHugePut" {
  @testkit.with_saved_settings(fn() raise {
    check_adapter_calibration(andreasen_huge_example_data(), {
      calibration_type: Put,
      interpolation_type: CubicSpline,
      max_error: 0.0015,
      avg_error: 0.00035,
      lv_max_error: 0.0020,
      lv_avg_error: 0.00035,
    })
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testLinearInterpolation" {
  @testkit.with_saved_settings(fn() raise {
    check_adapter_calibration(andreasen_huge_example_data(), {
      calibration_type: CallPut,
      interpolation_type: Linear,
      max_error: 0.0020,
      avg_error: 0.00015,
      lv_max_error: 0.0040,
      lv_avg_error: 0.00035,
    })
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testPiecewiseConstantInterpolation" {
  @testkit.with_saved_settings(fn() raise {
    check_adapter_calibration(andreasen_huge_example_data(), {
      calibration_type: CallPut,
      interpolation_type: PiecewiseConstant,
      max_error: 0.0025,
      avg_error: 0.00025,
      lv_max_error: 0.0040,
      lv_avg_error: 0.00035,
    })
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testTimeDependentInterestRates" {
  @testkit.with_saved_settings(fn() raise {
    let original = andreasen_huge_example_data()
    let today = @curvebase.TermStructure::reference_date(
      original.risk_free.get(),
    )
    let dc = @curvebase.TermStructure::day_counter(original.risk_free.get())
    @observe.Settings::set(evaluation_date=Some(today))
    let dates = []
    for days in [0, 41, 75, 165, 256, 345, 524, 2190] {
      dates.push(today.add_days(days))
    }
    let risk_free = adapter_yield_handle(
      @yield.ZeroCurve::new(
        dates,
        [0.0167, 0.023, 0.03234, 0.034, 0.038, 0.042, 0.047, 0.053],
        dc,
      ),
    )
    let dividend = adapter_yield_handle(
      @yield.ZeroCurve::new(
        dates,
        [0.01, 0.011, 0.013, 0.014, 0.02, 0.025, 0.067, 0.072],
        dc,
      ),
    )
    let model = @equity.HestonModel::new(
      @heston.HestonProcess::new(
        risk_free,
        dividend,
        original.spot,
        0.09,
        2.0,
        0.09,
        0.4,
        -0.75,
      ),
    )
    let engine = @heston_engine.AnalyticHestonEngine::with_integration(
      model,
      AndersenPiterbarg,
      @integrals.FourierIntegration::discrete_trapezoid(evaluations=128),
    )
    let calibration_set : CalibrationSet = []
    for entry in original.calibration_set {
      let (option, _) = entry
      let payoff = adapter_payoff(option)
      let strike = @instruments.StrikedTypePayoff::strike(payoff)
      let option_type = @instruments.TypePayoff::option_type(payoff)
      let time = dc.year_fraction(
        today,
        @valuation.OptionInstrument::exercise(option).last_date(),
      )
      let discount = risk_free.get().discount_time(time)
      let forward = original.spot.get().value() *
        dividend.get().discount_time(time) /
        discount
      option.set_pricing_engine(engine)
      let vol = @formulas.black_formula_implied_std_dev_li_rs(
          option_type,
          strike,
          forward,
          @valuation.Instrument::npv(option),
          discount~,
          accuracy=1.0e-12,
        ) /
        time.sqrt()
      calibration_set.push((option, @quotes.SimpleQuote::new(Some(vol))))
    }
    check_adapter_calibration(
      { spot: original.spot, risk_free, dividend, calibration_set, },
      {
        calibration_type: CallPut,
        interpolation_type: CubicSpline,
        max_error: 0.0020,
        avg_error: 0.0003,
        lv_max_error: 0.0020,
        lv_avg_error: 0.0004,
      },
    )
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testFlatVolCalibration" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 11, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let exp_months = [1, 3, 6, 9, 12, 24, 36, 48, 60, 84, 120]
    let moneyness = [0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5]
    let spot = @quotes.make_quote_handle(100.0)
    let risk_free = adapter_flat_curve(today, 0.02)
    let dividend = adapter_flat_curve(today, 0.0)
    let vol = 0.18
    let quote : &@quotes.Quote = @quotes.SimpleQuote::new(Some(vol))
    let calibration_set : CalibrationSet = []
    for months in exp_months {
      let expiry = adapter_months(today, months)
      let time = @curvebase.TermStructure::time_from_reference(
        risk_free.get(),
        expiry,
      )
      let forward = spot.get().value() /
        risk_free.get().discount_time(time) *
        dividend.get().discount_time(time)
      for m in moneyness {
        let strike = forward * m
        let mn = @core_math.ln(forward / strike) / time.sqrt()
        if mn.abs() < 3.72 * vol {
          let option_type = if strike > forward {
            @valuation.Call
          } else {
            @valuation.Put
          }
          calibration_set.push(
            (adapter_vanilla(expiry, strike, option_type), quote),
          )
        }
      }
    }
    check_adapter_calibration({ spot, risk_free, dividend, calibration_set, }, {
      calibration_type: Put,
      interpolation_type: CubicSpline,
      max_error: 1.0e-10,
      avg_error: 1.0e-10,
      lv_max_error: 0.0006,
      lv_avg_error: 0.0002,
    })
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testSingleOptionCalibration" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 1, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let risk_free = adapter_flat_curve(today, 0.025)
    let dividend = adapter_flat_curve(today, 0.085)
    let spot = @quotes.make_quote_handle(10.0)
    let expiry = today.add_period(@time.Period::new(1, Years))
    let option = adapter_vanilla(expiry, 10.0, @valuation.Call)
    let quote : &@quotes.Quote = @quotes.SimpleQuote::new(Some(0.3))
    let set : CalibrationSet = [(option, quote)]
    for
      interpolation_type in [
        InterpolationType::Linear,
        InterpolationType::CubicSpline,
        InterpolationType::PiecewiseConstant,
      ] {
      for
        calibration_type in [
          CalibrationType::Put,
          CalibrationType::Call,
          CalibrationType::CallPut,
        ] {
        let interpl = AndreasenHugeVolatilityInterpl::new(
          set,
          spot,
          risk_free,
          dividend,
          interpolation_type~,
          calibration_type~,
          n_grid_points=50,
        )
        let surface : &@equityfx.BlackVolTermStructure = AndreasenHugeVolatilityAdapter::new(
          interpl,
        )
        let calculated = @equityfx.BlackVolTermStructure::black_vol(
          surface, expiry, 10.0,
        )
        @testkit.assert_golden(calculated, 0.3, atol=1.0e-4, rtol=0.0)
      }
    }
  })
}

///|
fn adapter_sabr_data() -> (AdapterCalibrationData, Array[Double]) raise {
  let today = @time.Date::new(2018, 1, 4)
  let expiry = today.add_period(@time.Period::new(20, Years))
  let time = adapter_day_counter().year_fraction(today, expiry)
  let alpha = 0.15
  let beta = 0.8
  let nu = 0.5
  let rho = -0.48
  let forward = 0.03
  let strikes = [0.02, 0.025, 0.03, 0.035, 0.04, 0.05, 0.06]
  let spot = @quotes.make_quote_handle(forward)
  let risk_free = adapter_flat_curve(today, forward)
  let dividend = adapter_flat_curve(today, forward)
  let calibration_set : CalibrationSet = []
  for strike in strikes {
    let vol = @parametric.sabr_volatility(
      strike, forward, time, alpha, beta, nu, rho,
    )
    calibration_set.push(
      (
        adapter_vanilla(expiry, strike, @valuation.Call),
        @quotes.SimpleQuote::new(Some(vol)),
      ),
    )
  }
  (
    { spot, risk_free, dividend, calibration_set, },
    [alpha, beta, nu, rho, forward, time],
  )
}

///|
test "andreasenhugevolatilityinterpl.cpp::testPeterAndFabiensExample" {
  @testkit.with_saved_settings(fn() raise {
    let (data, params) = adapter_sabr_data()
    let interpl = AndreasenHugeVolatilityInterpl::new(
      data.calibration_set,
      data.spot,
      data.risk_free,
      data.dividend,
    )
    let surface : &@equityfx.BlackVolTermStructure = AndreasenHugeVolatilityAdapter::new(
      interpl,
    )
    let alpha = params[0]
    let beta = params[1]
    let nu = params[2]
    let rho = params[3]
    let forward = params[4]
    let time = params[5]
    for i in 0..<40 {
      let strike = 0.02 + i.to_double() * 0.001
      let sabr_vol = @parametric.sabr_volatility(
        strike, forward, time, alpha, beta, nu, rho,
      )
      let ah_vol = surface.black_vol_time(time, strike, extrapolate=true)
      assert_true(
        ah_vol.is_finite() && (sabr_vol - ah_vol).abs() <= 0.005,
        msg="SABR volatility difference at strike {strike}",
      )
    }
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testDifferentOptimizers" {
  @testkit.with_saved_settings(fn() raise {
    let (data, _) = adapter_sabr_data()
    let levenberg_marquardt : &@optimization.OptimizationMethod = @optimization.LevenbergMarquardt::new()
    let bfgs : &@optimization.OptimizationMethod = @optimization.BFGS::new()
    let simplex : &@optimization.OptimizationMethod = @optimization.Simplex::new(
      0.2,
    )
    let optimizers = [levenberg_marquardt, bfgs, simplex]
    for optimizer in optimizers {
      let interpl = AndreasenHugeVolatilityInterpl::new(
        data.calibration_set,
        data.spot,
        data.risk_free,
        data.dividend,
        interpolation_type=CubicSpline,
        calibration_type=Call,
        n_grid_points=400,
        optimization_method=optimizer,
      )
      let (_, _, avg_error) = interpl.calibration_error()
      assert_true(
        avg_error.is_finite() && avg_error <= 0.0001,
        msg="optimizer calibration error {avg_error}",
      )
    }
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testMovingReferenceDate" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 1, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let curve = @yield.FlatForward::with_settlement_days_rate(
      0,
      calendar,
      0.04,
      adapter_day_counter(),
    )
    let ts = adapter_yield_handle(curve)
    let spot = @quotes.make_quote_handle(100.0)
    let expiry = today.add_period(@time.Period::new(1, Months))
    let option = adapter_vanilla(expiry, 100.0, @valuation.Call)
    let set : CalibrationSet = [(option, @quotes.SimpleQuote::new(Some(0.2)))]
    let interpl = AndreasenHugeVolatilityInterpl::new(set, spot, ts, ts)
    let tolerance = 1.0e-8
    let surface = AndreasenHugeVolatilityAdapter::new(interpl, eps=tolerance)
    let surface : &@equityfx.BlackVolTermStructure = surface
    let local = AndreasenHugeLocalVolAdapter::new(interpl)
    assert_eq(@curvebase.TermStructure::reference_date(surface), today)
    assert_eq(local.reference_date(), today)
    let moved = @time.Date::new(2018, 1, 15)
    @observe.Settings::set(evaluation_date=Some(moved))
    assert_eq(@curvebase.TermStructure::reference_date(surface), moved)
    assert_eq(local.reference_date(), moved)
    let vol = surface.black_vol(expiry, 100.0, extrapolate=true)
    @testkit.assert_golden(vol, 0.2, atol=10.0 * tolerance, rtol=0.0)
  })
}

///|
test "andreasenhugevolatilityinterpl.cpp::testAndreasenHugeVolatilityAdapterAtmLevel" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 3, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.make_quote_handle(100.0)
    let risk_free = adapter_flat_curve(today, 0.05)
    let dividend = adapter_flat_curve(today, 0.02)
    let quote : &@quotes.Quote = @quotes.SimpleQuote::new(Some(0.2))
    let expiry = today.add_period(@time.Period::new(1, Years))
    let set : CalibrationSet = []
    for strike in [80.0, 100.0, 120.0] {
      set.push((adapter_vanilla(expiry, strike, @valuation.Call), quote))
    }
    let interpl = AndreasenHugeVolatilityInterpl::new(
      set, spot, risk_free, dividend,
    )
    let surface = AndreasenHugeVolatilityAdapter::new(interpl)
    for time in [0.25, 0.5, 1.0] {
      let expected = 100.0 *
        dividend.get().discount_time(time) /
        risk_free.get().discount_time(time)
      @testkit.assert_golden(
        surface.atm_level(time),
        expected,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
fn check_adapter_arbitrage_free(data : AdapterCalibrationData) -> Unit raise {
  let risk_free = data.risk_free.get()
  let dividend = data.dividend.get()
  let dc = @curvebase.TermStructure::day_counter(risk_free)
  let today = @curvebase.TermStructure::reference_date(risk_free)
  let interpl = AndreasenHugeVolatilityInterpl::new(
    data.calibration_set,
    data.spot,
    data.risk_free,
    data.dividend,
    interpolation_type=CubicSpline,
    calibration_type=CallPut,
    n_grid_points=5000,
  )
  let surface : &@equityfx.BlackVolTermStructure = AndreasenHugeVolatilityAdapter::new(
    interpl,
  )
  for weeks in 6..<52 {
    let maturity = today.add_period(@time.Period::new(weeks, Weeks))
    let time = dc.year_fraction(today, maturity)
    let forward = data.spot.get().value() *
      dividend.discount_time(time) /
      risk_free.discount_time(time)
    for i in 0..<28 {
      let m = -0.7 + i.to_double() * 0.05
      let eps = 0.025
      let strike = forward * @core_math.exp(m)
      let w = surface.black_variance_time(time, strike, extrapolate=true)
      let wp = surface.black_variance_time(
        time,
        forward * @core_math.exp(m + eps),
        extrapolate=true,
      )
      let wm = surface.black_variance_time(
        time,
        forward * @core_math.exp(m - eps),
        extrapolate=true,
      )
      let w1 = (wp - wm) / (2.0 * eps)
      let w2 = (wp + wm - 2.0 * w) / (eps * eps)
      let butterfly_term = 1.0 - m * w1 / (2.0 * w)
      let g = butterfly_term * butterfly_term -
        w1 * w1 / 4.0 * (1.0 / w + 0.25) +
        0.5 * w2
      assert_true(g >= 0.0, msg="butterfly condition at strike \\{strike}")
      let dt = 1.0 / 365.0
      let next_forward = data.spot.get().value() *
        dividend.discount_time(time + dt) /
        risk_free.discount_time(time + dt)
      let next_w = surface.black_variance_time(
        time + dt,
        next_forward * @core_math.exp(m),
        extrapolate=true,
      )
      assert_true(
        (next_w - w) / dt >= -1.0e-8,
        msg="calendar condition at strike \\{strike}",
      )
    }
  }
}

///|
test "andreasenhugevolatilityinterpl.cpp::testArbitrageFree" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 1, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.make_quote_handle(100.0)
    let risk_free = adapter_flat_curve(today, 0.13)
    let dividend = adapter_flat_curve(today, 0.03)
    let calibration_set : CalibrationSet = []
    for
      (months, strike, vol) in [
        (1, 100.0, 0.25),
        (3, 100.0, 0.35),
        (6, 100.0, 0.05),
        (6, 150.0, 0.35),
      ] {
      let expiry = adapter_months(today, months)
      calibration_set.push(
        (
          adapter_vanilla(expiry, strike, @valuation.Call),
          @quotes.SimpleQuote::new(Some(vol)),
        ),
      )
    }
    check_adapter_arbitrage_free({ spot, risk_free, dividend, calibration_set, })
    let spot = @quotes.make_quote_handle(100.0)
    let risk_free = adapter_flat_curve(today, 0.025)
    let dividend = adapter_flat_curve(today, 0.085)
    let calibration_set : CalibrationSet = []
    for strike in [35.0, 50.0, 75.0, 100.0, 125.0, 150.0, 200.0, 300.0] {
      for months in [1, 3, 6, 9, 12, 15, 18, 24] {
        let expiry = adapter_months(today, months)
        let time = adapter_day_counter().year_fraction(today, expiry)
        let forward = 100.0 *
          dividend.get().discount_time(time) /
          risk_free.get().discount_time(time)
        let moneyness = @core_math.ln(forward / strike) / time.sqrt()
        let vol = 0.35 +
          0.03 * moneyness +
          0.005 * moneyness * moneyness -
          0.02 * time -
          0.005 * moneyness * time
        if moneyness.abs() < 3.71 * vol {
          calibration_set.push(
            (
              adapter_vanilla(expiry, strike, @valuation.Call),
              @quotes.SimpleQuote::new(Some(vol)),
            ),
          )
        }
      }
    }
    check_adapter_arbitrage_free({ spot, risk_free, dividend, calibration_set, })
  })
}

///|
// Price the source fixtures' European options with continuous dividends.
// A lower barrier adds an absorbing boundary for the zero-rebate down-and-out.
fn adapter_local_vol_npv(
  process : @equity_process.GeneralizedBlackScholesProcess,
  maturity : Double,
  spot : Double,
  payoff : @instruments.PlainVanillaPayoff,
  t_grid : Int32,
  x_grid : Int32,
  lower_barrier? : Double,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
) -> Double raise {
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let (x_min_constraint, c_point) = match lower_barrier {
    Some(barrier) => (@core_math.ln(barrier), (@base.null(), @base.null()))
    None => (@base.null(), (strike, 0.1))
  }
  let equity_mesher = @fdm.FdmBlackScholesMesher::new(
    x_grid,
    process,
    maturity,
    strike,
    x_min_constraint~,
    c_point~,
  )
  let mesher = @grid.FdmMesherComposite::one(equity_mesher)
  let calculator = @fdm.FdmLogInnerValue::new(payoff, mesher, 0)
  let conditions = @fdm.FdmStepConditionComposite::new([], [])
  let boundaries : Array[&@grid.FdmBoundaryCondition] = []
  if lower_barrier is Some(_) {
    let boundary = @grid.FdmDirichletBoundary::new(mesher, 0.0, 0, Lower)
    boundaries.push(boundary)
  }
  let desc = @fdm.FdmSolverDesc::new(
    mesher, boundaries, conditions, calculator, maturity, t_grid, 0,
  )
  let handle = @observe.Handle::new(process => {
    @observe.Observable::node(process)
  })
  handle.link_to(Some(process))
  let solver = @solvers.FdmBlackScholesSolver::new(
    handle,
    strike,
    desc,
    scheme_desc=@solvers.FdmSchemeDesc::douglas(),
    local_vol=true,
    illegal_local_vol_overwrite~,
  )
  solver.valueAt(spot)
}

///|
test "andreasenhugevolatilityinterpl.cpp::testBarrierOptionPricing" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 1, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let risk_free = adapter_flat_curve(today, 0.01)
    let dividend = adapter_flat_curve(today, 0.03)
    let spot = @quotes.make_quote_handle(100.0)
    let heston_model = @equity.HestonModel::new(
      @heston.HestonProcess::new(
        risk_free, dividend, spot, 0.04, 2.0, 0.04, 0.4, -0.75,
      ),
    )
    let model_handle : @observe.Handle[@equity.HestonModel] = @observe.Handle::new(model => {
        @observe.Observable::node(model)
      },
    )
    model_handle.link_to(Some(heston_model))
    let heston_surface = HestonBlackVolSurface::new(model_handle)
    let heston_vol : &@equityfx.BlackVolTermStructure = heston_surface
    let process = @equity_process.GeneralizedBlackScholesProcess::new(
      spot,
      dividend,
      risk_free,
      adapter_black_handle(heston_vol),
    )
    let set : CalibrationSet = []
    for
      strike in [
        25.0, 50.0, 75.0, 90.0, 100.0, 110.0, 125.0, 150.0, 200.0, 400.0,
      ] {
      for months in [1, 3, 6, 9, 12] {
        let expiry = adapter_months(today, months)
        let time = adapter_day_counter().year_fraction(today, expiry)
        let vol = heston_vol.black_vol_time(time, strike)
        let mn = @core_math.ln(100.0 / strike) / time.sqrt()
        if mn.abs() < 3.07 * vol {
          set.push(
            (
              adapter_vanilla(expiry, strike, @valuation.Call),
              @quotes.SimpleQuote::new(Some(vol)),
            ),
          )
        }
      }
    }
    let interpl = AndreasenHugeVolatilityInterpl::new(
      set, spot, risk_free, dividend,
    )
    let local : &@equityfx.LocalVolTermStructure = AndreasenHugeLocalVolAdapter::new(
      interpl,
    )
    let local_process = @equity_process.GeneralizedBlackScholesProcess::with_local_volatility(
      spot,
      dividend,
      risk_free,
      adapter_black_handle(heston_vol),
      adapter_local_handle(local),
    )
    let expiry = today.add_period(@time.Period::new(1, Years))
    let maturity = adapter_day_counter().year_fraction(today, expiry)
    let spot_value = spot.get().value()
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 120.0)
    let dupire = adapter_local_vol_npv(
      process,
      maturity,
      spot_value,
      payoff,
      50,
      100,
      lower_barrier=80.0,
      illegal_local_vol_overwrite=0.2,
    )
    let actual = adapter_local_vol_npv(
      local_process,
      maturity,
      spot_value,
      payoff,
      200,
      400,
      lower_barrier=80.0,
      illegal_local_vol_overwrite=0.25,
    )
    @testkit.assert_golden(actual, dupire, atol=0.15, rtol=0.0)
  })
}
