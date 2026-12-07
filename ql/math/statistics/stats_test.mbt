// Ported from QuantLib v1.44 test-suite/stats.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2005 Gary Kennedy
// Copyright (C) 2015 Peter Caspers

///|
fn[S : @statistics.SequenceStatisticsBase] check_scalar(s : S) -> Unit raise {
  for x in [3.0, 4.0, 5.0, 2.0, 3.0, 4.0, 5.0, 6.0, 4.0, 7.0] {
    s.add(x, 1.0)
  }
  assert_eq(s.samples(), 10)
  assert_eq(s.weight_sum(), 10.0)
  assert_eq(s.min(), 2.0)
  assert_eq(s.max(), 7.0)
  @testkit.assert_golden(s.mean(), 4.3, atol=1.0e-9, rtol=0.0)
  @testkit.assert_golden(s.variance(), 2.23333333333, atol=1.0e-9, rtol=0.0)
  @testkit.assert_golden(
    s.standard_deviation(),
    1.4944341181,
    atol=1.0e-9,
    rtol=0.0,
  )
  @testkit.assert_golden(s.skewness(), 0.359543071407, atol=1.0e-9, rtol=0.0)
  @testkit.assert_golden(s.kurtosis(), -0.151799637209, atol=1.0e-9, rtol=0.0)
}

///|
test "stats.cpp::testStatistics" {
  check_scalar(@statistics.IncrementalStatistics::new())
  check_scalar(@statistics.Statistics::new())
}

///|
fn[S : @statistics.ConvergenceStatisticsBase] check_convergence(
  s : S,
) -> Unit raise {
  let stats = @statistics.ConvergenceStatistics::with_doubling_steps(s)
  stats.add_sequence([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0])
  let first = stats.convergence_table()
  assert_eq(first.length(), 3)
  @testkit.assert_golden(first[2].1, 4.0, atol=1.0e-9, rtol=0.0)
  assert_eq(first[2].0, 7)
  stats.reset()
  stats.add_sequence([1.0, 2.0, 3.0, 4.0])
  let second = stats.convergence_table()
  assert_eq(second.length(), 2)
  @testkit.assert_golden(second[1].1, 2.0, atol=1.0e-9, rtol=0.0)
  assert_eq(second[1].0, 3)
}

///|
test "stats.cpp::testConvergenceStatistics" {
  check_convergence(@statistics.IncrementalStatistics::new())
  check_convergence(@statistics.Statistics::new())
}

///|
// MT19937 scalar seeding and midpoint conversion for the stats.cpp fixture.
// The circular buffer advances one word of the recurrence per draw.
fn mt19937_uniforms(seed : UInt32) -> () -> Double {
  let state = FixedArray::make(624, 0U)
  state[0] = seed
  for i in 1..<state.length() {
    let previous = state[i - 1]
    state[i] = 1812433253U * (previous ^ (previous >> 30)) +
      i.reinterpret_as_uint()
  }
  let mut index = 0
  fn() {
    let next_index = (index + 1) % state.length()
    let source_index = (index + 397) % state.length()
    let joined = (state[index] & 0x80000000U) |
      (state[next_index] & 0x7fffffffU)
    let twist = (joined & 1U) * 0x9908b0dfU
    let word = state[source_index] ^ (joined >> 1) ^ twist
    state[index] = word
    index = next_index

    let mut tempered = word ^ (word >> 11)
    tempered = tempered ^ ((tempered << 7) & 0x9d2c5680U)
    tempered = tempered ^ ((tempered << 15) & 0xefc60000U)
    tempered = tempered ^ (tempered >> 18)
    (tempered.to_double() + 0.5) / 4294967296.0
  }
}

///|
test "stats.cpp::testIncrementalStatistics" {
  let uniform = mt19937_uniforms(42U)
  let stat = @statistics.IncrementalStatistics::new()
  for _ in 0..<500000 {
    let x = 2.0 * (uniform() - 0.5) * 1234.0
    stat.add(x, weight=uniform())
  }
  assert_eq(stat.samples(), 500000)
  let mismatches = []
  for
    (actual, expected) in [
      (stat.weight_sum(), 2.5003623600676749e+05),
      (stat.mean(), 4.9122325964293845e-01),
      (stat.variance(), 5.0706503959683329e+05),
      (stat.standard_deviation(), 7.1208499464378076e+02),
      (stat.error_estimate(), 1.0070402569876076e+00),
      (stat.skewness(), -1.7360169326720038e-03),
      (stat.kurtosis(), -1.1990742562085395e+00),
      (stat.min(), -1.2339945045639761e+03),
      (stat.max(), 1.2339958308008499e+03),
      (stat.downside_variance(), 5.0786776146975247e+05),
      (stat.downside_deviation(), 7.1264841364431061e+02),
    ] {
    if !@math.close_enough(actual, expected) {
      mismatches.push("expected \{expected}, got \{actual}")
    }
  }
  assert_true(mismatches.is_empty(), msg=mismatches.join("\n"))
  let inverse = @distributions.InverseCumulativeNormal::new()
  let shifted = @statistics.IncrementalStatistics::new()
  for _ in 0..<500000 {
    shifted.add(inverse.evaluate(uniform()) * 1.0e-1 + 1.0e8)
  }
  @testkit.assert_golden(shifted.variance(), 1.0e-2, atol=1.0e-5, rtol=0.0)
}
