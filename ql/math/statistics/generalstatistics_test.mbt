///|
test "weighted sequence preserves sample weights and expectation" {
  let statistics = @statistics.GeneralStatistics::new()
  statistics.add_sequence([1.0, 3.0], weights=[1.0, 3.0])
  assert_eq(statistics.samples(), 2)
  assert_eq(statistics.weight_sum(), 4.0)
  assert_eq(statistics.mean(), 2.5)
  assert_eq(statistics.variance(), 1.5)
}

///|
test "percentiles handle empty, singleton, repeated, and weighted samples" {
  let empty = @statistics.GeneralStatistics::new()
  let empty_result : Result[Double, @base.QlError] = Ok(empty.percentile(0.5)) catch {
    error => Err(error)
  }
  assert_true(empty_result is Err(@base.QlError::Requirement(_)))

  let singleton = @statistics.GeneralStatistics::new()
  singleton.add_sequence([7.0])
  assert_eq(singleton.percentile(1.0), 7.0)
  assert_eq(singleton.top_percentile(1.0), 7.0)

  let repeated = @statistics.GeneralStatistics::new()
  repeated.add_sequence([2.0, 2.0, 2.0])
  assert_eq(repeated.percentile(0.5), 2.0)
  assert_eq(repeated.top_percentile(0.5), 2.0)

  let weighted = @statistics.GeneralStatistics::new()
  weighted.add_sequence([0.0, 1.0, 3.0, 5.0], weights=[0.0, 1.0, 2.0, 1.0])
  assert_eq(weighted.percentile(0.25), 1.0)
  assert_eq(weighted.percentile(0.5), 3.0)
  assert_eq(weighted.top_percentile(0.25), 5.0)
  assert_eq(weighted.top_percentile(0.5), 3.0)
}

///|
test "weighted sequence rejects mismatched weights before adding samples" {
  let statistics = @statistics.GeneralStatistics::new()
  let result : Result[Unit, @base.QlError] = Ok(
    statistics.add_sequence([1.0, 2.0], weights=[1.0]),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement(_)))
  assert_eq(statistics.samples(), 0)
}
