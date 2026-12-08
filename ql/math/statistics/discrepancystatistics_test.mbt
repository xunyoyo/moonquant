// Ported from QuantLib v1.44 test-suite/lowdiscrepancysequences.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
test "discrepancystatistics::single sample discrepancy" {
  let stats = @statistics.DiscrepancyStatistics::new(2)
  stats.add([0.25, 0.5])
  @testkit.assert_golden(
    stats.discrepancy(),
    0.366808684618,
    atol=1.0e-12,
    rtol=0.0,
  )
  assert_eq(stats.samples(), 1)
  assert_eq(stats.mean(), [0.25, 0.5])
}

///|
test "discrepancystatistics::reset retains current dimension" {
  let stats = @statistics.DiscrepancyStatistics::new(2)
  stats.add([0.25, 0.5])
  stats.reset()
  assert_eq(stats.size(), 2)
  assert_eq(stats.samples(), 0)
  stats.add([0.5, 0.25])
  @testkit.assert_golden(
    stats.discrepancy(),
    0.366808684618,
    atol=1.0e-12,
    rtol=0.0,
  )
}

///|
test "discrepancystatistics::dimension one is rejected" {
  let rejected = try {
    let _ = @statistics.DiscrepancyStatistics::new(1)
    false
  } catch {
    @base.QlError::Requirement(_) => true
    _ => false
  }
  assert_true(rejected)
}

///|
test "discrepancystatistics::zero dimension keeps the original coefficient" {
  let expected = 0.3535533905932738

  let constructed = @statistics.DiscrepancyStatistics::new(0)
  constructed.add([0.5, 0.5])
  @testkit.assert_golden(
    constructed.discrepancy(),
    expected,
    atol=1.0e-12,
    rtol=0.0,
  )

  let reset_default = @statistics.DiscrepancyStatistics::new(0)
  reset_default.reset()
  reset_default.add([0.5, 0.5])
  @testkit.assert_golden(
    reset_default.discrepancy(),
    expected,
    atol=1.0e-12,
    rtol=0.0,
  )

  let reset_zero = @statistics.DiscrepancyStatistics::new(0)
  reset_zero.reset(dimension=0)
  reset_zero.add_from_iter([0.5, 0.5].iter())
  @testkit.assert_golden(
    reset_zero.discrepancy(),
    expected,
    atol=1.0e-12,
    rtol=0.0,
  )
}

///|
test "discrepancystatistics::sequence statistics API is forwarded" {
  let stats = @statistics.DiscrepancyStatistics::new(2)
  stats.add_sequence([[0.25, 0.5], [0.75, 0.5]])
  assert_eq(stats.mean(), [0.5, 0.5])
  assert_eq(stats.variance(), [0.125, 0.0])
  assert_eq(stats.weightSum(), 2.0)
  assert_eq(stats.error_estimate().length(), 2)
  assert_eq(stats.covariance()[(0, 0)], 0.125)
  assert_eq(stats.correlation()[(1, 1)], 1.0)
}
