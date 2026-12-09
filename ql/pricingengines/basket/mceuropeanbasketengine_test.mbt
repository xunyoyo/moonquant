///|
fn basket_test_dates() -> (@time.Date, @time.Date) raise @base.QlError {
  (@time.Date::new(2025, 1, 1), @time.Date::new(2026, 1, 1))
}

///|
fn basket_test_process(
  spot : Double,
  interest : Double,
  dividends : Double,
  volatility : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let (today, _) = basket_test_dates()
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free_rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_rate.link_to(
    Some(@yield.FlatForward::with_rate(today, interest, day_counter)),
  )
  let dividend_yield : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_yield.link_to(
    Some(@yield.FlatForward::with_rate(today, dividends, day_counter)),
  )
  let black_vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  black_vol.link_to(
    Some(
      @equityfx.BlackConstantVol::new(
        today,
        @time.Calendar::new(),
        volatility,
        day_counter,
      ),
    ),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(spot),
    dividend_yield,
    risk_free_rate,
    black_vol,
  )
}

///|
fn basket_test_array() -> @multi.StochasticProcessArray raise @base.QlError {
  let first = basket_test_process(100.0, 0.02, 0.01, 0.22)
  let second = basket_test_process(90.0, 0.02, 0.01, 0.18)
  let matrix = @linear_algebra.Matrix::from_rows([[1.0, 0.25], [0.25, 1.0]])
  @multi.StochasticProcessArray::new([first, second], matrix)
}

///|
test "European basket simulation resumes with the same sample stream" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @options.BasketOption::new(
      @options.MaxBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 95.0),
      ),
      @valuation.EuropeanExercise::new(expiry),
    )
    let builder = @basket.MakeMCEuropeanBasketEngine::new(basket_test_array())
      .withSteps(2)
      .withSeed(41)
      .withAntitheticVariate()
    let initial_engine = builder.withSamples(32).build()
    option.set_pricing_engine(initial_engine)
    let initial_price = @valuation.Instrument::npv(option)
    assert_true(initial_price > 0.0)
    assert_true(@valuation.Instrument::error_estimate(option) > 0.0)
    let resumed_price = initial_engine.value_with_samples(64)
    let accumulator = initial_engine.sample_accumulator()
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(accumulator), 64)

    let direct_engine = builder.withSamples(64).build()
    option.set_pricing_engine(direct_engine)
    assert_eq(@valuation.Instrument::npv(option), resumed_price)
  })
}

///|
test "European basket keeps the current sample stream after a tolerance failure" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @options.BasketOption::new(
      @options.MaxBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 95.0),
      ),
      @valuation.EuropeanExercise::new(expiry),
    )
    let process = basket_test_array()
    let reference = @basket.MakeMCEuropeanBasketEngine::new(process)
      .withSteps(1)
      .withSeed(41)
      .withSamples(1023)
      .build()
    option.set_pricing_engine(reference)
    let expected_mean = @valuation.Instrument::npv(option)
    let expected_error = reference.error_estimate()
    let next_mean = reference.value_with_samples(1024)
    for first_calculation in [true, false] {
      let builder = @basket.MakeMCEuropeanBasketEngine::new(process)
        .withSteps(1)
        .withSeed(41)
      let engine = if first_calculation {
        builder.withAbsoluteTolerance(1.0e-12).withMaxSamples(1023).build()
      } else {
        builder.withSamples(32).build()
      }
      option.set_pricing_engine(engine)
      let failure = if first_calculation {
        Ok(ignore(@valuation.Instrument::npv(option))) catch {
          e => Err(e)
        }
      } else {
        ignore(@valuation.Instrument::npv(option))
        let previous = engine.sample_accumulator()
        let failure = Ok(engine.calculate_mc(1.0e-12, @base.null(), 1023)) catch {
          e => Err(e)
        }
        assert_eq(@statistics.ConvergenceStatisticsBase::samples(previous), 32)
        failure
      }
      assert_true(failure is Err(@base.QlError::Requirement(_)))
      let current = engine.sample_accumulator()
      assert_eq(@statistics.ConvergenceStatisticsBase::samples(current), 1023)
      assert_eq(
        @statistics.ConvergenceStatisticsBase::mean(current),
        expected_mean,
      )
      assert_eq(
        @statistics.ConvergenceStatisticsBase::error_estimate(current),
        expected_error,
      )
      assert_eq(engine.error_estimate(), expected_error)
      assert_eq(engine.value(expected_error, max_samples=1023), expected_mean)
      assert_eq(engine.value_with_samples(1024), next_mean)
      assert_eq(engine.sample_accumulator().base_statistics().samples(), 1024)
      assert_eq(current.base_statistics().samples(), 1023)
    }
  })
}

///|
test "European sample snapshots preserve default and selected policy queries" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @options.BasketOption::new(
      @options.MaxBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 95.0),
      ),
      @valuation.EuropeanExercise::new(expiry),
    )
    let process = basket_test_array()
    let engine = @basket.MakeMCEuropeanBasketEngine::new(process)
      .withSteps(2)
      .withSeed(41)
      .withSamples(1023)
      .build()
    option.set_pricing_engine(engine)
    let price = @valuation.Instrument::npv(option)
    let error = engine.error_estimate()
    let sample : @basket.MCEuropeanBasketEngineStatsType = engine.sample_accumulator()
    let data = sample.base_statistics().data()
    let ordered = data.map(pair => pair.0)
    ordered.sort()
    assert_eq(
      @statistics.SequenceRiskStatisticsBase::percentile(sample, 0.95),
      ordered[971],
    )
    sample.add(1.0e10)
    assert_eq(engine.value_with_samples(1023), price)
    assert_eq(engine.error_estimate(), error)

    let custom = @basket.MakeMCEuropeanBasketEngine::with_policies(
        process,
        @montecarlo.MultiVariate::pseudo_random(),
        @statistics.GeneralStatistics::new,
      )
      .withSteps(2)
      .withSeed(41)
      .withSamples(1023)
      .build()
    option.set_pricing_engine(custom)
    assert_eq(@valuation.Instrument::npv(option), price)
    let selected : @statistics.GeneralStatistics = custom.sample_accumulator()
    assert_eq(selected.data(), data)
    assert_eq(selected.top_percentile(0.05), ordered[971])
    selected.reset()
    assert_eq(custom.sample_accumulator().samples(), 1023)
    assert_eq(custom.error_estimate(), error)
    assert_eq(custom.value_with_samples(1024), engine.value_with_samples(1024))
  })
}

///|
test "European basket public generator and pricer aliases compose on a multipath" {
  let process = basket_test_array()
  let sequence = @montecarlo.MultiVariate::pseudo_random().make_sequence_generator(
    2, 41UL,
  )
  let generator : @basket.MCEuropeanBasketEnginePathGeneratorType[
    @montecarlo.PseudoRandomRsgType,
  ] = @montecarlo.MultiPathGenerator::new(
    process,
    @lattice.TimeGrid::new(1.0, 1),
    sequence,
  )
  let payoff = @options.AverageBasketPayoff::equal_weighted(
    @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
    2,
  )
  let basket_pricer = @basket.EuropeanMultiPathPricer::new(payoff, 1.0)
  let pricer : @basket.MCEuropeanBasketEnginePathPricerType = @montecarlo.PathPricer::new(path => {
      basket_pricer.call(path)
    },
  )
  let path = generator.next().value
  assert_eq(pricer.call(path), (path[0].back() + path[1].back()) / 2.0)
}
