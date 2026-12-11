///|
priv suberror LongstaffPathEngineError {
  MissingFixing
}

///|
struct TestLongstaffPathEngine {
  state : @mcbasket.MCLongstaffSchwartzPathEngineBase
}

///|
test "Longstaff-Schwartz engine propagates custom time-grid errors" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let process = path_basket_test_process(today)
    let state = @mcbasket.MCLongstaffSchwartzPathEngineBase::new(
      process,
      1,
      @base.null(),
      false,
      false,
      false,
      1,
      @base.null(),
      @base.null(),
      11,
      calibration_samples=1,
      lsm_path_pricer=(_, _, _) => raise LongstaffPathEngineError::MissingFixing,
      make_time_grid=(_, _, _, _) => {
        raise LongstaffPathEngineError::MissingFixing
      },
    )
    let engine : TestLongstaffPathEngine = { state, }

    let grid_result : Result[@lattice.TimeGrid, Error] = Ok(state.time_grid()) catch {
      error => Err(error)
    }
    let generator_result : Result[
      @montecarlo.McPathSource[@montecarlo.MultiPath],
      Error,
    ] = Ok(state.path_generator()) catch { error => Err(error) }
    let lsm_engine : &@mcbasket.MCLongstaffSchwartzPathEngine = engine
    let calibration_result : Result[Unit, Error] = Ok(
      lsm_engine.calculate_lsm(),
    ) catch {
      error => Err(error)
    }
    let simulation_result : Result[Unit, Error] = Ok(
      state.calculate_mc(@base.null(), 1, @base.null()),
    ) catch {
      error => Err(error)
    }
    assert_true(grid_result is Err(LongstaffPathEngineError::MissingFixing))
    assert_true(
      generator_result is Err(LongstaffPathEngineError::MissingFixing),
    )
    assert_true(
      calibration_result is Err(LongstaffPathEngineError::MissingFixing),
    )
    assert_true(
      simulation_result is Err(LongstaffPathEngineError::MissingFixing),
    )
  })
}

///|
impl @observe.Observable for TestLongstaffPathEngine with fn node(self) {
  @observe.Observable::node(self.state.core)
}

///|
impl @valuation.AbstractPricingEngine for TestLongstaffPathEngine with fn reset(
  self,
) {
  self.state.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for TestLongstaffPathEngine with fn calculate(
  self,
) raise {
  let engine : &@mcbasket.MCLongstaffSchwartzPathEngine = self
  engine.calculate_lsm()
}

///|
impl @mcbasket.PathMultiAssetOptionEngine for TestLongstaffPathEngine with fn core(
  self,
) {
  self.state.core
}

///|
impl @mcbasket.MCLongstaffSchwartzPathEngine for TestLongstaffPathEngine with fn base(
  self,
) {
  self.state
}

///|
struct CalibrationProbePricer {
  base : @mcbasket.LongstaffSchwartzMultiPathPricer
  sample_count : () -> Int32 raise
  value_with_samples : () -> Double raise
  error_estimate : () -> Double raise
  observed_samples : Ref[Int32]
  observed_value : Ref[Double]
  observed_error : Ref[Double]
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for CalibrationProbePricer with fn multi_path_pricer_base(
  self,
) {
  self.base
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for CalibrationProbePricer with fn calibrate(
  self,
) raise {
  self.observed_samples.val = (self.sample_count)()
  self.observed_value.val = (self.value_with_samples)()
  self.observed_error.val = (self.error_estimate)()
  self.base.calibrate()
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for CalibrationProbePricer with fn call(
  self,
  path,
) raise {
  self.base.call(path)
}

///|
test "Longstaff-Schwartz calibrates and retains the pricing samples" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : TestPathPayoff = {
      evaluate: (_, _, payments, _, _) => payments[0] = 7.0,
    }
    let option : TestPathOption = {
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [today.add_days(365)],
      payoff,
      expires_early: false,
    }
    let grid_calls = Ref(0)
    let process = path_basket_test_process(today)
    let engine_state : Ref[@mcbasket.MCLongstaffSchwartzPathEngineBase?] = Ref(
      None,
    )
    let calibration_samples_seen = Ref(0)
    let calibration_value_seen = Ref(0.0)
    let calibration_error_seen = Ref(0.0)
    let factory_samples_seen = Ref(0)
    let factory_value_seen = Ref(0.0)
    let pricing_pricer_factory_calls = Ref(0)
    let price_adjustment = Ref(0.0)
    let control_samples_seen = Ref(0)
    let control_value_seen = Ref(0.0)
    let control_error_seen = Ref(0.0)
    let state = @mcbasket.MCLongstaffSchwartzPathEngineBase::new(
      process,
      2,
      @base.null(),
      false,
      false,
      false,
      8,
      @base.null(),
      @base.null(),
      41,
      calibration_samples=4,
      lsm_path_pricer=(core, _, grid) => {
        let arguments = core.get_arguments()
        guard arguments.payoff is Some(payoff) else {
          @base.ql_fail("no payoff given")
        }
        let pricer = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
          payoff,
          [grid.size() - 1],
          [],
          @linear_algebra.QlArray::new(1, fill=1.0),
          0,
          Monomial,
        )
        let probe : CalibrationProbePricer = {
          base: pricer,
          sample_count: () => {
            guard engine_state.val is Some(engine) else {
              @base.ql_fail("engine not initialized")
            }
            @statistics.ConvergenceStatisticsBase::samples(
              engine.sample_accumulator(),
            )
          },
          value_with_samples: () => {
            guard engine_state.val is Some(engine) else {
              @base.ql_fail("engine not initialized")
            }
            engine.value_with_samples(4)
          },
          error_estimate: () => {
            guard engine_state.val is Some(engine) else {
              @base.ql_fail("engine not initialized")
            }
            engine.error_estimate()
          },
          observed_samples: calibration_samples_seen,
          observed_value: calibration_value_seen,
          observed_error: calibration_error_seen,
        }
        probe
      },
      make_time_grid=(process, dates, steps, steps_per_year) => {
        grid_calls.val += 1
        let times = dates.map(date => process.time(date))
        let count = if @base.is_null(steps) {
          (steps_per_year.to_double() * times[times.length() - 1]).to_int()
        } else {
          steps
        }
        @lattice.TimeGrid::from_iter_with_steps(times.iter(), count)
      },
      path_pricer=pricer => {
        pricing_pricer_factory_calls.val += 1
        guard pricer is Some(pricer) else {
          @base.ql_fail("path pricer unknown")
        }
        guard engine_state.val is Some(engine) else {
          @base.ql_fail("engine not initialized")
        }
        if pricing_pricer_factory_calls.val == 1 {
          factory_samples_seen.val = @statistics.ConvergenceStatisticsBase::samples(
            engine.sample_accumulator(),
          )
          factory_value_seen.val = engine.value_with_samples(4)
        }
        let adjustment = price_adjustment.val
        path => pricer.call(path) + adjustment
      },
      control_variate_enabled=() => true,
      control_value=() => {
        guard engine_state.val is Some(engine) else {
          @base.ql_fail("engine not initialized")
        }
        control_samples_seen.val = @statistics.ConvergenceStatisticsBase::samples(
          engine.sample_accumulator(),
        )
        control_value_seen.val = engine.value_with_samples(
          control_samples_seen.val,
        )
        control_error_seen.val = engine.error_estimate()
        0.0
      },
      control_path_pricer=() => _path => 0.0,
      control_path_source=() => {
        let control_grid = @lattice.TimeGrid::new(1.0, 2)
        let generator = @montecarlo.MultiPathGenerator::new(
          process,
          control_grid,
          @montecarlo.MultiVariate::pseudo_random().make_sequence_generator(
            2, 73,
          ),
          brownian_bridge=false,
        )
        @montecarlo.McPathSource::from_multi_path_generator(generator)
      },
      new_statistics=() => @statistics.Statistics::new(),
    )
    engine_state.val = Some(state)
    let engine : TestLongstaffPathEngine = { state, }
    @mcbasket.set_path_multi_asset_option_engine(option, engine)
    assert_eq(@valuation.Instrument::npv(option), 7.0)
    assert_eq(pricing_pricer_factory_calls.val, 1)
    assert_eq(calibration_samples_seen.val, 4)
    assert_eq(calibration_value_seen.val, 0.0)
    assert_eq(factory_samples_seen.val, 4)
    assert_eq(factory_value_seen.val, 0.0)
    assert_eq(control_samples_seen.val, 4)
    assert_eq(control_value_seen.val, 0.0)
    assert_true(control_error_seen.val >= 0.0)
    assert_true(grid_calls.val >= 3)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(state.sample_accumulator()),
      8,
    )
    assert_eq(
      @statistics.ConvergenceStatisticsBase::min(state.sample_accumulator()),
      7.0,
    )
    assert_eq(
      @statistics.ConvergenceStatisticsBase::max(state.sample_accumulator()),
      7.0,
    )
    assert_eq(
      @statistics.SequenceRiskStatisticsBase::percentile(
        state.sample_accumulator(),
        0.5,
      ),
      7.0,
    )
    let returned_statistics = state.sample_accumulator()
    returned_statistics.add(99.0)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(returned_statistics),
      9,
    )
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(state.sample_accumulator()),
      8,
    )
    assert_eq(
      @statistics.ConvergenceStatisticsBase::max(state.sample_accumulator()),
      7.0,
    )
    assert_eq(state.value_with_samples(16), 7.0)
    let _ = state.path_pricer()
    assert_eq(pricing_pricer_factory_calls.val, 2)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(state.sample_accumulator()),
      16,
    )
    price_adjustment.val = 2.0
    state.calculate_mc(@base.null(), 8, @base.null())
    assert_eq(pricing_pricer_factory_calls.val, 3)
    assert_eq(state.value_with_samples(8), 9.0)
  })
}
