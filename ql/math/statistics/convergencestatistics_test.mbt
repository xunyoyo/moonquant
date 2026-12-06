///|
struct ChangingSamplingRule {
  mut initial_calls : Int32
}

///|
impl @statistics.ConvergenceSamplingRule for ChangingSamplingRule with fn initial_samples(
  self,
) {
  self.initial_calls = self.initial_calls + 1
  if self.initial_calls == 1 {
    1
  } else {
    2
  }
}

///|
impl @statistics.ConvergenceSamplingRule for ChangingSamplingRule with fn next_samples(
  _self,
  current,
) {
  current + 1
}

///|
test "constructor calls stateful sampling rule once" {
  let base = @statistics.GeneralStatistics::new()
  let rule = ChangingSamplingRule::{ initial_calls: 0, }
  let statistics = @statistics.ConvergenceStatistics::new(base, rule)
  statistics.add(8.0)
  assert_eq(statistics.convergence_table(), [(1, 8.0)])
}

///|
test "convergence statistics forwards base inspectors" {
  let base = @statistics.GeneralStatistics::new()
  let statistics = @statistics.ConvergenceStatistics::with_doubling_steps(base)
  statistics.add_sequence([2.0, 4.0, 6.0])
  assert_eq(statistics.samples(), 3)
  assert_eq(statistics.weight_sum(), 3.0)
  assert_eq(statistics.mean(), 4.0)
  assert_eq(statistics.convergence_table(), [(1, 2.0), (3, 4.0)])

  let incremental = @statistics.IncrementalStatistics::new()
  let incremental_convergence = @statistics.ConvergenceStatistics::with_doubling_steps(
    incremental,
  )
  incremental_convergence.add_sequence([2.0, 4.0, 6.0])
  assert_eq(incremental_convergence.mean(), 4.0)
  assert_eq(incremental_convergence.samples(), 3)
  assert_eq(incremental_convergence.weight_sum(), 3.0)
  assert_eq(incremental_convergence.variance(), 4.0)
  assert_eq(incremental_convergence.base_statistics().variance(), 4.0)

  incremental_convergence.reset()
  assert_eq(incremental_convergence.samples(), 0)
  assert_eq(incremental_convergence.convergence_table(), [])
}
