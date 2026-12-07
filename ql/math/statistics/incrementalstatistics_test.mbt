///|
test "incremental weighted moments and downside statistics" {
  let statistics = @statistics.IncrementalStatistics::new()
  statistics.add_sequence([-1.0, -3.0, 2.0], weights=[1.0, 3.0, 1.0])
  assert_eq(statistics.samples(), 3)
  assert_eq(statistics.weight_sum(), 5.0)
  assert_eq(statistics.mean(), -1.6)
  assert_eq(statistics.downside_samples(), 2)
  assert_eq(statistics.downside_weight_sum(), 4.0)
  assert_eq(statistics.downside_variance(), 14.0)
}

///|
test "incremental weighted moments agree with stored-sample statistics" {
  let values = [-4.0, -1.0, 2.0, 5.0]
  let weights = [1.0, 2.0, 1.0, 3.0]
  let full = @statistics.GeneralStatistics::new()
  let incremental = @statistics.IncrementalStatistics::new()
  full.add_sequence(values, weights~)
  incremental.add_sequence(values, weights~)

  assert_eq(incremental.samples(), full.samples())
  assert_eq(incremental.weight_sum(), full.weight_sum())
  assert_true((incremental.mean() - full.mean()).abs() < 1.0e-14)
  assert_true((incremental.variance() - full.variance()).abs() < 1.0e-12)
  assert_true((incremental.skewness() - full.skewness()).abs() < 1.0e-12)
  assert_true((incremental.kurtosis() - full.kurtosis()).abs() < 1.0e-12)
  assert_eq(incremental.min(), full.min())
  assert_eq(incremental.max(), full.max())
  assert_eq(incremental.downside_samples(), 2)
  assert_eq(incremental.downside_weight_sum(), 3.0)
  assert_eq(incremental.downside_variance(), 12.0)
}

///|
test "incremental variance retains NaN from an initial zero weight" {
  for use_batch in [false, true] {
    let stats = @statistics.IncrementalStatistics::new()
    if use_batch {
      stats.add_sequence([0.0, -1.0, -3.0], weights=[0.0, 1.0, 1.0])
    } else {
      stats.add(0.0, weight=0.0)
      stats.add(-1.0)
      stats.add(-3.0)
    }
    assert_eq(stats.samples(), 3)
    assert_eq(stats.weight_sum(), 2.0)
    assert_eq(stats.mean(), -2.0)
    assert_true(stats.variance().is_nan())
    assert_true(stats.standard_deviation().is_nan())
    assert_true(stats.error_estimate().is_nan())

    stats.reset()
    stats.add_sequence([-1.0, 0.0, -3.0], weights=[1.0, 0.0, 1.0])
    assert_eq(stats.samples(), 3)
    assert_eq(stats.variance(), 1.5)
  }
}

///|
test "convergence statistics retain the initial-zero-weight variance" {
  for use_batch in [false, true] {
    let stats = @statistics.ConvergenceStatistics::with_doubling_steps(
      @statistics.IncrementalStatistics::new(),
    )
    // The default first checkpoint queries the mean after storing the sample.
    let first = Ok(stats.add(0.0, weight=0.0)) catch { error => Err(error) }
    assert_true(first is Err(@base.Requirement(_)))
    if use_batch {
      stats.add_sequence([-1.0, -3.0], weights=[1.0, 1.0])
    } else {
      stats.add(-1.0)
      stats.add(-3.0)
    }
    assert_eq(stats.samples(), 3)
    assert_true(stats.variance().is_nan())
    assert_true(stats.standard_deviation().is_nan())
    assert_true(stats.error_estimate().is_nan())
  }
}

///|
test "Gaussian statistics pass an initial-zero-weight NaN to normal distributions" {
  for use_batch in [false, true] {
    let stats = @statistics.GenericGaussianStatistics::with_statistics(
      @statistics.IncrementalStatistics::new(),
    )
    if use_batch {
      stats.add_sequence([0.0, -1.0, -3.0], weights=[0.0, 1.0, 1.0])
    } else {
      stats.add(0.0, weight=0.0)
      stats.add(-1.0)
      stats.add(-3.0)
    }
    assert_true(stats.variance().is_nan())
    assert_true(stats.standard_deviation().is_nan())
    assert_true(stats.error_estimate().is_nan())
    let metrics : Array[() -> Double raise] = [
      () => stats.gaussianPercentile(0.95),
      () => stats.gaussianTopPercentile(0.95),
      () => stats.gaussianPotentialUpside(0.95),
      () => stats.gaussianValueAtRisk(0.95),
      () => stats.gaussianExpectedShortfall(0.95),
      () => stats.gaussianShortfall(0.0),
      () => stats.gaussianAverageShortfall(0.0),
      () => stats.gaussianRegret(0.0),
      () => stats.gaussianDownsideVariance(),
      () => stats.gaussianDownsideDeviation(),
    ]
    for metric in metrics {
      let result = Ok(metric()) catch { error => Err(error) }
      assert_true(
        result is Err(@base.Requirement(message)) &&
        message.has_prefix("sigma must be greater than 0.0"),
      )
    }
  }
}
