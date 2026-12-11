///|
fn experimental_equity_market(
  volatility : &@equityfx.BlackVolTermStructure,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    date, 0.05, day_counter,
  )
  let dividend : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    date, 0.02, day_counter,
  )
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free))
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividend))
  let vol_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  vol_handle.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    dividend_handle,
    risk_free_handle,
    vol_handle,
  )
}

///|
test "extended Black-Scholes uses each selected evolution scheme" {
  let date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    date,
    @time.Calendar::new(),
    0.2,
    day_counter,
  )
  let market = experimental_equity_market(vol)
  let t = 0.25
  let dt = 0.25
  let x = 100.0
  let dw = 0.5
  let diffusion_step = 0.2 * dt.sqrt() * dw
  let cases : Array[(@processes.ExtendedBlackScholesDiscretization, Double)] = [
    (Euler, 0.03 * dt + diffusion_step),
    (Milstein, 0.01 * dt + 0.5 * 0.04 * (dw * dw - 1.0) * dt + diffusion_step),
    (PredictorCorrector, 0.01 * dt + diffusion_step),
  ]
  for entry in cases {
    let (scheme, expected_log_return) = entry
    let process : &@stochastic.StochasticProcess1D = @processes.ExtendedBlackScholesMertonProcess::new(
      market.state_variable(),
      market.dividend_yield(),
      market.risk_free_rate(),
      market.black_volatility(),
      evolution_discretization=scheme,
    )
    @testkit.assert_golden(process.diffusion(t, x), 0.2, atol=1.0e-14, rtol=0.0)
    @testkit.assert_golden(process.drift(t, x), 0.01, atol=1.0e-11, rtol=0.0)
    @testkit.assert_golden(
      process.evolve(t, x, dt, dw),
      x * @core_math.exp(expected_log_return),
      atol=1.0e-10,
      rtol=0.0,
    )
    let shared_process = @equity.as_generalized_black_scholes_process(process).unwrap()
    assert_true(
      physical_equal(
        shared_process.black_volatility(),
        market.black_volatility(),
      ),
    )
  }
}

///|
test "extended Black-Scholes Milstein correction is applied directly" {
  let date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    date,
    @time.Calendar::new(),
    0.2,
    day_counter,
  )
  let market = experimental_equity_market(vol)
  let process : &@stochastic.StochasticProcess1D = @processes.ExtendedBlackScholesMertonProcess::new(
    market.state_variable(),
    market.risk_free_rate(),
    market.risk_free_rate(),
    market.black_volatility(),
  )
  @testkit.assert_golden(
    process.evolve(0.0, 100.0, 1.0, 0.0),
    100.0 * @core_math.exp(-0.04),
    atol=1.0e-12,
    rtol=0.0,
  )
}
