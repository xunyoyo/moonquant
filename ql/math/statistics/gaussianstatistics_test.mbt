///|
test "Gaussian median from incremental statistics" {
  let samples = @statistics.IncrementalStatistics::new()
  samples.add(-1.0)
  samples.add(1.0)
  let gaussian = @statistics.GenericGaussianStatistics::with_statistics(samples)
  assert_eq(gaussian.gaussianPercentile(0.5), 0.0)
  assert_eq(gaussian.downside_samples(), 1)
}

///|
test "Gaussian statistics accept precomputed moments and forward stored sample operations" {
  let moments = @statistics.StatsHolder::new(2.0, 0.5)
  let gaussian = @statistics.GenericGaussianStatistics::with_statistics(moments)
  assert_eq(gaussian.gaussianPercentile(0.5), 2.0)

  let sampled = @statistics.GaussianStatistics::new()
  sampled.add_sequence([1.0, 3.0])
  assert_eq(sampled.gaussianPercentile(0.5), 2.0)
  assert_eq(sampled.percentile(0.5), 1.0)
  assert_eq(sampled.data().length(), 2)
}
