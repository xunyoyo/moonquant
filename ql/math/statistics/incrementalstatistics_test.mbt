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
