// Ported from QuantLib v1.44 test-suite/mclongstaffschwartzengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
struct LsmTestMarket {
  spot : @quotes.SimpleQuote
  process : @equity.GeneralizedBlackScholesProcess
}

///|
fn lsm_test_market(
  _today : @time.Date,
  settlement : @time.Date,
  spot_value : Double,
  dividend_yield : Double,
  risk_free_rate : Double,
  volatility : Double,
) -> LsmTestMarket raise {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot = @quotes.SimpleQuote::new(Some(spot_value))
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    settlement, dividend_yield, day_counter,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    settlement, risk_free_rate, day_counter,
  )
  let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    settlement,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    volatility,
    day_counter,
  )
  let dividend_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  dividend_handle.link_to(Some(dividend_curve))
  let risk_free_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  risk_free_handle.link_to(Some(risk_free_curve))
  let volatility_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  volatility_handle.link_to(Some(volatility_curve))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_handle,
    risk_free_handle,
    volatility_handle,
  )
  { spot, process, }
}

///|
test "mclongstaffschwartzengine.cpp::testAmericanOption" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(1998, 5, 15)
    let settlement = @time.Date::new(1998, 5, 17)
    let expiry = @time.Date::new(1999, 5, 17)
    @observe.Settings::set(evaluation_date=Some(today))
    let expected_exercise_probability = [
      [0.48013, 0.51678, 0.54598],
      [0.75549, 0.67569, 0.65562],
    ]
    for strike_offset in 0..<=1 {
      for volatility_index in 0..<=2 {
        let volatility = 0.2 + 0.1 * volatility_index.to_double()
        let market = lsm_test_market(
          today, settlement, 36.0, 0.0, 0.06, volatility,
        )
        let payoff = @instruments.PlainVanillaPayoff::new(
          @valuation.Put,
          36.0 + 4.0 * strike_offset.to_double(),
        )
        let exercise = @valuation.AmericanExercise::new(settlement, expiry)
        let option = @options.VanillaOption::new(payoff, exercise)
        let engine = @vanilla_mc.MakeMCAmericanEngine::new(market.process)
          .withSteps(75)
          .withAntitheticVariate()
          .withAbsoluteTolerance(0.02)
          .withSeed(42)
          .withPolynomialOrder(3)
          .withBasisSystem(@montecarlo.Monomial)
          .operator()
        option.set_pricing_engine(engine)
        let calculated = @valuation.Instrument::npv(option)
        let error = @valuation.Instrument::error_estimate(option)
        let probability = @valuation.Instrument::result(
          option, "exerciseProbability",
        )
        guard probability is @valuation.AdditionalResult::Real(value) else {
          fail("missing exercise probability")
        }
        option.set_pricing_engine(
          @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
            market.process,
            t_grid=401,
            x_grid=200,
          ),
        )
        let expected = @valuation.Instrument::npv(option)
        @testkit.assert_golden(
          calculated,
          expected,
          atol=2.34 * error,
          rtol=0.0,
        )
        @testkit.assert_golden(
          value,
          expected_exercise_probability[strike_offset][volatility_index],
          atol=0.015,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "mclongstaffschwartzengine.cpp::testAmericanMaxOption" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(1998, 5, 15)
    let settlement = @time.Date::new(1998, 5, 17)
    let expiry = @time.Date::new(2001, 5, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = lsm_test_market(today, settlement, 90.0, 0.1, 0.05, 0.2)
    let underlying_process : &@processes.StochasticProcess1D = market.process
    let identity = @linear_algebra.Matrix::from_rows([[1.0, 0.0], [0.0, 1.0]])
    let processes = @multi.StochasticProcessArray::new(
      [underlying_process, underlying_process],
      identity,
    )
    let payoff = @options.MaxBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
    )
    let option = @options.BasketOption::new(
      payoff,
      @valuation.AmericanExercise::new(settlement, expiry),
    )
    let engine = @basket.MakeMCAmericanBasketEngine::new(processes)
      .withSteps(25)
      .withAntitheticVariate()
      .withSamples(4096)
      .withSeed(42)
      .withCalibrationSamples(1024)
      .build()
    option.set_pricing_engine(engine)
    for (index, spot) in [(0, 90.0), (1, 100.0), (2, 110.0)] {
      market.spot.set_value(spot)
      let calculated = @valuation.Instrument::npv(option)
      let error = @valuation.Instrument::error_estimate(option)
      @testkit.assert_golden(
        calculated,
        [8.08, 13.90, 21.34][index],
        atol=2.34 * error,
        rtol=0.0,
      )
    }
  })
}
