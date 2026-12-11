///|
test "Vega stress propagates through discretized evolution after volatility relinking" {
  let date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new()
  let vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    date, calendar, 0.2, day_counter,
  )
  let market = experimental_equity_market(vol)
  let process = @processes.VegaStressedBlackScholesProcess::new(
    market.state_variable(),
    market.dividend_yield(),
    market.risk_free_rate(),
    market.black_volatility(),
    lower_time_border_for_stress_test=0.25,
    upper_time_border_for_stress_test=0.5,
    lower_asset_border_for_stress_test=100.0,
    upper_asset_border_for_stress_test=105.0,
    stress_level=0.1,
  )
  let erased : &@stochastic.StochasticProcess1D = process
  let dt = 0.25
  let dw = 0.5
  @testkit.assert_golden(
    erased.diffusion(0.25, 100.0),
    0.3,
    atol=1.0e-14,
    rtol=0.0,
  )
  @testkit.assert_golden(
    erased.diffusion(0.5, 105.0),
    0.3,
    atol=1.0e-14,
    rtol=0.0,
  )
  assert_eq(erased.diffusion(0.25, 99.0), 0.2)
  assert_eq(erased.diffusion(0.51, 105.0), 0.2)
  assert_eq(
    erased.evolve(0.25, 100.0, dt, dw),
    @stochastic.StochasticProcess1D::evolve(market, 0.25, 100.0, dt, dw),
  )

  let surface : &@equityfx.BlackVolTermStructure = @equityfx.BlackVarianceSurface::new(
    date,
    calendar,
    [date.add_days(365)],
    [80.0, 120.0],
    @linear_algebra.Matrix::new(2, 1, fill=0.2),
    day_counter,
  )
  market.black_volatility().link_to(Some(surface))
  let node = @observe.Observable::node(erased)
  let revision = node.verify()
  process.set_stress_level(0.15)
  assert_true(node.verify() > revision)
  assert_eq(process.get_stress_level(), 0.15)
  let sigma = 0.35
  let drift = 0.03 - 0.5 * sigma * sigma
  @testkit.assert_golden(
    erased.drift(0.25, 100.0),
    drift,
    atol=1.0e-11,
    rtol=0.0,
  )
  @testkit.assert_golden(
    erased.std_deviation(0.25, 100.0, dt),
    sigma * dt.sqrt(),
    atol=1.0e-11,
    rtol=0.0,
  )
  @testkit.assert_golden(
    erased.variance(0.25, 100.0, dt),
    sigma * sigma * dt,
    atol=1.0e-11,
    rtol=0.0,
  )
  @testkit.assert_golden(
    erased.evolve(0.25, 100.0, dt, dw),
    100.0 * @core_math.exp(drift * dt + sigma * dt.sqrt() * dw),
    atol=1.0e-9,
    rtol=0.0,
  )
  assert_true(@equity.as_generalized_black_scholes_process(erased) is Some(_))
}
