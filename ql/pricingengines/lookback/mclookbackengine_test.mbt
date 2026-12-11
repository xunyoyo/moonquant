// Ported from QuantLib v1.44 test-suite/lookbackoptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2006 Warren Chou

///|
test "lookbackoptions.cpp::testMonteCarloLookback" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = LookbackTestMarket::new(today)
    let process = market.process(100.0, 0.0, 0.06, 0.10)
    let exercise = @valuation.EuropeanExercise::new(
      lookback_test_date(today, 1.0),
    )
    let partial_date = lookback_test_date(today, 0.25)
    let tolerance = 0.1
    let builder = @lookback.MakeMCLookbackEngine::new(process)
      .withSteps(2000)
      .withAntitheticVariate()
      .withSeed(1UL)
      .withAbsoluteTolerance(tolerance)
    let types : Array[@valuation.OptionType] = [Call, Put]
    for kind in types {
      let payoff = @instruments.PlainVanillaPayoff::new(kind, 90.0)
      let floating_payoff = @instruments.FloatingTypePayoff::new(kind)

      let partial_fixed = @options.ContinuousPartialFixedLookbackOption::new(
        partial_date, payoff, exercise,
      )
      partial_fixed.set_pricing_engine(
        @lookback.AnalyticContinuousPartialFixedLookbackEngine::new(process),
      )
      let analytical = @valuation.Instrument::npv(partial_fixed)
      let engine : @lookback.MCLookbackEngine[
        @options.ContinuousPartialFixedLookbackOptionArguments,
        @statistics.Statistics,
      ] = builder.build()
      partial_fixed.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(partial_fixed),
        analytical,
        atol=tolerance,
        rtol=0.0,
      )

      let fixed = @options.ContinuousFixedLookbackOption::new(
        100.0, payoff, exercise,
      )
      fixed.set_pricing_engine(
        @lookback.AnalyticContinuousFixedLookbackEngine::new(process),
      )
      let analytical = @valuation.Instrument::npv(fixed)
      let engine : @lookback.MCLookbackEngine[
        @options.ContinuousFixedLookbackOptionArguments,
        @statistics.Statistics,
      ] = builder.build()
      fixed.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(fixed),
        analytical,
        atol=tolerance,
        rtol=0.0,
      )

      let partial_floating = @options.ContinuousPartialFloatingLookbackOption::new(
        100.0, 1.0, partial_date, floating_payoff, exercise,
      )
      partial_floating.set_pricing_engine(
        @lookback.AnalyticContinuousPartialFloatingLookbackEngine::new(process),
      )
      let analytical = @valuation.Instrument::npv(partial_floating)
      let engine : @lookback.MCLookbackEngine[
        @options.ContinuousPartialFloatingLookbackOptionArguments,
        @statistics.Statistics,
      ] = builder.build()
      partial_floating.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(partial_floating),
        analytical,
        atol=tolerance,
        rtol=0.0,
      )

      let floating = @options.ContinuousFloatingLookbackOption::new(
        100.0, floating_payoff, exercise,
      )
      floating.set_pricing_engine(
        @lookback.AnalyticContinuousFloatingLookbackEngine::new(process),
      )
      let analytical = @valuation.Instrument::npv(floating)
      let engine : @lookback.MCLookbackEngine[
        @options.ContinuousFloatingLookbackOptionArguments,
        @statistics.Statistics,
      ] = builder.build()
      floating.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(floating),
        analytical,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "seeded lookback simulation resumes and rebuilds" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = LookbackTestMarket::new(today)
    let process = market.process(100.0, 0.0, 0.06, 0.10)
    let option = @options.ContinuousFixedLookbackOption::new(
      100.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 90.0),
      @valuation.EuropeanExercise::new(lookback_test_date(today, 0.5)),
    )
    let builder = @lookback.MakeMCLookbackEngine::new(process)
      .withStepsPerYear(17)
      .withBrownianBridge()
      .withAntitheticVariate()
      .withSeed(42UL)
    let engine : @lookback.MCLookbackEngine[
      @options.ContinuousFixedLookbackOptionArguments,
      @statistics.Statistics,
    ] = builder.withSamples(32).build()
    option.set_pricing_engine(engine)
    let original = @valuation.Instrument::npv(option)
    assert_true(original > 0.0)
    assert_true(@valuation.Instrument::error_estimate(option) > 0.0)
    assert_eq(engine.time_grid().size() - 1, 8)
    let statistics = engine.sample_accumulator()
    assert_eq(statistics.samples(), 32)
    assert_eq(statistics.weight_sum(), 32.0)
    assert_eq(statistics.mean(), original)
    assert_eq(statistics.error_estimate(), engine.error_estimate())
    assert_eq(engine.value_with_samples(32), original)
    let continued = engine.value_with_samples(64)
    assert_eq(engine.sample_accumulator().samples(), 64)
    let direct : @lookback.MCLookbackEngine[
      @options.ContinuousFixedLookbackOptionArguments,
      @statistics.Statistics,
    ] = builder.withSamples(64).build()
    option.set_pricing_engine(direct)
    assert_eq(@valuation.Instrument::npv(option), continued)
    assert_eq(engine.error_estimate(), direct.error_estimate())
    market.spot.set_value(105.0)
    assert_true(@valuation.Instrument::npv(option) > continued)
    assert_eq(direct.sample_accumulator().samples(), 64)
  })
}

///|
type FixedMCLookback = @lookback.MCLookbackEngine[
  @options.ContinuousFixedLookbackOptionArguments,
  @statistics.Statistics,
]

///|
test "fixed lookback NPV dispatches the supplied path pricer" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = LookbackTestMarket::new(today).process(100.0, 0.0, 0.06, 0.10)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    let option = @options.ContinuousFixedLookbackOption::new(
      100.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 90.0),
      exercise,
    )
    let engine : FixedMCLookback = @lookback.MCLookbackEngine::new(
      process,
      8,
      @base.null(),
      false,
      false,
      32,
      @base.null(),
      @base.null(),
      1UL,
      path_pricer=(arguments, grid) => {
        assert_true(arguments.payoff is Some(_))
        assert_eq(grid.size(), 9)
        @montecarlo.PathPricer::new(path => {
          assert_eq(path.length(), grid.size())
          7.0
        })
      },
    )
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 7.0)
    assert_eq(engine.sample_accumulator().samples(), 32)
    let source = engine.path_generator()
    assert_eq(engine.path_pricer().call((source.next)().value), 7.0)
    assert_eq(engine.value_with_samples(64), 7.0)
    assert_eq(engine.sample_accumulator().samples(), 64)
  })
}

///|
test "fixed lookback uses the supplied grid with default path hooks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = LookbackTestMarket::new(today).process(100.0, 0.0, 0.06, 0.10)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    let option = @options.ContinuousFixedLookbackOption::new(
      100.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 90.0),
      exercise,
    )
    let make_grid_calls = Ref(0)
    let engine : FixedMCLookback = @lookback.MCLookbackEngine::new(
      process,
      8,
      @base.null(),
      false,
      true,
      32,
      @base.null(),
      @base.null(),
      1UL,
      time_grid=arguments => {
        assert_true(arguments.exercise is Some(_))
        make_grid_calls.val += 1
        @lattice.TimeGrid::new(1.0, 3)
      },
    )
    option.set_pricing_engine(engine)
    let actual = @valuation.Instrument::npv(option)
    assert_true(make_grid_calls.val > 0)
    assert_eq(engine.time_grid().size(), 4)
    let source = engine.path_generator()
    assert_eq((source.next)().value.time_grid().size(), 4)
    let expected : FixedMCLookback = @lookback.MakeMCLookbackEngine::new(
        process,
      )
      .withSteps(3)
      .withAntitheticVariate()
      .withSeed(1UL)
      .withSamples(32)
      .build()
    option.set_pricing_engine(expected)
    assert_eq(actual, @valuation.Instrument::npv(option))
  })
}

///|
test "fixed lookback uses a supplied path source with default pricing" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = LookbackTestMarket::new(today).process(100.0, 0.0, 0.06, 0.10)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    let option = @options.ContinuousFixedLookbackOption::new(
      100.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 90.0),
      exercise,
    )
    let primary_calls = Ref(0)
    let antithetic_calls = Ref(0)
    let engine : FixedMCLookback = @lookback.MCLookbackEngine::new(
      process,
      8,
      @base.null(),
      false,
      true,
      32,
      @base.null(),
      @base.null(),
      1UL,
      path_generator=grid => {
        assert_eq(grid.size(), 9)
        let primary = @montecarlo.Path::new(grid)
        primary.set_back(107.0)
        let antithetic = @montecarlo.Path::new(grid)
        antithetic.set_back(111.0)
        @montecarlo.McPathSource::new(
          next=() => {
            primary_calls.val += 1
            @randomnumbers.Sample::new(primary, 1.0)
          },
          antithetic=() => {
            antithetic_calls.val += 1
            @randomnumbers.Sample::new(antithetic, 1.0)
          },
        )
      },
    )
    option.set_pricing_engine(engine)
    let expected = 19.0 * @core_math.exp(-0.06)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected,
      atol=1.0e-12,
      rtol=0.0,
    )
    assert_eq(primary_calls.val, 32)
    assert_eq(antithetic_calls.val, 32)
    let source = engine.path_generator()
    assert_eq((source.next)().value.back(), 107.0)
  })
}

///|
test "lookback forwards the chosen grid to both supplied path callbacks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = LookbackTestMarket::new(today).process(100.0, 0.0, 0.06, 0.10)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    let option = @options.ContinuousFixedLookbackOption::new(
      100.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 90.0),
      exercise,
    )
    let selected_grid = @lattice.TimeGrid::from_iter([0.0, 0.125, 0.75].iter())
    let engine : FixedMCLookback = @lookback.MCLookbackEngine::with_policy(
      process,
      8,
      @base.null(),
      false,
      false,
      32,
      @base.null(),
      @base.null(),
      1UL,
      policy=@montecarlo.SingleVariate::pseudo_random(),
      new_statistics=@statistics.GenericRiskStatistics::new,
      time_grid=_ => selected_grid,
      path_generator=grid => {
        assert_eq(grid[1], 0.125)
        let path = @montecarlo.Path::new(grid)
        path.set_back(107.0)
        let next : () -> @randomnumbers.Sample[@montecarlo.Path] raise = () => {
          @randomnumbers.Sample::new(path, 1.0)
        }
        @montecarlo.McPathSource::new(next~, antithetic=next)
      },
      path_pricer=(_, grid) => {
        assert_eq(grid[1], 0.125)
        @montecarlo.PathPricer::new(path => {
          assert_eq(path.time_grid().back(), 0.75)
          path.back() - 100.0
        })
      },
    )
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 7.0)
    engine.calculate_simulation(@base.null(), 16, @base.null())
    let view = engine.sample_accumulator()
    assert_eq(view.samples(), 16)
    assert_eq(view.mean(), 7.0)
  })
}

///|
test "lookback builder enforces sampling and RNG policy requirements" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = LookbackTestMarket::new(today).process(100.0, 0.0, 0.06, 0.10)
    let pseudo_random = @lookback.MakeMCLookbackEngine::new(process)
    let build = fn() -> @lookback.MCLookbackEngine[
      @options.ContinuousFixedLookbackOptionArguments,
      @statistics.Statistics,
    ] raise @base.QlError {
      pseudo_random.build()
    }
    assert_true(
      (Ok(build()) catch { error => Err(error) })
      is Err(@base.QlError::Requirement("number of steps not given")),
    )
    ignore(pseudo_random.withSteps(4).withStepsPerYear(4).withSamples(32))
    assert_true(
      (Ok(build()) catch { error => Err(error) })
      is Err(@base.QlError::Requirement("number of steps overspecified")),
    )
    assert_true(
      (Ok(pseudo_random.withAbsoluteTolerance(0.1)) catch {
        error => Err(error)
      })
      is Err(@base.QlError::Requirement("number of samples already set")),
    )
    let low_discrepancy = @lookback.MakeMCLookbackEngine::with_policy(
      process,
      @montecarlo.SingleVariate::from_low_discrepancy(
        @randomnumbers.low_discrepancy(),
      ),
      @statistics.GeneralStatistics::new,
    ).withSteps(4)
    assert_true(
      (Ok(low_discrepancy.withAbsoluteTolerance(0.1)) catch {
        error => Err(error)
      })
      is Err(
        @base.QlError::Requirement(
          "chosen random generator policy does not allow an error estimate",
        ),
      ),
    )
    let engine : @lookback.MCLookbackEngine[
      @options.ContinuousFixedLookbackOptionArguments,
      @statistics.GeneralStatistics,
    ] = low_discrepancy.withSamples(32).withMaxSamples(64).withSeed(1UL).build()
    let option = @options.ContinuousFixedLookbackOption::new(
      100.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 90.0),
      @valuation.EuropeanExercise::new(lookback_test_date(today, 1.0)),
    )
    option.set_pricing_engine(engine)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
    assert_eq(engine.core.get_results().instrument_results.error_estimate, None)
  })
}
