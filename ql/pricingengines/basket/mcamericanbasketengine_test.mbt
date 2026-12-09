///|
test "American basket calibrates and resumes a seeded pricing simulation" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @options.BasketOption::new(
      @options.MinBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 95.0),
      ),
      @valuation.AmericanExercise::new(today, expiry),
    )
    let builder = @basket.MakeMCAmericanBasketEngine::new(basket_test_array())
      .withSteps(3)
      .withSeed(41)
      .withCalibrationSamples(128)
      .withPolynomialOrder(1)
      .withBasisSystem(Monomial)
    let initial_engine = builder.withSamples(32).build()
    option.set_pricing_engine(initial_engine)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
    let probability = @valuation.Instrument::result(
      option, "exerciseProbability",
    )
    assert_true(
      probability is @valuation.AdditionalResult::Real(p) &&
      p >= 0.0 &&
      p <= 1.0,
    )
    let statistics = initial_engine.sample_accumulator()
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(statistics), 32)
    let price = @valuation.Instrument::npv(option)
    assert_eq(@statistics.ConvergenceStatisticsBase::mean(statistics), price)
    let ordered = statistics.base_statistics().data().map(pair => pair.0)
    ordered.sort()
    assert_eq(
      @statistics.SequenceRiskStatisticsBase::percentile(statistics, 0.95),
      ordered[30],
    )
    statistics.add(1.0e10)
    assert_eq(initial_engine.value_with_samples(32), price)
    let resumed_price = initial_engine.value_with_samples(64)
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(statistics), 33)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        initial_engine.sample_accumulator(),
      ),
      64,
    )

    let direct_engine = builder.withSamples(64).build()
    option.set_pricing_engine(direct_engine)
    assert_eq(@valuation.Instrument::npv(option), resumed_price)
  })
}

///|
test "American basket prices Bermudan exercise and rejects payoff at expiry" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let intermediate = @time.Date::new(2025, 7, 1)
    let payoff = @options.MinBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 95.0),
    )
    let engine = @basket.MakeMCAmericanBasketEngine::new(basket_test_array())
      .withSteps(3)
      .withSeed(41)
      .withCalibrationSamples(16)
      .withSamples(16)
      .withPolynomialOrder(1)
      .build()
    let immediate = @options.BasketOption::new(
      payoff,
      @valuation.BermudanExercise::new([intermediate, expiry]),
    )
    immediate.set_pricing_engine(engine)
    assert_true(@valuation.Instrument::npv(immediate) > 0.0)

    let deferred = @options.BasketOption::new(
      payoff,
      @valuation.BermudanExercise::new(
        [intermediate, expiry],
        payoff_at_expiry=true,
      ),
    )
    deferred.set_pricing_engine(engine)
    let result = Ok(@valuation.Instrument::npv(deferred)) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.QlError::Requirement("payoff at expiry not handled")),
    )
  })
}

///|
test "American path pricer accepts an option's erased basket payoff" {
  let (today, expiry) = basket_test_dates()
  let plain = @instruments.PlainVanillaPayoff::new(@valuation.Call, 8.0)
  let option = @options.BasketOption::new(
    @options.AverageBasketPayoff::equal_weighted(plain, 2),
    @valuation.AmericanExercise::new(today, expiry),
  )
  let payoff : &@valuation.Payoff = @valuation.OptionInstrument::payoff(option)
  let pricer = @basket.AmericanBasketPathPricer::new(2, payoff)
  let path = @montecarlo.MultiPath::new(2, @lattice.TimeGrid::new(1.0, 1))
  path[0].set_back(16.0)
  path[1].set_back(8.0)
  let state = pricer.state(path, 1)
  assert_eq(state.iter().collect(), [2.0, 1.0])
  assert_eq(pricer.call(path, 1), 4.0)
  let basis = pricer.basis_system()
  assert_eq(basis[basis.length() - 1](state), 4.0)

  let rejected = Ok(@basket.AmericanBasketPathPricer::new(2, plain)) catch {
    e => Err(e)
  }
  assert_true(
    rejected is Err(@base.QlError::Requirement("payoff not a basket payoff")),
  )
}
