// Ported from QuantLib v1.44 test-suite/everestoption.cpp.
// Ported from QuantLib v1.44 test-suite/himalayaoption.cpp.
// Ported from QuantLib v1.44 test-suite/pagodaoption.cpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mceverestengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mceverestengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
fn exotic_cached_curve(
  today : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(
    Some(
      @yield.FlatForward::with_rate(
        today,
        rate,
        @daycounters.Actual360::new().to_day_counter(),
      ),
    ),
  )
  handle
}

///|
// The three cached tests use the same dividends, volatilities and correlation.
fn exotic_cached_process(
  today : @time.Date,
  spots : Array[Double],
) -> @multi.StochasticProcessArray raise @base.QlError {
  let dividends = [0.01, 0.05, 0.04, 0.03]
  let volatilities = [0.30, 0.35, 0.25, 0.20]
  let risk_free_rate = exotic_cached_curve(today, 0.05)
  let processes : Array[&@processes.StochasticProcess1D] = []
  for i in 0..<4 {
    let vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    vol.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          volatilities[i],
          @daycounters.Actual360::new().to_day_counter(),
        ),
      ),
    )
    processes.push(
      @equity.BlackScholesMertonProcess::new(
        @quotes.make_quote_handle(spots[i]),
        exotic_cached_curve(today, dividends[i]),
        risk_free_rate,
        vol,
      ),
    )
  }
  let correlation = @linear_algebra.Matrix::from_rows([
    [1.00, 0.50, 0.30, 0.10],
    [0.50, 1.00, 0.20, 0.40],
    [0.30, 0.20, 1.00, 0.60],
    [0.10, 0.40, 0.60, 1.00],
  ])
  @multi.StochasticProcessArray::new(processes, correlation)
}

///|
test "everestoption.cpp::testCached" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise_date = today.add_days(360)
    let notional = 1.0
    let guarantee = 0.0
    let option = EverestOption::new(
      notional,
      guarantee,
      @valuation.EuropeanExercise::new(exercise_date),
    )
    let process = exotic_cached_process(today, [1.0, 1.0, 1.0, 1.0])
    let seed = 86421UL
    let fixed_samples = 1023
    let minimum_tol = 1.0e-2
    let fixed_engine = MakeMCEverestEngine::new(process)
      .withStepsPerYear(1)
      .withSamples(fixed_samples)
      .withSeed(seed)
      .build()
    option.set_pricing_engine(fixed_engine)
    let value = @valuation.Instrument::npv(option)
    verify_exotic_percentile(fixed_engine.sample_accumulator(), fixed_samples)
    let stored_value = 0.75784944
    @testkit.assert_golden(value, stored_value, atol=1.0e-8, rtol=0.0)
    let tolerance = @cmp.minimum(
      @valuation.Instrument::error_estimate(option) / 2.0,
      minimum_tol * value,
    )
    option.set_pricing_engine(
      MakeMCEverestEngine::new(process)
      .withStepsPerYear(1)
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
fn exotic_test_path(
  rows : Array[Array[Double]],
) -> @montecarlo.MultiPath raise @base.QlError {
  let grid = @lattice.TimeGrid::new(1.0, rows[0].length() - 1)
  @montecarlo.MultiPath::from_paths(
    rows.map(row => {
      @montecarlo.Path::new(
        grid,
        values=@linear_algebra.QlArray::from_iter(row.iter()),
      )
    }),
  )
}

///|
test "Everest path pricer uses the worst terminal yield and guarantee" {
  let path = exotic_test_path([[100.0, 1000.0, 80.0], [50.0, 1.0, 55.0]])
  let pricer = EverestMultiPathPricer::new(100.0, 0.03, 0.95)
  @testkit.assert_golden(pricer.call(path), 78.85, atol=1.0e-12, rtol=0.0)
  let no_assets = Ok(pricer.call(@montecarlo.MultiPath::empty())) catch {
    e => Err(e)
  }
  assert_true(
    no_assets is Err(@base.QlError::Requirement("there must be some paths")),
  )
  let no_nodes = @montecarlo.MultiPath::from_paths([
    @montecarlo.Path::new(@lattice.TimeGrid::default()),
  ])
  let failure = Ok(pricer.call(no_nodes)) catch { e => Err(e) }
  assert_true(
    failure is Err(@base.QlError::Requirement("the path cannot be empty")),
  )
}

///|
test "Everest constructor and factory validate step and sampling choices" {
  let today = @time.Date::new(2026, 1, 1)
  let process = exotic_cached_process(today, [1.0, 1.0, 1.0, 1.0])
  let missing_steps = Ok(MakeMCEverestEngine::new(process).build()) catch {
    e => Err(e)
  }
  assert_true(
    missing_steps
    is Err(@base.QlError::Requirement("number of steps not given")),
  )
  let duplicate_steps = Ok(
    MakeMCEverestEngine::new(process).withSteps(1).withStepsPerYear(1).build(),
  ) catch {
    e => Err(e)
  }
  assert_true(
    duplicate_steps
    is Err(@base.QlError::Requirement("number of steps overspecified")),
  )
  let zero_steps = Ok(MakeMCEverestEngine::new(process).withSteps(0).build()) catch {
    e => Err(e)
  }
  assert_true(zero_steps is Err(@base.QlError::Requirement(_)))
  let zero_yearly_steps = Ok(
    MakeMCEverestEngine::new(process).withStepsPerYear(0).build(),
  ) catch {
    e => Err(e)
  }
  assert_true(zero_yearly_steps is Err(@base.QlError::Requirement(_)))
  let samples_after_tolerance = Ok(
    MakeMCEverestEngine::new(process).withAbsoluteTolerance(0.1).withSamples(10),
  ) catch {
    e => Err(e)
  }
  assert_true(
    samples_after_tolerance
    is Err(@base.QlError::Requirement("tolerance already set")),
  )
  let tolerance_after_samples = Ok(
    MakeMCEverestEngine::new(process).withSamples(10).withAbsoluteTolerance(0.1),
  ) catch {
    e => Err(e)
  }
  assert_true(
    tolerance_after_samples
    is Err(@base.QlError::Requirement("number of samples already set")),
  )
}

///|
test "Everest policies preserve antithetic samples, yield and accumulator state" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = today.add_days(90)
    let process = exotic_cached_process(today, [1.0, 1.0, 1.0, 1.0])
    let option = EverestOption::new(
      2.0,
      0.1,
      @valuation.EuropeanExercise::new(maturity),
    )
    let builder = MakeMCEverestEngine::new(process)
      .withSteps(1)
      .withAntitheticVariate()
      .withBrownianBridge(enabled=false)
      .withSeed(41)
    let engine = builder.withSamples(32).build()
    option.set_pricing_engine(engine)
    let value = @valuation.Instrument::npv(option)
    @testkit.assert_golden(
      option.yield(),
      value / (2.0 * @math.exp(-0.05 * 0.25)) - 1.0,
      atol=1.0e-14,
      rtol=0.0,
    )
    let accumulator : MCEverestEngineStatsType = engine.sample_accumulator()
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(accumulator), 32)
    let resumed = engine.value_with_samples(64)
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(accumulator), 64)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      64,
    )
    assert_eq(
      engine.value(engine.error_estimate(), max_samples=64, min_samples=32),
      resumed,
    )
    option.set_pricing_engine(builder.withSamples(64).build())
    assert_eq(@valuation.Instrument::npv(option), resumed)
    let custom = MakeMCEverestEngine::with_policies(
        process,
        @montecarlo.MultiVariate::pseudo_random(),
        @statistics.GeneralStatistics::new,
      )
      .withStepsPerYear(1)
      .withAntitheticVariate()
      .withSamples(64)
      .withSeed(41)
      .build()
    option.set_pricing_engine(custom)
    assert_eq(@valuation.Instrument::npv(option), resumed)
    let selected : @statistics.GeneralStatistics = custom.sample_accumulator()
    assert_eq(selected.samples(), 64)
    let core = EverestOptionEngine::core(custom)
    @valuation.AbstractPricingEngine::reset(custom)
    assert_true(core.get_results().yield is None)
    assert_true(
      @valuation.InstrumentEngineResults::instrument_results(core.get_results()).value
      is None,
    )
    option.setup_arguments(core.get_arguments())
    custom.calculate()
    assert_eq(
      @valuation.InstrumentEngineResults::instrument_results(core.get_results()).value,
      Some(resumed),
    )
  })
}

///|
test "Everest tolerance failures retain samples and Brownian bridge reports upstream failure" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [1.0, 1.0, 1.0, 1.0])
    let option = EverestOption::new(
      1.0,
      0.0,
      @valuation.EuropeanExercise::new(today.add_days(360)),
    )
    let engine = MakeMCEverestEngine::new(process)
      .withSteps(1)
      .withAbsoluteTolerance(1.0e-12)
      .withMaxSamples(1023)
      .withSeed(41)
      .build()
    option.set_pricing_engine(engine)
    let failure = Ok(@valuation.Instrument::npv(option)) catch { e => Err(e) }
    assert_true(failure is Err(@base.QlError::Requirement(_)))
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      1023,
    )
    ignore(engine.value_with_samples(1024))
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      1024,
    )
    option.set_pricing_engine(
      MakeMCEverestEngine::new(process)
      .withSteps(1)
      .withSamples(4)
      .withBrownianBridge()
      .build(),
    )
    let bridge = Ok(@valuation.Instrument::npv(option)) catch { e => Err(e) }
    assert_true(
      bridge is Err(@base.QlError::Failure("Brownian bridge not supported")),
    )
    let low_discrepancy = @montecarlo.MultiVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    let tolerance = Ok(
      MakeMCEverestEngine::with_policies(
        process,
        low_discrepancy,
        @statistics.Statistics::new,
      ).withAbsoluteTolerance(0.1),
    ) catch {
      e => Err(e)
    }
    assert_true(
      tolerance
      is Err(
        @base.QlError::Requirement(
          "chosen random generator policy does not allow an error estimate",
        ),
      ),
    )
    let low_engine = MakeMCEverestEngine::with_policies(
        process,
        low_discrepancy,
        @statistics.Statistics::new,
      )
      .withSteps(1)
      .withSamples(32)
      .build()
    option.set_pricing_engine(low_engine)
    assert_true(@valuation.Instrument::npv(option).is_finite())
    assert_true(
      @valuation.InstrumentEngineResults::instrument_results(
        EverestOptionEngine::core(low_engine).get_results(),
      ).error_estimate
      is None,
    )
  })
}

///|
struct ExoticStatisticsCounts {
  mut factories : Int32
  mut additions : Int32
}

///|
// This policy keeps constant-space online statistics and observable side effects.
struct CountingExoticStatistics {
  online : @statistics.IncrementalStatistics
  counts : ExoticStatisticsCounts
}

///|
fn CountingExoticStatistics::new(counts : ExoticStatisticsCounts) -> Self {
  counts.factories += 1
  { online: @statistics.IncrementalStatistics::new(), counts, }
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn add_sample(
  self,
  value,
  weight,
) raise {
  self.counts.additions += 1
  self.online.add(value, weight~)
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn samples(
  self,
) {
  self.online.samples()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn weight_sum(
  self,
) {
  self.online.weight_sum()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn mean(
  self,
) raise {
  self.online.mean()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn variance(
  self,
) raise {
  self.online.variance()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn standard_deviation(
  self,
) raise {
  self.online.standard_deviation()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn error_estimate(
  self,
) raise {
  self.online.error_estimate()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn skewness(
  self,
) raise {
  self.online.skewness()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn kurtosis(
  self,
) raise {
  self.online.kurtosis()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn min(
  self,
) raise @base.QlError {
  self.online.min()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn max(
  self,
) raise @base.QlError {
  self.online.max()
}

///|
impl @statistics.ConvergenceStatisticsBase for CountingExoticStatistics with fn reset(
  self,
) {
  self.online.reset()
}

///|
fn verify_exotic_percentile(
  statistics : @statistics.Statistics,
  samples : Int32,
) -> Unit raise {
  assert_eq(@statistics.ConvergenceStatisticsBase::samples(statistics), samples)
  let ordered = statistics.base_statistics().data().map(pair => pair.0)
  ordered.sort()
  // Each observation has unit weight. Use the first rank at or above 95%.
  let rank = (95 * samples + 99) / 100
  assert_eq(
    @statistics.SequenceRiskStatisticsBase::percentile(statistics, 0.95),
    ordered[rank - 1],
  )
}

///|
fn[S : @statistics.ConvergenceStatisticsBase] verify_exotic_statistics_reads(
  counts : ExoticStatisticsCounts,
  calculate~ : () -> Unit raise,
  read~ : () -> S raise,
  resume~ : (Int32) -> Double raise,
  tolerance_failure~ : () -> Unit raise,
  reset~ : () -> Unit,
  recalculate~ : () -> Unit raise,
) -> Unit raise {
  let uninitialized = Ok(read()) catch { e => Err(e) }
  assert_true(
    uninitialized
    is Err(@base.QlError::Failure("simulation has not been run yet")),
  )
  assert_eq(counts.factories, 0)
  assert_eq(counts.additions, 0)
  calculate()
  assert_eq(counts.factories, 1)
  assert_eq(counts.additions, 32)
  let original = read()
  assert_eq(original.samples(), 32)
  for _ in 0..<3 {
    let current = read()
    assert_true(physical_equal(current, original))
    assert_eq(current.weight_sum(), 32.0)
    assert_eq(current.mean(), original.mean())
    assert_eq(current.variance(), original.variance())
    assert_eq(current.standard_deviation(), original.standard_deviation())
    assert_eq(current.error_estimate(), original.error_estimate())
    assert_eq(current.skewness(), original.skewness())
    assert_eq(current.kurtosis(), original.kurtosis())
    assert_eq(current.min(), original.min())
    assert_eq(current.max(), original.max())
    assert_eq(counts.factories, 1)
    assert_eq(counts.additions, 32)
  }
  let resumed = resume(64)
  assert_eq(read().mean(), resumed)
  assert_eq(original.samples(), 64)
  assert_eq(counts.factories, 1)
  assert_eq(counts.additions, 64)
  reset()
  assert_eq(read().samples(), 64)
  assert_eq(counts.factories, 1)
  assert_eq(counts.additions, 64)
  let failure = Ok(tolerance_failure()) catch { e => Err(e) }
  assert_true(failure is Err(@base.QlError::Requirement(_)))
  let failed_accumulator = read()
  assert_eq(failed_accumulator.samples(), 1023)
  assert_eq(read().samples(), 1023)
  assert_eq(original.samples(), 64)
  assert_eq(counts.factories, 2)
  assert_eq(counts.additions, 1087)
  ignore(resume(1024))
  assert_eq(failed_accumulator.samples(), 1024)
  assert_eq(read().samples(), 1024)
  assert_eq(counts.factories, 2)
  assert_eq(counts.additions, 1088)
  recalculate()
  assert_eq(read().samples(), 32)
  assert_eq(original.samples(), 64)
  assert_eq(failed_accumulator.samples(), 1024)
  assert_eq(counts.factories, 3)
  assert_eq(counts.additions, 1120)
  calculate()
  assert_eq(read().samples(), 32)
  assert_eq(counts.factories, 3)
  assert_eq(counts.additions, 1120)
}

///|
test "Everest accumulator queries preserve custom online policy state and side effects" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = exotic_cached_process(today, [1.0, 1.0, 1.0, 1.0])
    for antithetic in [false, true] {
      let counts = { factories: 0, additions: 0, }
      let engine = MakeMCEverestEngine::with_policies(
          process,
          @montecarlo.MultiVariate::pseudo_random(),
          () => CountingExoticStatistics::new(counts),
        )
        .withSteps(1)
        .withSamples(32)
        .withAntitheticVariate(enabled=antithetic)
        .withSeed(41)
        .build()
      let option = EverestOption::new(
        1.0,
        0.0,
        @valuation.EuropeanExercise::new(today.add_days(360)),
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
