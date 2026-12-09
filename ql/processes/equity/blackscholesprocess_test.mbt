///|
test "Black-Scholes process publication preserves shared state across all variants" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let vol = @equityfx.BlackConstantVol::new(
    reference_date,
    @time.Calendar::new(),
    0.2,
    day_counter,
  )
  let generalized = black_scholes_test_market(vol)
  let spot = generalized.state_variable()
  let rate = generalized.risk_free_rate()
  let dividend = generalized.dividend_yield()
  let volatility = generalized.black_volatility()
  let processes : Array[
    (
      &@processes.StochasticProcess1D,
      @observe.Handle[&@yield.YieldTermStructure],
      @observe.Handle[&@yield.YieldTermStructure],
    ),
  ] = []
  processes.push((generalized, rate, dividend))
  let black_scholes = @equity.BlackScholesProcess::new(spot, rate, volatility)
  processes.push(
    (
      black_scholes,
      black_scholes.risk_free_rate(),
      black_scholes.dividend_yield(),
    ),
  )
  let merton = @equity.BlackScholesMertonProcess::new(
    spot, dividend, rate, volatility,
  )
  processes.push((merton, merton.risk_free_rate(), merton.dividend_yield()))
  let black = @equity.BlackProcess::new(spot, rate, volatility)
  processes.push((black, black.risk_free_rate(), black.dividend_yield()))
  let garman_kohlagen = @equity.GarmanKohlagenProcess::new(
    spot, dividend, rate, volatility,
  )
  processes.push(
    (
      garman_kohlagen,
      garman_kohlagen.risk_free_rate(),
      garman_kohlagen.dividend_yield(),
    ),
  )
  let unrelated = @core.OrnsteinUhlenbeckProcess::new(0.1, 0.2)
  for entry in processes {
    let (original, original_rate, original_dividend) = entry
    let recovered = @equity.as_generalized_black_scholes_process(original).unwrap()
    assert_true(physical_equal(recovered.risk_free_rate(), original_rate))
    assert_true(physical_equal(recovered.dividend_yield(), original_dividend))
    assert_true(
      physical_equal(
        @observe.Observable::node(recovered),
        @observe.Observable::node(original),
      ),
    )
    assert_eq(
      @processes.StochasticProcess1D::x0(recovered),
      @processes.StochasticProcess1D::x0(original),
    )
    assert_true(@equity.as_generalized_black_scholes_process(unrelated) is None)
  }
}

///|
fn black_scholes_test_market(
  black_volatility : &@equityfx.BlackVolTermStructure,
) -> GeneralizedBlackScholesProcess raise @base.QlError {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let x0 = @quotes.make_quote_handle(100.0)
  let black_volatility_handle : @observe.Handle[
    &@equityfx.BlackVolTermStructure,
  ] = @observe.Handle::new(structure => @observe.Observable::node(structure))
  black_volatility_handle.link_to(Some(black_volatility))
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.05, day_counter,
  )
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.02, day_counter,
  )
  let risk_free_rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend_yield : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_rate.link_to(Some(risk_free_curve))
  dividend_yield.link_to(Some(dividend_curve))
  make_black_scholes_test_process(
    x0, dividend_yield, risk_free_rate, black_volatility_handle,
  )
}

///|
fn make_black_scholes_test_process(
  x0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
) -> GeneralizedBlackScholesProcess raise @base.QlError {
  GeneralizedBlackScholesProcess::new(
    x0, dividend_yield, risk_free_rate, black_volatility,
  )
}

///|
fn make_black_volatility_handle(
  black_volatility : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  handle.link_to(Some(black_volatility))
  handle
}

///|
test "Black-Scholes local volatility selects constant and curve implementations after erasure" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let constant_volatility = @equityfx.BlackConstantVol::new(
    reference_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    0.2,
    day_counter,
  )
  let erased_constant : &@equityfx.BlackVolTermStructure = constant_volatility
  assert_true(erased_constant.as_black_constant_vol() is Some(_))
  assert_true(erased_constant.as_black_variance_curve() is None)
  let constant_process = black_scholes_test_market(erased_constant)
  ignore(constant_process.local_volatility())
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::expectation(
        constant_process, 0.0, 100.0, 0.25,
      ),
      100.0 * @core_math.exp(0.25 * (0.05 - 0.02)),
    ),
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::variance(
        constant_process, 0.0, 100.0, 0.25,
      ),
      0.01,
    ),
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::std_deviation(
        constant_process, 0.0, 100.0, 0.25,
      ),
      0.1,
    ),
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::evolve(
        constant_process, 0.0, 100.0, 0.25, 0.5,
      ),
      100.0 * @core_math.exp(0.1 * 0.5 + 0.03 * 0.25 - 0.5 * 0.01),
    ),
  )
  assert_true(
    @math.close(
      constant_process
      .local_volatility()
      .get()
      .local_vol_time(0.25, 100.0, extrapolate=true),
      0.2,
    ),
  )

  let variance_curve = @equityfx.BlackVarianceCurve::new(
    reference_date,
    [reference_date.add_days(365)],
    [0.2],
    day_counter,
  )
  let erased_curve : &@equityfx.BlackVolTermStructure = variance_curve
  assert_true(erased_curve.as_black_constant_vol() is None)
  assert_true(erased_curve.as_black_variance_curve() is Some(_))
  let curve_process = black_scholes_test_market(erased_curve)
  ignore(curve_process.local_volatility())
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::expectation(
        curve_process, 0.0, 100.0, 0.25,
      ),
      100.0 * @core_math.exp(0.25 * (0.05 - 0.02)),
    ),
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::variance(curve_process, 0.0, 100.0, 0.25),
      0.01,
    ),
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::std_deviation(
        curve_process, 0.0, 100.0, 0.25,
      ),
      0.1,
    ),
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::evolve(
        curve_process, 0.0, 100.0, 0.25, 0.5,
      ),
      100.0 * @core_math.exp(0.1 * 0.5 + 0.03 * 0.25 - 0.5 * 0.01),
    ),
  )
  assert_true(
    @math.close(
      curve_process
      .local_volatility()
      .get()
      .local_vol_time(0.25, 100.0, extrapolate=true),
      0.2,
    ),
  )
}

///|
test "Black-Scholes local volatility uses a surface for strike-dependent volatility" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::new(2, 1, fill=0.2)
  let surface = @equityfx.BlackVarianceSurface::new(
    reference_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    [reference_date.add_days(365)],
    [80.0, 120.0],
    matrix,
    day_counter,
  )
  let erased_surface : &@equityfx.BlackVolTermStructure = surface
  assert_true(erased_surface.as_black_constant_vol() is None)
  assert_true(erased_surface.as_black_variance_curve() is None)
  let process = black_scholes_test_market(erased_surface)
  ignore(process.local_volatility())
  let expectation = Ok(
    @processes.StochasticProcess1D::expectation(process, 0.0, 100.0, 0.25),
  ) catch {
    _ => Err(())
  }
  assert_true(expectation is Err(_))
  assert_true(
    @processes.StochasticProcess1D::variance(process, 0.0, 100.0, 0.25) > 0.0,
  )
  assert_true(
    @processes.StochasticProcess1D::std_deviation(process, 0.0, 100.0, 0.25) >
    0.0,
  )
  assert_true(
    @processes.StochasticProcess1D::evolve(process, 0.0, 100.0, 0.25, 0.5) > 0.0,
  )
  assert_true(
    process
    .local_volatility()
    .get()
    .local_vol_time(0.25, 100.0, extrapolate=true) >
    0.0,
  )
}
