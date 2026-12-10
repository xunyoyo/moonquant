// Ported from QuantLib v1.44 test-suite/himalayaoption.cpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mchimalayaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mchimalayaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
test "himalayaoption.cpp::testCached" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let fixing_dates : Array[@time.Date] = []
    for i in 0..<5 {
      fixing_dates.push(today.add_days(i * 90))
    }
    let strike = 101.0
    let option = HimalayaOption::new(fixing_dates, strike)
    let process = exotic_cached_process(today, [100.0, 110.0, 90.0, 105.0])
    let seed = 86421UL
    let fixed_samples = 1023
    let fixed_engine = MakeMCHimalayaEngine::new(process)
      .withSamples(fixed_samples)
      .withSeed(seed)
      .build()
    option.set_pricing_engine(fixed_engine)
    let value = @valuation.Instrument::npv(option)
    verify_exotic_percentile(fixed_engine.sample_accumulator(), fixed_samples)
    let stored_value = 5.93632056
    @testkit.assert_golden(value, stored_value, atol=1.0e-8, rtol=0.0)
    let minimum_tol = 1.0e-2
    let tolerance = @cmp.minimum(
      @valuation.Instrument::error_estimate(option) / 2.0,
      minimum_tol * value,
    )
    option.set_pricing_engine(
      MakeMCHimalayaEngine::new(process)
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
test "Himalaya pricer selects the last asset on a yield tie and exhausts assets" {
  let payoff = @instruments.PlainVanillaPayoff::new(Call, 0.0)
  let pricer = HimalayaMultiPathPricer::new(payoff, 0.9)
  let path = exotic_test_path([
    [100.0, 110.0, 200.0, 900.0],
    [50.0, 55.0, 1.0, 900.0],
  ])
  // At the tie the second asset contributes 55, then the first contributes 200.
  @testkit.assert_golden(
    pricer.call(path),
    (55.0 + 200.0) / 2.0 * 0.9,
    atol=1.0e-12,
    rtol=0.0,
  )
  let short_path = exotic_test_path([[100.0, 120.0], [50.0, 55.0]])
  assert_eq(pricer.call(short_path), 108.0)
  let failure = Ok(pricer.call(@montecarlo.MultiPath::empty())) catch {
    e => Err(e)
  }
  assert_true(failure is Err(@base.QlError::Requirement("no asset given")))
}

///|
test "Himalaya validates all fixing times and factory sampling conflicts" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [100.0, 110.0, 90.0, 105.0])
    let future = today.add_days(90)
    let cases = [
      ([today.sub_days(1), future], "seasoned options are not handled"),
      ([future, future], "fixing dates not sorted"),
      ([today.add_days(180), future], "fixing dates not sorted"),
    ]
    for (dates, message) in cases {
      let option = HimalayaOption::new(dates, 101.0)
      option.set_pricing_engine(
        MakeMCHimalayaEngine::new(process).withSamples(4).build(),
      )
      let failure = Ok(@valuation.Instrument::npv(option)) catch { e => Err(e) }
      assert_true(
        failure is Err(@base.QlError::Requirement(text)) && text == message,
      )
    }
    let conflict = Ok(
      MakeMCHimalayaEngine::new(process)
      .withSamples(4)
      .withAbsoluteTolerance(0.1),
    ) catch {
      e => Err(e)
    }
    assert_true(
      conflict
      is Err(@base.QlError::Requirement("number of samples already set")),
    )
    let reverse_conflict = Ok(
      MakeMCHimalayaEngine::new(process)
      .withAbsoluteTolerance(0.1)
      .withSamples(4),
    ) catch {
      e => Err(e)
    }
    assert_true(
      reverse_conflict
      is Err(@base.QlError::Requirement("tolerance already set")),
    )
    let option = HimalayaOption::new([today, future], 101.0)
    let missing = MakeMCHimalayaEngine::new(process).build()
    option.set_pricing_engine(missing)
    let failure = Ok(@valuation.Instrument::npv(option)) catch { e => Err(e) }
    assert_true(
      failure
      is Err(
        @base.QlError::Requirement(
          "neither tolerance nor number of samples set",
        ),
      ),
    )
  })
}

///|
test "Himalaya selected statistics and antithetic stream match direct constructor" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [100.0, 110.0, 90.0, 105.0])
    let option = HimalayaOption::new(
      [today, today.add_days(90), today.add_days(180)],
      101.0,
    )
    let engine = MakeMCHimalayaEngine::with_policies(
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
    let direct = MCHimalayaEngine::new(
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
    let default_accumulator : MCHimalayaEngineStatsType = direct.sample_accumulator()
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(default_accumulator),
      64,
    )
    let core = HimalayaOptionEngine::core(direct)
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
test "Himalaya accumulator queries preserve custom online policy state and side effects" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [100.0, 110.0, 90.0, 105.0])
    for antithetic in [false, true] {
      let counts = { factories: 0, additions: 0, }
      let engine = MakeMCHimalayaEngine::with_policies(
          process,
          @montecarlo.MultiVariate::pseudo_random(),
          () => CountingExoticStatistics::new(counts),
        )
        .withSamples(32)
        .withAntitheticVariate(enabled=antithetic)
        .withSeed(41)
        .build()
      let option = HimalayaOption::new(
        [today, today.add_days(90), today.add_days(180)],
        101.0,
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
