// Ported from QuantLib v1.44 test-suite/varianceswaps.cpp.

///|
test "varianceswaps.cpp::testMCVarianceSwap" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(1999, 1, 1)
    let intermediate = @time.Date::new(1999, 2, 7)
    let maturity = @time.Date::new(1999, 4, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot : &@quotes.Quote = @quotes.SimpleQuote::new(Some(100.0))
    let spot_handle = @observe.Handle::new(fn(quote : &@quotes.Quote) {
      @observe.Observable::node(quote)
    })
    spot_handle.link_to(Some(spot))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, day_counter,
    )
    let risk_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let dividend_handle = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    dividend_handle.link_to(Some(dividend_curve))
    let risk_handle = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    risk_handle.link_to(Some(risk_curve))
    let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackVarianceCurve::new(
      today,
      [intermediate, maturity],
      [0.1, 0.2],
      day_counter,
      force_monotone_variance=true,
    )
    let volatility_handle = @observe.Handle::new(fn(
      curve : &@equityfx.BlackVolTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    volatility_handle.link_to(Some(volatility))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      spot_handle, dividend_handle, risk_handle, volatility_handle,
    )
    let path_grid = @lattice.TimeGrid::new(0.246575, 2)
    let path = @montecarlo.Path::new(path_grid)
    path.set_value(0, 100.0)
    path.set_value(1, 102.0)
    path.set_value(2, 104.0)
    let path_variance = VariancePathPricer::new(process).operator(path)
    assert_true(path_variance > 0.0)
    let engine = MakeMCVarianceSwapEngine::new(process)
      .withStepsPerYear(250)
      .withSamples(1023)
      .withSeed(42UL)
      .build()
    let swap = @options.VarianceSwap::new(
      @valuation.Position::Long,
      0.04,
      50000.0,
      today,
      maturity,
    )
    swap.set_pricing_engine(engine)
    let calculated = swap.variance()
    assert_true((calculated - 0.04).abs() <= 3.0e-4)
  })
}

///|
test "varianceswaps.cpp::testReplicatingVarianceSwap" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(1999, 1, 1)
    let maturity = @time.Date::new(1999, 4, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot : &@quotes.Quote = @quotes.SimpleQuote::new(Some(100.0))
    let spot_handle = @observe.Handle::new(fn(quote : &@quotes.Quote) {
      @observe.Observable::node(quote)
    })
    spot_handle.link_to(Some(spot))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, day_counter,
    )
    let risk_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let dividend_handle = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    dividend_handle.link_to(Some(dividend_curve))
    let risk_handle = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    risk_handle.link_to(Some(risk_curve))
    let put_strikes = [
      50.0, 55.0, 60.0, 65.0, 70.0, 75.0, 80.0, 85.0, 90.0, 95.0, 100.0,
    ]
    let call_strikes = [100.0, 105.0, 110.0, 115.0, 120.0, 125.0, 130.0, 135.0]
    let strikes = [
      50.0, 55.0, 60.0, 65.0, 70.0, 75.0, 80.0, 85.0, 90.0, 95.0, 100.0, 105.0, 110.0,
      115.0, 120.0, 125.0, 130.0, 135.0,
    ]
    let volatilities = [
      0.30, 0.29, 0.28, 0.27, 0.26, 0.25, 0.24, 0.23, 0.22, 0.21, 0.20, 0.19, 0.18,
      0.17, 0.16, 0.15, 0.14, 0.13,
    ]
    let matrix = @linear_algebra.Matrix::new(18, 1)
    for i in 0..<volatilities.length() {
      matrix.set((i, 0), volatilities[i])
    }
    let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackVarianceSurface::new(
      today,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [maturity],
      strikes,
      matrix,
      day_counter,
    )
    let volatility_handle = @observe.Handle::new(fn(
      curve : &@equityfx.BlackVolTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    volatility_handle.link_to(Some(volatility))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      spot_handle, dividend_handle, risk_handle, volatility_handle,
    )
    let engine = ReplicatingVarianceSwapEngine::new(
      process,
      call_strikes~,
      put_strikes~,
    )
    let swap = @options.VarianceSwap::new(
      @valuation.Position::Long,
      0.04,
      50000.0,
      today,
      maturity,
    )
    swap.set_pricing_engine(engine)
    let calculated = swap.variance()
    assert_true((calculated - 0.04189).abs() <= 1.0e-4)
  })
}
