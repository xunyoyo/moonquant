// Ported from QuantLib v1.44 test-suite/pathgenerator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
test "pathgenerator.cpp::testPathGenerator" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2005, 4, 26)
    @observe.Settings::set(evaluation_date=Some(today))

    pathgenerator_check_single(
      pathgenerator_black_scholes_process(today),
      false,
      26.13784357783,
      467.2928561411,
    )
    pathgenerator_check_single(
      pathgenerator_black_scholes_process(today),
      true,
      60.28215549393,
      202.6143139999,
    )
    pathgenerator_check_single(
      pathgenerator_as_process(
        @core.GeometricBrownianMotionProcess::new(100.0, 0.03, 0.20),
      ),
      false,
      27.62223714065,
      483.6026514084,
    )
    pathgenerator_check_single(
      pathgenerator_as_process(@core.OrnsteinUhlenbeckProcess::new(0.1, 0.20)),
      false,
      -0.8372003433557,
      0.8372003433557,
    )
    pathgenerator_check_single(
      pathgenerator_as_process(
        @core.SquareRootProcess::new(0.1, 0.1, 0.20, x0=10.0),
      ),
      false,
      1.70608664108,
      6.024200546031,
    )
  })
}

///|
test "pathgenerator.cpp::testMultiPathGenerator" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2005, 4, 26)
    @observe.Settings::set(evaluation_date=Some(today))
    let correlation = pathgenerator_correlation()

    pathgenerator_check_multiple(
      pathgenerator_black_scholes_array(today, correlation),
      [188.2235868185, 270.6713069569, 113.0431145652],
      [64.89105742957, 45.12494404804, 108.0475146914],
    )
    pathgenerator_check_multiple(
      pathgenerator_geometric_brownian_array(correlation),
      [174.8266131680, 237.2692443633, 119.1168555440],
      [57.69082393020, 38.50016862915, 116.4056510107],
    )
    pathgenerator_check_multiple(
      pathgenerator_ornstein_uhlenbeck_array(correlation),
      [0.2942058437284, 0.5525006418386, 0.02650931054575],
      [-0.2942058437284, -0.5525006418386, -0.02650931054575],
    )
    pathgenerator_check_multiple(
      pathgenerator_square_root_array(correlation),
      [4.279510844897, 4.943783503533, 3.590930385958],
      [2.763967737724, 2.226487196647, 3.503859264341],
    )
  })
}

///|
fn pathgenerator_check_single(
  process : &@processes.StochasticProcess,
  brownian_bridge : Bool,
  expected : Double,
  expected_antithetic : Double,
) -> Unit raise {
  let generator = @montecarlo.SingleVariate::pseudo_random().make_sequence_generator(
    12, 42UL,
  )
  let path_generator = @montecarlo.PathGenerator::new(
    process, 10.0, 12, generator, brownian_bridge,
  )
  for _ in 0..<100 {
    ignore(path_generator.next())
  }

  let calculated = path_generator.next().value.back()
  let error = (calculated - expected).abs()
  assert_true(
    error <= 2.0e-8,
    msg="path value \\{calculated} differs from \\{expected} by \\{error}",
  )

  let calculated_antithetic = path_generator.antithetic().value.back()
  let antithetic_error = (calculated_antithetic - expected_antithetic).abs()
  assert_true(
    antithetic_error <= 2.0e-7,
    msg="antithetic path value \\{calculated_antithetic} differs from \\{expected_antithetic} by \\{antithetic_error}",
  )
}

///|
fn pathgenerator_check_multiple(
  process : &@processes.StochasticProcess,
  expected : Array[Double],
  expected_antithetic : Array[Double],
) -> Unit raise {
  let generator = @montecarlo.MultiVariate::pseudo_random().make_sequence_generator(
    36, 42UL,
  )
  let time_grid = @lattice.TimeGrid::new(10.0, 12)
  let path_generator = @montecarlo.MultiPathGenerator::new(
    process, time_grid, generator,
  )
  for _ in 0..<100 {
    ignore(path_generator.next())
  }

  let sample = path_generator.next().value
  let assets = sample.asset_number()
  assert_eq(assets, expected.length())
  for asset in 0..<assets {
    let calculated = sample[asset].back()
    let error = (calculated - expected[asset]).abs()
    assert_true(
      error <= 2.0e-7,
      msg="asset \\{asset + 1} path value \\{calculated} differs from \\{expected[asset]} by \\{error}",
    )
  }

  let antithetic_sample = path_generator.antithetic().value
  for asset in 0..<assets {
    let calculated = antithetic_sample[asset].back()
    let error = (calculated - expected_antithetic[asset]).abs()
    assert_true(
      error <= 2.0e-7,
      msg="asset \\{asset + 1} antithetic path value \\{calculated} differs from \\{expected_antithetic[asset]} by \\{error}",
    )
  }
}

///|
fn pathgenerator_black_scholes_process(
  today : @time.Date,
) -> &@processes.StochasticProcess raise @base.QlError {
  pathgenerator_as_process(pathgenerator_black_scholes_1d(today))
}

///|
fn pathgenerator_black_scholes_1d(
  today : @time.Date,
) -> &@processes.StochasticProcess1D raise @base.QlError {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let spot = @quotes.make_quote_handle(100.0)
  let risk_free_rate = pathgenerator_flat_rate(today, 0.05, day_counter)
  let dividend_yield = pathgenerator_flat_rate(today, 0.02, day_counter)
  let volatility_structure : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    0.20,
    day_counter,
  )
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  volatility.link_to(Some(volatility_structure))
  @equity.BlackScholesMertonProcess::new(
    spot, dividend_yield, risk_free_rate, volatility,
  )
}

///|
fn pathgenerator_flat_rate(
  today : @time.Date,
  rate : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, rate, day_counter,
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn pathgenerator_as_process(
  process : &@processes.StochasticProcess1D,
) -> &@processes.StochasticProcess {
  process.stochastic_process_1d_as_process()
}

///|
fn pathgenerator_correlation() -> @linear_algebra.Matrix raise @base.QlError {
  let correlation = @linear_algebra.Matrix::new(3, 3)
  correlation.set((0, 0), 1.0)
  correlation.set((0, 1), 0.9)
  correlation.set((0, 2), 0.7)
  correlation.set((1, 0), 0.9)
  correlation.set((1, 1), 1.0)
  correlation.set((1, 2), 0.4)
  correlation.set((2, 0), 0.7)
  correlation.set((2, 1), 0.4)
  correlation.set((2, 2), 1.0)
  correlation
}

///|
fn pathgenerator_black_scholes_array(
  today : @time.Date,
  correlation : @linear_algebra.Matrix,
) -> &@processes.StochasticProcess raise @base.QlError {
  let processes : Array[&@processes.StochasticProcess1D] = []
  for _ in 0..<3 {
    let process = pathgenerator_black_scholes_1d(today)
    processes.push(process)
  }
  let process_array = @multi.StochasticProcessArray::new(processes, correlation)
  let process : &@processes.StochasticProcess = process_array
  process
}

///|
fn pathgenerator_geometric_brownian_array(
  correlation : @linear_algebra.Matrix,
) -> &@processes.StochasticProcess raise @base.QlError {
  let processes : Array[&@processes.StochasticProcess1D] = []
  for _ in 0..<3 {
    processes.push(@core.GeometricBrownianMotionProcess::new(100.0, 0.03, 0.20))
  }
  let process_array = @multi.StochasticProcessArray::new(processes, correlation)
  let process : &@processes.StochasticProcess = process_array
  process
}

///|
fn pathgenerator_ornstein_uhlenbeck_array(
  correlation : @linear_algebra.Matrix,
) -> &@processes.StochasticProcess raise @base.QlError {
  let processes : Array[&@processes.StochasticProcess1D] = []
  for _ in 0..<3 {
    processes.push(@core.OrnsteinUhlenbeckProcess::new(0.1, 0.20))
  }
  let process_array = @multi.StochasticProcessArray::new(processes, correlation)
  let process : &@processes.StochasticProcess = process_array
  process
}

///|
fn pathgenerator_square_root_array(
  correlation : @linear_algebra.Matrix,
) -> &@processes.StochasticProcess raise @base.QlError {
  let processes : Array[&@processes.StochasticProcess1D] = []
  for _ in 0..<3 {
    processes.push(@core.SquareRootProcess::new(0.1, 0.1, 0.20, x0=10.0))
  }
  let process_array = @multi.StochasticProcessArray::new(processes, correlation)
  let process : &@processes.StochasticProcess = process_array
  process
}
