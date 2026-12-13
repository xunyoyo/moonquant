// Ported from QuantLib v1.44 test-suite/asianoptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007, 2008, 2017 StatPro Italia srl
// Copyright (C) 2009, 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis
// Copyright (C) 2014 Bernd Lewerenz
// Copyright (C) 2020, 2021 Jack Gillett
// Copyright (C) 2021 Skandinaviska Enskilda Banken AB (publ)

///|
test "asianoptions.cpp::testMCDiscreteArithmeticAveragePriceHeston" {
  @testkit.with_saved_settings(fn() raise {
    // The original uses the evaluation date to generate monthly fixings.
    // Pin the calendar so the seeded Sobol estimates are reproducible.
    let today = @time.Date::new(2026, 9, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    // Ballestra, Pacelli and Zirilli (2007), section 4.
    let process = @heston_hybrid.HestonProcess::new(
      asian_flat_rate(today, 0.05, dc),
      asian_flat_rate(today, 0.0, dc),
      @quotes.make_quote_handle(120.0),
      0.3 * 0.3,
      11.35,
      0.022,
      0.618,
      -0.5,
    )
    let dates = Array::makei(12, i => {
      let time = i.to_double() * (11.0 / 12.0 / 11.0) + 1.0 / 12.0
      today.add_days((time * 365.25).to_int())
    })
    let option = asian_discrete_option(
      Arithmetic,
      Call,
      100.0,
      dates,
      dates[11],
    )
    let policy = @montecarlo.MultiVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    let builder = @asian.MakeMCDiscreteArithmeticAPHestonEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_seed(42UL)
      .with_samples(4095)
    option.set_pricing_engine(builder.build())
    asian_assert_absolute(@valuation.Instrument::npv(option), 22.50, 5.0e-2)
    option.set_pricing_engine(
      builder.with_steps(48).with_control_variate(enabled=true).build(),
    )
    asian_assert_absolute(@valuation.Instrument::npv(option), 22.50, 3.0e-2)

    // Albrecher, Mayer and Schoutens (2008), with prices from Zeng and Kwok (2013).
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let process = @heston_hybrid.HestonProcess::new(
      asian_flat_rate(today, 0.03, dc),
      asian_flat_rate(today, 0.0, dc),
      @quotes.make_quote_handle(100.0),
      0.0175,
      1.5768,
      0.0398,
      0.5751,
      -0.5711,
    )
    let builder = @asian.MakeMCDiscreteArithmeticAPHestonEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_seed(42UL)
      .with_steps(180)
      .with_samples(8191)
    let plain_engine = builder.build()
    let control_engine = builder.with_control_variate(enabled=true).build()
    let dates = asian_monthly_fixings(today, 1, 120)
    let rows = [
      (60.0, 42.5990),
      (80.0, 29.3698),
      (100.0, 18.2360),
      (120.0, 10.0565),
      (140.0, 4.9609),
    ]
    for (strike, expected) in rows {
      let option = asian_discrete_option(
        Arithmetic,
        Call,
        strike,
        dates,
        dates[119],
      )
      option.set_pricing_engine(plain_engine)
      asian_assert_absolute(
        @valuation.Instrument::npv(option),
        expected,
        9.0e-2,
      )
      option.set_pricing_engine(control_engine)
      asian_assert_absolute(
        @valuation.Instrument::npv(option),
        expected,
        3.0e-2,
      )
    }
  })
}

///|
test "arithmetic Heston path pricer uses fixing indices and the running sum" {
  let grid = @lattice.TimeGrid::from_iter([0.0, 0.25, 0.5, 1.0].iter())
  let spot = @montecarlo.Path::new(
    grid,
    values=@linear_algebra.QlArray::from_iter(
      [100.0, 500.0, 120.0, 140.0].iter(),
    ),
  )
  let variance = @montecarlo.Path::new(grid)
  let indices = [0, 2, 3]
  let pricer = @asian.ArithmeticAPOHestonPathPricer::new(
    Call,
    90.0,
    0.9,
    indices,
    running_sum=80.0,
    past_fixings=1,
  )
  indices[1] = 1
  asian_assert_absolute(
    pricer.call(@montecarlo.MultiPath::from_paths([spot, variance])),
    18.0,
    1.0e-12,
  )
  let empty = Ok(pricer.call(@montecarlo.MultiPath::empty())) catch {
    error => Err(error)
  }
  assert_true(
    empty is Err(@base.QlError::Requirement("the path cannot be empty")),
  )
  let bad_strike = Ok(
    @asian.ArithmeticAPOHestonPathPricer::new(Put, -1.0, 0.9, indices),
  ) catch {
    error => Err(error)
  }
  assert_true(
    bad_strike
    is Err(@base.QlError::Requirement("strike less than zero not allowed")),
  )
}

///|
test "arithmetic Heston engine continues the same seeded simulation after pricing" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let process = @heston_hybrid.HestonProcess::new(
      asian_flat_rate(today, 0.05, dc),
      asian_flat_rate(today, 0.02, dc),
      @quotes.make_quote_handle(100.0),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let dates = asian_monthly_fixings(today, 1, 6)
    let option = asian_discrete_option(Arithmetic, Call, 100.0, dates, dates[5])
    let builder = @asian.MakeMCDiscreteArithmeticAPHestonEngine::new(process)
      .with_seed(42UL)
      .with_antithetic_variate()
      .with_steps_per_year(24)
    let first = builder.with_samples(32).build()
    option.set_pricing_engine(first)
    ignore(@valuation.Instrument::npv(option))
    let continued = first.value_with_samples(64)
    let samples = @statistics.ConvergenceStatisticsBase::samples(
      first.sample_accumulator(),
    )
    assert_eq(samples, 64)
    let direct = builder.with_samples(64).build()
    option.set_pricing_engine(direct)
    assert_eq(continued, @valuation.Instrument::npv(option))
    let estimate = @valuation.Instrument::error_estimate(option)
    assert_eq(estimate, direct.error_estimate())
  })
}

///|
fn asian_reference_heston(
  today : @time.Date,
  kappa~ : Double = 1.15,
  theta~ : Double = 0.0348,
  sigma~ : Double = 0.39,
  rho~ : Double = -0.64,
) -> @heston_hybrid.HestonProcess raise {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  @heston_hybrid.HestonProcess::new(
    asian_flat_rate(today, 0.05, dc),
    asian_flat_rate(today, 0.0, dc),
    @quotes.make_quote_handle(100.0),
    0.09,
    kappa,
    theta,
    sigma,
    rho,
  )
}

///|
fn asian_geometric_heston_mc(
  process : @heston_hybrid.HestonProcess,
) -> @asian.MCDiscreteGeometricAPHestonEngine[@statistics.Statistics] raise {
  @asian.MakeMCDiscreteGeometricAPHestonEngine::with_policy(
    process,
    @montecarlo.MultiVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    ),
    risk_free_rate=() => process.risk_free_rate(),
    @statistics.GenericRiskStatistics::new,
  )
  .with_samples(8191)
  .with_seed(43UL)
  .build()
}

///|
fn asian_heston_fixed_dates(
  expiry : @time.Date,
  days : Int32,
  interval : Int32,
) -> Array[@time.Date] raise {
  Array::makei(days / interval, i => expiry.add_days(-i * interval))
}

///|
fn asian_check_discrete_heston(
  today : @time.Date,
  engine : &@options.DiscreteAveragingAsianOptionEngine,
  tolerances : Array[Double],
) -> Unit raise {
  let days = [30, 91, 182, 365, 730, 1095]
  let prices = [
    10.2732, 10.9554, 11.9916, 13.6950, 16.1773, 18.0146, 2.4389, 3.7881, 5.2132,
    7.2243, 9.9948, 12.0639, 0.1012, 0.5949, 1.4444, 2.9479, 5.3531, 7.3315,
  ]
  for i, expected in prices {
    let day = days[i % 6]
    let expiry = today.add_days(day)
    let dates = asian_heston_fixed_dates(expiry, day, 7)
    let option = asian_discrete_option(
      Geometric,
      Call,
      90.0 + 10.0 * (i / 6).to_double(),
      dates,
      expiry,
    )
    option.set_pricing_engine(engine)
    asian_assert_absolute(
      @valuation.Instrument::npv(option),
      expected,
      tolerances[i],
    )
  }
}

///|
test "asianoptions.cpp::testMCDiscreteGeometricAveragePriceHeston" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    asian_check_discrete_heston(
      today,
      asian_geometric_heston_mc(asian_reference_heston(today)),
      [
        0.04, 0.02, 0.02, 0.04, 0.08, 0.20, 0.10, 0.04, 0.03, 0.02, 0.09, 0.20, 0.02,
        0.01, 0.02, 0.02, 0.07, 0.20,
      ],
    )
  })
}

///|
test "asianoptions.cpp::testAnalyticDiscreteGeometricAveragePriceHeston" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let engine = @experimental_asian.AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::new(
      asian_reference_heston(today),
    )
    asian_check_discrete_heston(today, engine, [
      0.03, 0.02, 0.02, 0.02, 0.03, 0.04, 0.08, 0.01, 0.02, 0.03, 0.03, 0.04, 0.02,
      0.01, 0.01, 0.02, 0.03, 0.04,
    ])
  })
}

///|
test "asianoptions.cpp::testDiscreteGeometricAveragePriceHestonPastFixings" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_reference_heston(today)
    let analytic = @experimental_asian.AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::new(
      process,
    )
    let mc = asian_geometric_heston_mc(process)
    let tolerances = [
      [(0.04, 0.04), (0.04, 0.04), (0.04, 0.04), (0.05, 0.04), (0.04, 0.04)],
      [(0.04, 0.04), (0.04, 0.04), (0.04, 0.04), (0.06, 0.06), (0.06, 0.05)],
      [(0.04, 0.04), (0.04, 0.04), (0.04, 0.04), (0.05, 0.04), (0.06, 0.05)],
    ]
    for strike_index, strike in [90.0, 100.0, 110.0] {
      for day_index, day in [30, 90, 180, 360, 720] {
        let expiry = today.add_days(day)
        let dates = asian_heston_fixed_dates(expiry, day, 30)
        let (one, three) = tolerances[strike_index][day_index]
        for
          (product, past, tolerance) in [
            (100.0, 1, one),
            (95.0 * 100.0 * 105.0, 3, three),
          ] {
          let option = asian_discrete_option(
            Geometric,
            Call,
            strike,
            dates,
            expiry,
            running=product,
            past~,
          )
          option.set_pricing_engine(analytic)
          let expected = @valuation.Instrument::npv(option)
          option.set_pricing_engine(mc)
          asian_assert_absolute(
            @valuation.Instrument::npv(option),
            expected,
            tolerance,
          )
        }
      }
    }
  })
}

///|
test "asianoptions.cpp::testAnalyticContinuousGeometricAveragePriceHeston" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let rows = [
      (
        asian_reference_heston(today, theta=0.348),
        [73, 548, 1095],
        [90.0, 95.0, 100.0, 105.0, 110.0],
        [
          10.6571, 6.5871, 3.4478, 1.4552, 0.4724, 16.5030, 13.7625, 11.3374, 9.2245,
          7.4122, 20.5102, 18.3060, 16.2895, 14.4531, 12.7882,
        ],
        0.01,
        0.01,
      ),
      (
        asian_reference_heston(
          today,
          kappa=2.0,
          theta=0.09,
          sigma=1.0,
          rho=-0.3,
        ),
        [73, 548, 1095],
        [90.0, 95.0, 100.0, 105.0, 110.0],
        [
          10.6425, 6.4362, 3.1578, 1.1936, 0.3609, 14.9955, 11.6707, 8.7767, 6.3818,
          4.5118, 18.1219, 15.2009, 12.5707, 10.2539, 8.2611,
        ],
        0.01,
        0.01,
      ),
      (
        asian_reference_heston(today),
        [30, 91, 182, 365, 730, 1095],
        [90.0, 100.0, 110.0],
        [
          10.1513, 10.8175, 11.8664, 13.5931, 16.0988, 17.9475, 2.0472, 3.5735, 5.0588,
          7.1132, 9.9139, 11.9959, 0.0350, 0.4869, 1.3376, 2.8569, 5.2804, 7.2682,
        ],
        0.02,
        0.01,
      ),
    ]
    for (process, days, strikes, prices, short_tolerance, tolerance) in rows {
      let engine = @experimental_asian.AnalyticContinuousGeometricAveragePriceAsianHestonEngine::new(
        process,
      )
      for i, expected in prices {
        let (day, strike) = if strikes.length() == 5 {
          (days[i / 5], strikes[i % 5])
        } else {
          (days[i % 6], strikes[i / 6])
        }
        let option = asian_continuous_option(
          Geometric,
          Call,
          strike,
          today.add_days(day),
        )
        option.set_pricing_engine(engine)
        asian_assert_absolute(
          @valuation.Instrument::npv(option),
          expected,
          if day == 30 {
            short_tolerance
          } else {
            tolerance
          },
        )
      }
    }
  })
}

///|
test "arithmetic Heston control variate cancels single-fixing sampling error" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_reference_heston(today)
    let expiry = today.add_days(180)
    let option = asian_discrete_option(
      Arithmetic,
      Call,
      100.0,
      [expiry],
      expiry,
    )
    let geometric = asian_discrete_option(
      Geometric,
      Call,
      100.0,
      [expiry],
      expiry,
    )
    geometric.set_pricing_engine(
      @experimental_asian.AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::new(
        process,
      ),
    )
    let expected = @valuation.Instrument::npv(geometric)
    let builder = @asian.MakeMCDiscreteArithmeticAPHestonEngine::new(process).with_seed(
      42UL,
    )
    let engine = builder
      .with_absolute_tolerance(1.0e-6)
      .with_max_samples(1023)
      .with_control_variate(enabled=true)
      .build()
    option.set_pricing_engine(engine)
    asian_assert_absolute(@valuation.Instrument::npv(option), expected, 1.0e-12)
    assert_true(@valuation.Instrument::error_estimate(option) <= 1.0e-6)
    let stats : @asian.MCDiscreteArithmeticAPHestonEngineStatsType = engine
      .simulation()
      .sampleAccumulator()
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(stats), 1023)
  })
}

///|
test "arithmetic Heston control uses the path Heston model" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let path_dc = @daycounters.Actual360::new().to_day_counter()
    let curve = asian_flat_rate(today, 0.05, path_dc)
    let dividends = asian_flat_rate(today, 0.0, dc)
    let process100 = @heston_hybrid.HestonProcess::new(
      asian_flat_rate(today, 0.01, dc),
      dividends,
      @quotes.make_quote_handle(100.0),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let process150 = @heston_hybrid.HestonProcess::new(
      curve,
      dividends,
      @quotes.make_quote_handle(150.0),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let expiry = today.add_days(180)
    let expected_option = asian_discrete_option(
      Geometric,
      Call,
      100.0,
      [expiry],
      expiry,
    )
    expected_option.set_pricing_engine(
      @experimental_asian.AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::new(
        process150,
      ),
    )
    let analytic = @valuation.Instrument::npv(expected_option)
    let policy = @montecarlo.MultiVariate::pseudo_random()
    let builder = @asian.MakeMCDiscreteArithmeticAPHestonEngine::with_policy(
        process100,
        policy,
        @statistics.GenericRiskStatistics::new,
        path_process=process150,
      )
      .with_seed(42UL)
      .with_samples(32)
    let reference = @asian.MakeMCDiscreteArithmeticAPHestonEngine::new(
        process150,
      )
      .with_seed(42UL)
      .with_samples(32)
    for dates in [[expiry], [today.add_days(90), expiry]] {
      let option = asian_discrete_option(Arithmetic, Call, 100.0, dates, expiry)
      for control in [false, true] {
        let direct = @asian.MCDiscreteArithmeticAPHestonEngine::with_policy(
          process100,
          false,
          32,
          @base.null(),
          @base.null(),
          42UL,
          control_variate=control,
          path_process=process150,
          policy~,
          new_statistics=@statistics.GenericRiskStatistics::new,
        )
        let built = builder.with_control_variate(enabled=control).build()
        option.set_pricing_engine(
          reference.with_control_variate(enabled=control).build(),
        )
        let expected = @valuation.Instrument::npv(option)
        if dates.length() == 1 && control {
          asian_assert_absolute(expected, analytic, 1.0e-12)
        }
        for engine in [direct, built] {
          option.set_pricing_engine(engine)
          asian_assert_absolute(
            @valuation.Instrument::npv(option),
            expected,
            1.0e-12,
          )
          guard @valuation.Instrument::result(option, "TimeGridMandatoryTimes")
            is @valuation.Vector(times) else {
            fail("expected mandatory fixing times")
          }
          assert_eq(
            times,
            dates.map(date => @time.days_between(today, date) / 360.0),
          )
        }
      }
    }
  })
}

///|
test "arithmetic Asian Heston constructors simulate Bates jumps" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let expiry = today.add_days(180)
    let dc = @daycounters.Actual360::new().to_day_counter()
    let curve = asian_flat_rate(today, 0.05, dc)
    let bates = @heston_hybrid.BatesProcess::new(
      curve,
      asian_flat_rate(today, 0.0, dc),
      @quotes.make_quote_handle(100.0),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
      3.0,
      -0.2,
      0.3,
    )
    let samples = 32
    let seed = 42UL
    let policy = @montecarlo.MultiVariate::pseudo_random()
    let grid = @lattice.TimeGrid::from_iter([0.5].iter())
    let generator = @montecarlo.MultiPathGenerator::new(
      bates,
      grid,
      policy.make_sequence_generator(
        @processes.StochasticProcess::factors(bates),
        seed,
      ),
    )
    let discount = curve.get().discount(expiry)
    let mut total = 0.0
    for _ in 0..<samples {
      let spot = generator.next().value.at(0).at(1)
      total += discount * @cmp.maximum(spot - 100.0, 0.0)
    }
    let expected = total / samples.to_double()
    let option = asian_discrete_option(
      Arithmetic,
      Call,
      100.0,
      [expiry],
      expiry,
    )
    let heston = @asian.MCDiscreteArithmeticAPHestonEngine::new(
      bates.heston,
      false,
      samples,
      @base.null(),
      @base.null(),
      seed,
    )
    option.set_pricing_engine(heston)
    assert_true((@valuation.Instrument::npv(option) - expected).abs() > 1.0e-6)

    let engines = [
      @asian.MCDiscreteArithmeticAPHestonEngine::new(
        bates,
        false,
        samples,
        @base.null(),
        @base.null(),
        seed,
      ),
      @asian.MCDiscreteArithmeticAPHestonEngine::with_policy(
        bates.heston,
        false,
        samples,
        @base.null(),
        @base.null(),
        seed,
        path_process=bates,
        policy~,
        new_statistics=@statistics.GenericRiskStatistics::new,
      ),
      @asian.MakeMCDiscreteArithmeticAPHestonEngine::new(bates)
      .with_samples(samples)
      .with_seed(seed)
      .build(),
      @asian.MakeMCDiscreteArithmeticAPHestonEngine::with_policy(
        bates.heston,
        policy,
        @statistics.GenericRiskStatistics::new,
        path_process=bates,
      )
      .with_samples(samples)
      .with_seed(seed)
      .build(),
    ]
    for engine in engines {
      option.set_pricing_engine(engine)
      asian_assert_absolute(
        @valuation.Instrument::npv(option),
        expected,
        1.0e-12,
      )
    }
  })
}
