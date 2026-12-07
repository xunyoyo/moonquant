// Ported from QuantLib v1.44 test-suite/stats.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2005 Gary Kennedy
// Copyright (C) 2015 Peter Caspers

///|
fn[S : SequenceStatisticsBase] check_sequence(
  stats : GenericSequenceStatistics[S],
  dimension : Int32,
) -> Unit raise {
  let data = [3.0, 4.0, 5.0, 2.0, 3.0, 4.0, 5.0, 6.0, 4.0, 7.0]
  for value in data {
    stats.add(Array::make(dimension, value), weight=1.0)
  }
  assert_eq(stats.size(), dimension)
  assert_eq(stats.samples(), data.length())
  assert_eq(stats.weightSum(), 10.0)
  let minima = stats.min()
  let maxima = stats.max()
  let means = stats.mean()
  let variances = stats.variance()
  let deviations = stats.standardDeviation()
  let skews = stats.skewness()
  let kurtoses = stats.kurtosis()
  for i in 0..<dimension {
    assert_eq(minima[i], 2.0)
    assert_eq(maxima[i], 7.0)
    @testkit.assert_golden(means[i], 4.3, atol=1.0e-9, rtol=0.0)
    @testkit.assert_golden(variances[i], 2.23333333333, atol=1.0e-9, rtol=0.0)
    @testkit.assert_golden(deviations[i], 1.4944341181, atol=1.0e-9, rtol=0.0)
    @testkit.assert_golden(skews[i], 0.359543071407, atol=1.0e-9, rtol=0.0)
    @testkit.assert_golden(kurtoses[i], -0.151799637209, atol=1.0e-9, rtol=0.0)
  }
}

///|
test "stats.cpp::testSequenceStatistics" {
  let dimension = 5
  let incremental : SequenceStatisticsInc = GenericSequenceStatistics::new(
    dimension~,
  )
  check_sequence(incremental, dimension)
  let stats : SequenceStatistics = GenericSequenceStatistics::new(dimension~)
  check_sequence(stats, dimension)
  let covariance = stats.covariance()
  let correlation = stats.correlation()
  for i in 0..<dimension {
    for j in 0..<dimension {
      assert_true((covariance[(i, j)] - 2.23333333333).abs() <= 1.0e-9)
      assert_true((correlation[(i, j)] - 1.0).abs() <= 1.0e-9)
    }
  }

  incremental.reset(dimension~)
  assert_eq(incremental.samples(), 0)
  assert_eq(incremental.size(), dimension)

  let constant : SequenceStatistics = GenericSequenceStatistics::new(
    dimension=2,
  )
  constant.add([9.0, 0.0], weight=0.1)
  constant.add([9.0, 1.0], weight=0.9)
  assert_eq(constant.covariance()[(0, 0)], 0.0)
  let constant_correlation = constant.correlation()
  assert_eq(constant_correlation[(0, 0)], 1.0)
  assert_eq(constant_correlation[(0, 1)], 0.0)
  assert_eq(constant_correlation[(1, 0)], 0.0)

  let fractional_constant : SequenceStatistics = GenericSequenceStatistics::new(
    dimension=2,
  )
  for i in 0..<5 {
    fractional_constant.add([0.3, i.to_double()])
  }
  fractional_constant.add([0.3, 5.0], weight=0.5)
  assert_eq(fractional_constant.covariance()[(0, 0)], 0.0)
  assert_eq(fractional_constant.correlation()[(0, 0)], 1.0)

  let cached : SequenceStatistics = GenericSequenceStatistics::new(dimension=2)
  cached.add([1.0, 2.0])
  cached.add([3.0, 4.0])
  assert_eq(cached.mean(), [2.0, 3.0])
  cached.reset(dimension=2)
  cached.reset()
  assert_eq(cached.mean(), [2.0, 3.0])

  let cached_covariance : SequenceStatistics = GenericSequenceStatistics::new(
    dimension=2,
  )
  cached_covariance.add([1.0, 2.0])
  cached_covariance.add([3.0, 4.0])
  assert_eq(cached_covariance.mean(), [2.0, 3.0])
  cached_covariance.reset(dimension=2)
  cached_covariance.add([1.0, 2.0])
  cached_covariance.add([3.0, 4.0])
  cached_covariance.reset()
  assert_eq(cached_covariance.covariance()[(0, 0)], 2.0)
  assert_eq(cached_covariance.covariance()[(0, 1)], 2.0)
  assert_eq(cached_covariance.covariance()[(1, 0)], 2.0)
  assert_eq(cached_covariance.covariance()[(1, 1)], 2.0)
  let cached_correlation = cached_covariance.correlation()
  assert_eq(cached_correlation[(0, 0)], 2.0)
  assert_eq(cached_correlation[(0, 1)], 2.0)
  assert_eq(cached_correlation[(1, 0)], 2.0)
  assert_eq(cached_correlation[(1, 1)], 2.0)
}

///|
test "sequence incremental statistics retain an initial-zero-weight NaN" {
  for use_iter in [false, true] {
    let stats : SequenceStatisticsInc = GenericSequenceStatistics::new()
    for (value, weight) in [(0.0, 0.0), (-1.0, 1.0), (-3.0, 1.0)] {
      let sample = [value]
      if use_iter {
        stats.add_from_iter(sample.iter(), weight~)
      } else {
        stats.add(sample, weight~)
      }
    }
    assert_eq(stats.samples(), 3)
    assert_eq(stats.weightSum(), 2.0)
    assert_eq(stats.mean(), [-2.0])
    let variance = stats.variance()
    assert_eq(variance.length(), 1)
    assert_true(variance[0].is_nan())
    assert_true(stats.standardDeviation()[0].is_nan())
    assert_true(stats.errorEstimate()[0].is_nan())
    let metrics : Array[() -> Array[Double] raise] = [
      () => stats.gaussianPercentile(0.95),
      () => stats.gaussianPotentialUpside(0.95),
      () => stats.gaussianValueAtRisk(0.95),
      () => stats.gaussianExpectedShortfall(0.95),
      () => stats.gaussianShortfall(0.0),
      () => stats.gaussianAverageShortfall(0.0),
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
