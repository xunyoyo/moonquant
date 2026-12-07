// Ported from QuantLib v1.44 ql/math/statistics/riskstatistics.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
test "weighted empirical risk measures exclude observations at the threshold" {
  let stats = @statistics.RiskStatistics::new()
  stats.add_sequence([-10.0, -5.0, -5.0, -2.0, 0.0, 8.0], weights=[
    1.0, 2.0, 1.0, 3.0, 2.0, 11.0,
  ])
  assert_eq(stats.potentialUpside(0.9), 8.0)
  assert_eq(stats.valueAtRisk(0.9), 5.0)
  assert_eq(stats.expectedShortfall(0.9), 10.0)
  assert_eq(stats.shortfall(-2.0), 0.2)
  assert_eq(stats.averageShortfall(-2.0), 4.25)
  let downside_variance = 4.0 / 3.0 * (187.0 / 7.0)
  assert_eq(stats.downsideVariance(), downside_variance)
  assert_eq(stats.downsideDeviation(), downside_variance.sqrt())
  assert_eq(stats.semiVariance(), stats.regret(57.0 / 20.0))
  assert_eq(stats.semiDeviation(), stats.semiVariance().sqrt())
}

///|
test "empirical risk measures preserve percentile and sample checks" {
  let stats = @statistics.GenericRiskStatistics::with_statistics(
    @statistics.GeneralStatistics::new(),
  )
  let invalid_centile = Ok(stats.expectedShortfall(1.0)) catch {
    error => Err(error)
  }
  assert_true(invalid_centile is Err(@base.Requirement(_)))
  let empty = Ok(stats.expectedShortfall(0.9)) catch { error => Err(error) }
  assert_true(empty is Err(@base.Postcondition("empty sample set")))
  stats.add(-1.0)
  let no_tail = Ok(stats.expectedShortfall(0.9)) catch { error => Err(error) }
  assert_true(no_tail is Err(@base.Postcondition("no data below the target")))
  let insufficient = Ok(stats.downsideVariance()) catch { error => Err(error) }
  assert_true(insufficient is Err(@base.Requirement(_)))
}
