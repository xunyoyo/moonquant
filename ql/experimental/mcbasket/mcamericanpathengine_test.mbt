///|
fn american_path_test_process(
  today : @time.Date,
  spot : Double,
  rate : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(Some(@yield.FlatForward::with_rate(today, rate, counter)))
  let dividends : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividends.link_to(Some(@yield.FlatForward::with_rate(today, 0.0, counter)))
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  volatility.link_to(
    Some(
      @equityfx.BlackConstantVol::new(
        today,
        @time.Calendar::new(),
        0.2,
        counter,
      ),
    ),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(spot),
    dividends,
    risk_free,
    volatility,
  )
}

///|
fn american_path_test_array(
  today : @time.Date,
) -> @multi.StochasticProcessArray raise @base.QlError {
  @multi.StochasticProcessArray::new(
    [
      american_path_test_process(today, 100.0, 0.03),
      american_path_test_process(today, 90.0, 0.06),
    ],
    @linear_algebra.Matrix::from_rows([[1.0, 0.25], [0.25, 1.0]]),
  )
}

///|
test "American path engine calibrates and prices from the same seeded stream" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoffs : Array[Double] = []
    let payoff : TestPathPayoff = {
      evaluate: (path, _, payments, _, _) => {
        let value = path[(0, 0)] + path[(1, 0)]
        payoffs.push(value)
        payments[0] = value
      },
    }
    let option : TestPathOption = {
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [expiry],
      payoff,
      expires_early: false,
    }
    let process = american_path_test_array(today)
    let builder = @mcbasket.MakeMCAmericanPathEngine::new(process)
      .withSteps(3)
      .withCalibrationSamples(4)
      .withSeed(41)
      .withAntitheticVariate()
    let engine = builder.withSamples(8).build()
    @mcbasket.set_path_multi_asset_option_engine(option, engine)
    let price = @valuation.Instrument::npv(option)
    assert_eq(payoffs.length(), 24)
    assert_eq(payoffs[0:8].to_owned(), payoffs[8:16].to_owned())
    let statistics = engine.sample_accumulator()
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(statistics), 8)
    assert_eq(@statistics.ConvergenceStatisticsBase::mean(statistics), price)
    let first = @equity.as_generalized_black_scholes_process(process.process(0)).unwrap()
    let discount = first.risk_free_rate().get().discount(expiry)
    let pricing_samples = statistics.base_statistics().data()
    for i, sample in pricing_samples {
      let regular = payoffs[8 + 2 * i] * discount
      let antithetic = payoffs[9 + 2 * i] * discount
      assert_eq(sample, ((regular + antithetic) / 2.0, 1.0))
    }
    assert_eq(
      @valuation.Instrument::error_estimate(option),
      engine.error_estimate(),
    )
    statistics.add(0.0)
    let resumed = engine.value_with_samples(16)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      16,
    )

    let direct = builder.withSamples(16).build()
    @mcbasket.set_path_multi_asset_option_engine(option, direct)
    assert_eq(@valuation.Instrument::npv(option), resumed)
    assert_true(@valuation.Instrument::additional_results(option).is_empty())
    first.state_variable().link_to(Some(@quotes.SimpleQuote::new(Some(120.0))))
    assert_true(@valuation.Instrument::npv(option) > resumed)
  })
}

///|
test "American path pricer pairs mandatory times with fixing dates by position" {
  let today = @time.Date::new(2025, 1, 1)
  let first_fixing = today.add_days(91)
  let last_fixing = today.add_days(273)
  let process = american_path_test_array(today)
  let engine = @mcbasket.MakeMCAmericanPathEngine::new(process)
    .withStepsPerYear(8)
    .build()
  let args = @mcbasket.PathMultiAssetOptionEngine::core(engine).get_arguments()
  let payoff : TestPathPayoff = { evaluate: (_, _, _, _, _) => (), }
  args.set_payoff(Some(payoff))
  // QuantLib uses the last input fixing for steps per year and leaves its date
  // order intact when constructing the forward curves.
  args.set_fixing_dates([last_fixing, first_fixing])
  let grid = engine.time_grid()
  assert_eq(grid.mandatory_times(), [91.0 / 365.0, 273.0 / 365.0])
  assert_eq(grid.size(), 3)
  let pricer = engine.lsm_path_pricer()
  assert_eq(pricer.time_positions, [1, 2])
  let first_curve = @yield.FlatForward::with_rate(
    today,
    0.03,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  assert_eq(pricer.discount_factors[0], first_curve.discount(first_fixing))
  assert_eq(pricer.discount_factors[1], first_curve.discount(last_fixing))
  assert_eq(pricer.forward_term_structures[0].get().discount(last_fixing), 1.0)
  assert_eq(pricer.forward_term_structures[1].get().discount(first_fixing), 1.0)
  args.set_fixing_dates([last_fixing, last_fixing])
  let duplicate = Ok(engine.lsm_path_pricer()) catch { error => Err(error) }
  assert_true(
    duplicate is Err(@base.QlError::Requirement("Invalid dates/times")),
  )
}

///|
test "American path factory validates step choices and sampling policies" {
  let today = @time.Date::new(2025, 1, 1)
  let process = american_path_test_array(today)
  let builder = @mcbasket.MakeMCAmericanPathEngine::new(process)
  let unset = Ok(builder.build()) catch { error => Err(error) }
  assert_true(
    unset is Err(@base.QlError::Requirement("number of steps not given")),
  )
  let zero = Ok(builder.withSteps(0).build()) catch { error => Err(error) }
  assert_true(
    zero
    is Err(
      @base.QlError::Requirement("timeSteps must be positive, 0 not allowed"),
    ),
  )
  let both = Ok(builder.withSteps(2).withStepsPerYear(2).build()) catch {
    error => Err(error)
  }
  assert_true(
    both is Err(@base.QlError::Requirement("number of steps overspecified")),
  )
  let samples = Ok(builder.withSamples(2).withAbsoluteTolerance(0.1)) catch {
    error => Err(error)
  }
  assert_true(
    samples is Err(@base.QlError::Requirement("number of samples already set")),
  )
  let other = @mcbasket.MakeMCAmericanPathEngine::new(process).withAbsoluteTolerance(
    0.1,
  )
  let tolerance = Ok(other.withSamples(2)) catch { error => Err(error) }
  assert_true(
    tolerance is Err(@base.QlError::Requirement("tolerance already set")),
  )
  let quasi = @mcbasket.MakeMCAmericanPathEngine::with_rng(
    process,
    @montecarlo.MultiVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    ),
  )
  let unsupported = Ok(quasi.withAbsoluteTolerance(0.1)) catch {
    error => Err(error)
  }
  assert_true(
    unsupported
    is Err(
      @base.QlError::Requirement(
        "chosen random generator policy does not allow an error estimate",
      ),
    ),
  )
  let engine = quasi
    .withSteps(1)
    .withCalibrationSamples(2)
    .withSamples(1)
    .build()
  let core = @mcbasket.PathMultiAssetOptionEngine::core(engine)
  let payoff : TestPathPayoff = { evaluate: (_, _, _, _, _) => (), }
  core.get_arguments().set_payoff(Some(payoff))
  core.get_arguments().set_fixing_dates([today.add_days(365)])
  @valuation.AbstractPricingEngine::calculate(engine)
  assert_eq(core.get_results().instrument_results.value, Some(0.0))
  assert_eq(core.get_results().instrument_results.error_estimate, None)
}

///|
test "American path engine retains pricing samples after reaching its tolerance cap" {
  let today = @time.Date::new(2025, 1, 1)
  let payoff : TestPathPayoff = {
    evaluate: (path, _, payments, _, _) => payments[0] = path[(0, 0)],
  }
  let engine = @mcbasket.MakeMCAmericanPathEngine::new(
      american_path_test_array(today),
    )
    .withSteps(1)
    .withSeed(41)
    .withCalibrationSamples(4)
    .withAbsoluteTolerance(0.001)
    .withMaxSamples(1024)
    .build()
  let core = @mcbasket.PathMultiAssetOptionEngine::core(engine)
  core.get_arguments().set_payoff(Some(payoff))
  core.get_arguments().set_fixing_dates([today.add_days(365)])
  let capped = Ok(@valuation.AbstractPricingEngine::calculate(engine)) catch {
    e => Err(e)
  }
  guard! capped is Err(@base.QlError::Requirement(message))
  assert_true(message.contains("max number of samples (1024) reached"))
  assert_eq(
    @statistics.ConvergenceStatisticsBase::samples(engine.sample_accumulator()),
    1024,
  )
  ignore(engine.value_with_samples(1025))
  assert_eq(
    @statistics.ConvergenceStatisticsBase::samples(engine.sample_accumulator()),
    1025,
  )
}

///|
test "American path engine preserves bridge and control variation failures" {
  let today = @time.Date::new(2025, 1, 1)
  let process = american_path_test_array(today)
  let builder = @mcbasket.MakeMCAmericanPathEngine::new(process)
    .withSteps(2)
    .withSamples(2)
    .withCalibrationSamples(2)
  let observed : Array[Double] = []
  let payoff : TestPathPayoff = {
    evaluate: (path, _, _, _, _) => observed.push(path[(0, 0)]),
  }
  let bridge = builder.withBrownianBridge().build()
  let bridge_args = @mcbasket.PathMultiAssetOptionEngine::core(bridge).get_arguments()
  bridge_args.set_payoff(Some(payoff))
  bridge_args.set_fixing_dates([today.add_days(365)])
  let bridge_error = Ok(@valuation.AbstractPricingEngine::calculate(bridge)) catch {
    error => Err(error)
  }
  assert_true(
    bridge_error is Err(@base.QlError::Failure("Brownian bridge not supported")),
  )
  assert_true(observed.is_empty())

  let control = builder
    .withBrownianBridge(enabled=false)
    .withControlVariate()
    .build()
  let control_args = @mcbasket.PathMultiAssetOptionEngine::core(control).get_arguments()
  control_args.set_payoff(Some(payoff))
  control_args.set_fixing_dates([today.add_days(365)])
  let control_error = Ok(@valuation.AbstractPricingEngine::calculate(control)) catch {
    error => Err(error)
  }
  assert_true(
    control_error
    is Err(
      @base.QlError::Requirement(
        "engine does not provide control-variation price",
      ),
    ),
  )
  assert_eq(observed.length(), 2)
  assert_eq(
    @statistics.ConvergenceStatisticsBase::samples(control.sample_accumulator()),
    2,
  )
}

///|
struct TestAmericanPathPricer {
  base : @mcbasket.LongstaffSchwartzMultiPathPricer
  phases : Array[String]
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for TestAmericanPathPricer with fn multi_path_pricer_base(
  self,
) {
  self.base
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for TestAmericanPathPricer with fn calibrate(
  self,
) raise {
  self.phases.push("calibrate")
  self.base.calibrate()
}

///|
test "American path engine invokes derived pricing hooks in phase order" {
  let today = @time.Date::new(2025, 1, 1)
  let first_fixing = today.add_days(180)
  let expiry = today.add_days(365)
  let phases : Array[String] = []
  let payoff : TestPathPayoff = {
    evaluate: (_, _, payments, exercises, states) => {
      exercises[0] = 10.0
      states[0] = @linear_algebra.QlArray::from_buffer([1.0])
      payments[1] = 1.0
    },
  }
  let engine = @mcbasket.MCAmericanPathEngine::with_rng(
    american_path_test_array(today),
    2,
    @base.null(),
    false,
    false,
    true,
    2,
    @base.null(),
    @base.null(),
    41,
    @montecarlo.MultiVariate::pseudo_random(),
    calibration_samples=2,
    lsm_path_pricer=engine => TestAmericanPathPricer::{
      base: engine.lsm_path_pricer(),
      phases,
    },
    control_value=() => {
      phases.push("control price")
      3.0
    },
    control_path_pricer=() => {
      phases.push("control path pricer")
      _ => 2.0
    },
    control_path_source=() => {
      phases.push("control path source")
      engine_control_source(today, expiry)
    },
  )
  let core = @mcbasket.PathMultiAssetOptionEngine::core(engine)
  core.get_arguments().set_payoff(Some(payoff))
  core.get_arguments().set_fixing_dates([first_fixing, expiry])
  @valuation.AbstractPricingEngine::calculate(engine)
  assert_eq(phases, [
    "calibrate", "control price", "control path pricer", "control path source",
  ])
  let curve = @yield.FlatForward::with_rate(
    today,
    0.03,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let early_exercise_value = 10.0 * curve.discount(first_fixing)
  let results = core.get_results().instrument_results
  assert_eq(results.value, Some(early_exercise_value + 3.0 - 2.0))
}

///|
fn engine_control_source(
  today : @time.Date,
  expiry : @time.Date,
) -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise {
  let engine = @mcbasket.MakeMCAmericanPathEngine::new(
      american_path_test_array(today),
    )
    .withSteps(2)
    .withSeed(41)
    .build()
  @mcbasket.PathMultiAssetOptionEngine::core(engine)
  .get_arguments()
  .set_fixing_dates([expiry])
  engine.path_generator()
}
