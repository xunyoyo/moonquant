// Ported from QuantLib v1.44 test-suite/pagodaoption.cpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mcpagodaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mcpagodaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
test "pagodaoption.cpp::testCached" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let fixing_dates : Array[@time.Date] = []
    for i in 1..<5 {
      fixing_dates.push(today.add_days(i * 90))
    }
    let roof = 0.20
    let fraction = 0.62
    let option = PagodaOption::new(fixing_dates, roof, fraction)
    let process = exotic_cached_process(today, [0.15, 0.20, 0.35, 0.30])
    let seed = 86421UL
    let fixed_samples = 1023
    let fixed_engine = MakeMCPagodaEngine::new(process)
      .withSamples(fixed_samples)
      .withSeed(seed)
      .build()
    option.set_pricing_engine(fixed_engine)
    let value = @valuation.Instrument::npv(option)
    verify_exotic_percentile(fixed_engine.sample_accumulator(), fixed_samples)
    let stored_value = 0.01221094
    @testkit.assert_golden(value, stored_value, atol=1.0e-8, rtol=0.0)
    let minimum_tol = 1.0e-2
    let tolerance = @cmp.minimum(
      @valuation.Instrument::error_estimate(option) / 2.0,
      minimum_tol * value,
    )
    option.set_pricing_engine(
      MakeMCPagodaEngine::new(process)
      .withAbsoluteTolerance(tolerance)
      .withSeed(seed)
      .build(),
    )
    ignore(@valuation.Instrument::npv(option))
    let accuracy = @valuation.Instrument::error_estimate(option)
    assert_true(accuracy <= tolerance)
    ignore(fixed_engine.value_with_samples(1024))
    verify_exotic_percentile(fixed_engine.sample_accumulator(), 1024)
  })
}

///|
test "Pagoda pricer sums weighted simple returns then applies roof and floor" {
  let path = exotic_test_path([[0.2, 0.22, 0.242], [0.4, 0.36, 0.396]])
  let average_performance = (0.2 * 0.1 + 0.4 * -0.1 + 0.2 * 0.1 + 0.4 * 0.1) /
    2.0
  @testkit.assert_golden(
    PagodaMultiPathPricer::new(0.20, 0.62, 0.95).call(path),
    0.95 * 0.62 * average_performance,
    atol=1.0e-15,
    rtol=0.0,
  )
  assert_eq(
    PagodaMultiPathPricer::new(0.01, 0.62, 0.95).call(path),
    0.95 * 0.62 * 0.01,
  )
  let falling = exotic_test_path([[0.2, 0.1], [0.4, 0.2]])
  assert_eq(PagodaMultiPathPricer::new(0.2, 0.62, 0.95).call(falling), 0.0)
}

///|
test "Pagoda validates fixing times and factory sampling conflicts" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [0.15, 0.20, 0.35, 0.30])
    let future = today.add_days(90)
    let cases = [
      ([today.sub_days(1), future], "seasoned options are not handled"),
      ([future, future], "fixing dates not sorted"),
      ([today.add_days(180), future], "fixing dates not sorted"),
    ]
    for (dates, message) in cases {
      let option = PagodaOption::new(dates, 0.2, 0.62)
      option.set_pricing_engine(
        MakeMCPagodaEngine::new(process).withSamples(4).build(),
      )
      let failure = Ok(@valuation.Instrument::npv(option)) catch { e => Err(e) }
      assert_true(
        failure is Err(@base.QlError::Requirement(text)) && text == message,
      )
    }
    let conflict = Ok(
      MakeMCPagodaEngine::new(process).withSamples(4).withAbsoluteTolerance(0.1),
    ) catch {
      e => Err(e)
    }
    assert_true(
      conflict
      is Err(@base.QlError::Requirement("number of samples already set")),
    )
    let reverse_conflict = Ok(
      MakeMCPagodaEngine::new(process).withAbsoluteTolerance(0.1).withSamples(4),
    ) catch {
      e => Err(e)
    }
    assert_true(
      reverse_conflict
      is Err(@base.QlError::Requirement("tolerance already set")),
    )
  })
}

///|
test "Pagoda selected statistics and antithetic stream match direct constructor" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [0.15, 0.20, 0.35, 0.30])
    let option = PagodaOption::new(
      [today.add_days(90), today.add_days(180)],
      0.2,
      0.62,
    )
    let engine = MakeMCPagodaEngine::with_policies(
        process,
        @montecarlo.MultiVariate::pseudo_random(),
        @statistics.GeneralStatistics::new,
      )
      .withAntitheticVariate()
      .withBrownianBridge(enabled=false)
      .withMaxSamples(128)
      .withSamples(32)
      .withSeed(41)
      .build()
    option.set_pricing_engine(engine)
    ignore(@valuation.Instrument::npv(option))
    let accumulator : @statistics.GeneralStatistics = engine.sample_accumulator()
    assert_eq(accumulator.samples(), 32)
    let resumed = engine.value_with_samples(64)
    assert_eq(accumulator.samples(), 64)
    assert_eq(engine.sample_accumulator().samples(), 64)
    assert_eq(
      engine.value(engine.error_estimate(), max_samples=64, min_samples=32),
      resumed,
    )
    let direct = MCPagodaEngine::new(
      process,
      false,
      true,
      64,
      @base.null(),
      @base.null(),
      41,
    )
    option.set_pricing_engine(direct)
    assert_eq(@valuation.Instrument::npv(option), resumed)
    let default_accumulator : MCPagodaEngineStatsType = direct.sample_accumulator()
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(default_accumulator),
      64,
    )
    let core = PagodaOptionEngine::core(direct)
    @valuation.AbstractPricingEngine::reset(direct)
    assert_true(
      @valuation.InstrumentEngineResults::instrument_results(core.get_results()).value
      is None,
    )
    option.setup_arguments(core.get_arguments())
    direct.calculate()
    assert_eq(
      @valuation.InstrumentEngineResults::instrument_results(core.get_results()).value,
      Some(resumed),
    )
  })
}

///|
test "Pagoda accumulator queries preserve custom online policy state and side effects" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [0.15, 0.20, 0.35, 0.30])
    for antithetic in [false, true] {
      let counts = { factories: 0, additions: 0, }
      let engine = MakeMCPagodaEngine::with_policies(
          process,
          @montecarlo.MultiVariate::pseudo_random(),
          () => CountingExoticStatistics::new(counts),
        )
        .withSamples(32)
        .withAntitheticVariate(enabled=antithetic)
        .withSeed(41)
        .build()
      let option = PagodaOption::new(
        [today.add_days(90), today.add_days(180)],
        0.2,
        0.62,
      )
      option.set_pricing_engine(engine)
      verify_exotic_statistics_reads(
        counts,
        calculate=() => ignore(@valuation.Instrument::npv(option)),
        read=() => engine.sample_accumulator(),
        resume=samples => engine.value_with_samples(samples),
        tolerance_failure=() => engine.calculate_mc(1.0e-12, @base.null(), 1023),
        reset=() => @valuation.AbstractPricingEngine::reset(engine),
        recalculate=() => @valuation.Instrument::recalculate(option),
      )
    }
  })
}
