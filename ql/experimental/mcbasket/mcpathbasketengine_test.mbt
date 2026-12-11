///|
priv suberror BasketEngineError {
  MissingFixing
}

///|
fn path_basket_test_process(
  today : @time.Date,
) -> @multi.StochasticProcessArray raise {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.02, day_counter,
  )
  let rates = @observe.Handle::new(curve => @observe.Observable::node(curve))
  rates.link_to(Some(curve))
  let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    0.2,
    day_counter,
  )
  let vol = @observe.Handle::new(volatility => {
    @observe.Observable::node(volatility)
  })
  vol.link_to(Some(volatility))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    rates,
    rates,
    vol,
  )
  @multi.StochasticProcessArray::new(
    [process],
    @linear_algebra.Matrix::from_rows([[1.0]]),
  )
}

///|
test "path basket engine propagates custom time-grid errors" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let process = path_basket_test_process(today)
    let payoff : TestPathPayoff = {
      evaluate: (_, _, payments, _, _) => payments[0] = 1.0,
    }
    let engine = @mcbasket.MCPathBasketEngine::new(
      process,
      1,
      @base.null(),
      false,
      false,
      false,
      1,
      @base.null(),
      @base.null(),
      7,
      make_time_grid=(_, _, _, _) => raise BasketEngineError::MissingFixing,
    )
    let arguments = @mcbasket.PathMultiAssetOptionEngine::core(engine).get_arguments()
    arguments.set_payoff(Some(payoff))
    arguments.set_fixing_dates([today.add_days(365)])

    let calculate_result : Result[Unit, Error] = Ok(
      @mcbasket.MCPathBasketEngine::calculate(engine),
    ) catch {
      error => Err(error)
    }
    let generator_result : Result[
      @montecarlo.McPathSource[@montecarlo.MultiPath],
      Error,
    ] = Ok(@mcbasket.MCPathBasketEngine::path_generator(engine)) catch {
      error => Err(error)
    }
    let pricer_result : Result[
      @mcbasket.MCPathBasketEnginePathPricerType,
      Error,
    ] = Ok(@mcbasket.MCPathBasketEngine::path_pricer(engine)) catch {
      error => Err(error)
    }
    let simulation_result : Result[Unit, Error] = Ok(
      @mcbasket.MCPathBasketEngine::calculate_mc(
        engine,
        @base.null(),
        1,
        @base.null(),
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(calculate_result is Err(BasketEngineError::MissingFixing))
    assert_true(generator_result is Err(BasketEngineError::MissingFixing))
    assert_true(pricer_result is Err(BasketEngineError::MissingFixing))
    assert_true(simulation_result is Err(BasketEngineError::MissingFixing))
  })
}

///|
test "path basket engine rejects a null control-variate price" {
  let process = path_basket_test_process(@time.Date::new(2026, 1, 1))
  let control_pricer_calls = Ref(0)
  let engine = @mcbasket.MCPathBasketEngine::new(
    process,
    1,
    @base.null(),
    false,
    false,
    true,
    1,
    @base.null(),
    @base.null(),
    19,
    control_variate_enabled=() => true,
    control_value=() => @base.null(),
    control_path_pricer=() => {
      control_pricer_calls.val += 1
      _ => 0.0
    },
  )
  let result : Result[Unit, Error] = Ok(
    engine.calculate_mc(@base.null(), 1, @base.null()),
  ) catch {
    error => Err(error)
  }
  assert_true(
    result
    is Err(
      @base.QlError::Requirement(
        "engine does not provide control-variation price",
      ),
    ),
  )
  assert_eq(control_pricer_calls.val, 0)
}

///|
test "path basket pricing resumes the Monte Carlo sample stream" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : TestPathPayoff = {
      evaluate: (path, _, payments, _, _) => payments[0] = path[(0, 0)],
    }
    let option : TestPathOption = {
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [expiry],
      payoff,
      expires_early: false,
    }
    let process = path_basket_test_process(today)
    let statistics_calls = Ref(0)
    let builder = @mcbasket.MakeMCPathBasketEngine::new(process, new_statistics=() => {
        statistics_calls.val += 1
        @statistics.Statistics::new()
      })
      .withSteps(2)
      .withSeed(41)
      .withAntitheticVariate()
    let initial = builder.withSamples(32).operator()
    @mcbasket.set_path_multi_asset_option_engine(option, initial)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
    assert_eq(statistics_calls.val, 1)
    assert_true(@valuation.Instrument::error_estimate(option) > 0.0)
    let continued = initial.value_with_samples(64)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        initial.sample_accumulator(),
      ),
      64,
    )
    assert_true(
      @statistics.SequenceRiskStatisticsBase::percentile(
        initial.sample_accumulator(),
        0.5,
      ) >
      0.0,
    )
    let returned_statistics = initial.sample_accumulator()
    returned_statistics.add(999.0)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(returned_statistics),
      65,
    )
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        initial.sample_accumulator(),
      ),
      64,
    )
    let direct = builder.withSamples(64).operator()
    @mcbasket.set_path_multi_asset_option_engine(option, direct)
    assert_eq(@valuation.Instrument::npv(option), continued)
    let default_engine = @mcbasket.MCPathBasketEngine::new(
      process,
      2,
      @base.null(),
      false,
      true,
      false,
      64,
      @base.null(),
      @base.null(),
      41,
    )
    @mcbasket.set_path_multi_asset_option_engine(option, default_engine)
    assert_eq(@valuation.Instrument::npv(option), continued)
    let _ = builder.withControlVariate()
    @valuation.AbstractPricingEngine::calculate(initial)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
  })
}

///|
test "path basket engine uses the supplied multipath pricer" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff : TestPathPayoff = {
      evaluate: (_, _, payments, _, _) => payments[0] = 0.0,
    }
    let option : TestPathOption = {
      base: @mcbasket.PathMultiAssetOptionBase::new(),
      dates: [expiry],
      payoff,
      expires_early: false,
    }
    let pricer_calls = Ref(0)
    let control_price_calls = Ref(0)
    let control_enabled = Ref(true)
    let statistics_calls = Ref(0)
    let process = path_basket_test_process(today)
    let engine = @mcbasket.MCPathBasketEngine::new_with_statistics(
      process,
      2,
      @base.null(),
      false,
      false,
      true,
      4,
      @base.null(),
      @base.null(),
      73,
      new_statistics=() => {
        statistics_calls.val += 1
        @statistics.Statistics::new()
      },
      make_path_pricer=(_, _, _, _) => {
        _ => {
          pricer_calls.val += 1
          42.0
        }
      },
      control_variate_enabled=() => control_enabled.val,
      control_value=() => {
        control_price_calls.val += 1
        0.0
      },
      control_path_pricer=() => _ => 0.0,
      control_path_source=() => {
        let grid = @lattice.TimeGrid::new(1.0, 2)
        @montecarlo.McPathSource::from_multi_path_generator(
          @montecarlo.MultiPathGenerator::new(
            process,
            grid,
            @montecarlo.MultiVariate::pseudo_random().make_sequence_generator(
              2, 79,
            ),
            brownian_bridge=false,
          ),
        )
      },
    )
    @mcbasket.set_path_multi_asset_option_engine(option, engine)
    assert_eq(@valuation.Instrument::npv(option), 42.0)
    assert_eq(pricer_calls.val, 4)
    assert_eq(control_price_calls.val, 1)
    control_enabled.val = false
    @valuation.AbstractPricingEngine::calculate(engine)
    assert_eq(pricer_calls.val, 8)
    assert_eq(statistics_calls.val, 2)
    assert_eq(control_price_calls.val, 1)
  })
}
