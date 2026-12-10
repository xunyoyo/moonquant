// Ported from QuantLib v1.44 brownianbridge.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
test "brownianbridge.cpp::testVariates" {
  @observe.with_saved_settings(fn() raise {
    let times = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 2.0, 5.0]
    let dimension = times.length()
    let samples = 262143
    let generator = brownian_bridge_sequence_generator(dimension, 42UL)
    let bridge = @montecarlo.BrownianBridge::with_times(times)
    let stats1 : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
      dimension~,
    )
    let stats2 : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
      dimension~,
    )
    let temp = Array::make(dimension, 0.0)

    for _ in 0..<samples {
      let sample = generator.next_sequence().value
      bridge.transform(sample, temp)
      stats1.add(temp)

      temp[0] = temp[0] * times[0].sqrt()
      for j in 1..<dimension {
        temp[j] = temp[j - 1] + temp[j] * (times[j] - times[j - 1]).sqrt()
      }
      stats2.add(temp)
    }

    let expected_mean = Array::make(dimension, 0.0)
    let expected_covariance = @linear_algebra.Matrix::new(dimension, dimension)
    for i in 0..<dimension {
      expected_covariance[(i, i)] = 1.0
    }

    let mean_tolerance = 1.0e-16
    let covariance_tolerance = 2.5e-4
    let mean = stats1.mean()
    let covariance = stats1.covariance()
    let max_mean_error = brownian_bridge_max_abs_diff(mean, expected_mean)
    let max_covariance_error = brownian_bridge_max_matrix_abs_diff(
      covariance, expected_covariance, dimension,
    )
    assert_true(
      max_mean_error <= mean_tolerance,
      msg="failed to reproduce expected normalized mean values, max error: \{max_mean_error}",
    )
    assert_true(
      max_covariance_error <= covariance_tolerance,
      msg="failed to reproduce expected normalized covariance, max error: \{max_covariance_error}",
    )

    let expected_path_mean = Array::make(dimension, 0.0)
    let expected_path_covariance = @linear_algebra.Matrix::new(
      dimension, dimension,
    )
    for i in 0..<dimension {
      for j in i..<dimension {
        expected_path_covariance[(i, j)] = times[i]
        expected_path_covariance[(j, i)] = times[i]
      }
    }

    let path_covariance_tolerance = 6.0e-4
    let path_mean = stats2.mean()
    let path_covariance = stats2.covariance()
    let max_path_mean_error = brownian_bridge_max_abs_diff(
      path_mean, expected_path_mean,
    )
    let max_path_covariance_error = brownian_bridge_max_matrix_abs_diff(
      path_covariance, expected_path_covariance, dimension,
    )
    assert_true(
      max_path_mean_error <= mean_tolerance,
      msg="failed to reproduce expected path mean values, max error: \{max_path_mean_error}",
    )
    assert_true(
      max_path_covariance_error <= path_covariance_tolerance,
      msg="failed to reproduce expected path covariance, max error: \{max_path_covariance_error}",
    )
  })
}

///|
test "brownianbridge.cpp::testPathGeneration" {
  @observe.with_saved_settings(fn() raise {
    let times = [
      0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 2.0, 5.0, 7.0, 9.0, 10.0,
    ]
    let time_grid = @lattice.TimeGrid::from_iter(times.iter())
    let dimension = times.length()
    let samples = 131071
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = brownian_bridge_test_process(today)
    let generator1 = @montecarlo.PathGenerator::with_time_grid(
      process,
      time_grid,
      brownian_bridge_sequence_generator(dimension, 42UL),
      false,
    )
    let generator2 = @montecarlo.PathGenerator::with_time_grid(
      process,
      time_grid,
      brownian_bridge_sequence_generator(dimension, 42UL),
      true,
    )
    let stats1 : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
      dimension~,
    )
    let stats2 : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
      dimension~,
    )
    let temp = Array::make(dimension, 0.0)

    for _ in 0..<samples {
      let path1 = generator1.next().value
      for i in 0..<dimension {
        temp[i] = path1[i + 1]
      }
      stats1.add(temp)

      let path2 = generator2.next().value
      for i in 0..<dimension {
        temp[i] = path2[i + 1]
      }
      stats2.add(temp)
    }

    let expected_mean = stats1.mean()
    let expected_covariance = stats1.covariance()
    let mean = stats2.mean()
    let covariance = stats2.covariance()
    let mean_tolerance = 3.0e-5
    let covariance_tolerance = 3.0e-3
    let max_mean_error = brownian_bridge_max_rel_diff(mean, expected_mean)
    let max_covariance_error = brownian_bridge_max_matrix_rel_diff(
      covariance, expected_covariance, dimension,
    )
    assert_true(
      max_mean_error <= mean_tolerance,
      msg="failed to reproduce expected path mean values, max relative error: \{max_mean_error}",
    )
    assert_true(
      max_covariance_error <= covariance_tolerance,
      msg="failed to reproduce expected path covariance, max relative error: \{max_covariance_error}",
    )
  })
}

///|
fn brownian_bridge_sequence_generator(
  dimension : Int32,
  seed : UInt64,
) -> @randomnumbers.InverseCumulativeRsg[
  @randomnumbers.SobolRsg,
  @distributions.InverseCumulativeNormal,
] raise @base.QlError {
  @randomnumbers.InverseCumulativeRsg::with_inverse_cumulative(
    @randomnumbers.SobolRsg::new(dimension, seed~),
    @distributions.InverseCumulativeNormal::new(),
  )
}

///|
fn brownian_bridge_test_process(
  today : @time.Date,
) -> &@processes.StochasticProcess raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot = @quotes.make_quote_handle(100.0)

  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.06, day_counter,
  )
  let risk_free_rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_rate.link_to(Some(risk_free_curve))

  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.03, day_counter,
  )
  let dividend_yield : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_yield.link_to(Some(dividend_curve))

  let black_volatility_structure : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    0.20,
    day_counter,
  )
  let black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  black_volatility.link_to(Some(black_volatility_structure))

  let process_1d : &@processes.StochasticProcess1D = @equity.BlackScholesMertonProcess::new(
    spot, dividend_yield, risk_free_rate, black_volatility,
  )
  process_1d.stochastic_process_1d_as_process()
}

///|
fn brownian_bridge_max_abs_diff(
  actual : Array[Double],
  expected : Array[Double],
) -> Double {
  let mut difference = 0.0
  for i in 0..<actual.length() {
    let current = (actual[i] - expected[i]).abs()
    if current > difference {
      difference = current
    }
  }
  difference
}

///|
fn brownian_bridge_max_rel_diff(
  actual : Array[Double],
  expected : Array[Double],
) -> Double {
  let mut difference = 0.0
  for i in 0..<actual.length() {
    let current = ((actual[i] - expected[i]) / expected[i]).abs()
    if current > difference {
      difference = current
    }
  }
  difference
}

///|
fn brownian_bridge_max_matrix_abs_diff(
  actual : @linear_algebra.Matrix,
  expected : @linear_algebra.Matrix,
  dimension : Int32,
) -> Double {
  let mut difference = 0.0
  for i in 0..<dimension {
    for j in 0..<dimension {
      let current = (actual[(i, j)] - expected[(i, j)]).abs()
      if current > difference {
        difference = current
      }
    }
  }
  difference
}

///|
fn brownian_bridge_max_matrix_rel_diff(
  actual : @linear_algebra.Matrix,
  expected : @linear_algebra.Matrix,
  dimension : Int32,
) -> Double {
  let mut difference = 0.0
  for i in 0..<dimension {
    for j in 0..<dimension {
      let current = ((actual[(i, j)] - expected[(i, j)]) / expected[(i, j)]).abs()
      if current > difference {
        difference = current
      }
    }
  }
  difference
}
