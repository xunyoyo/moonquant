///|
fn check_first_exercise(
  adapter : @callability.ParametricExerciseAdapter,
) -> Unit raise {
  let state : ZeroRateCurveState = {
    base: @marketmodels.CurveStateBase::new([0.5, 1.0, 1.5]),
  }
  assert_eq(adapter.exercise_times(), [0.5, 1.0])
  adapter.next_step(state)
  assert_true(adapter.exercise(state))

  let strategy = adapter.as_exercise_strategy()
  strategy.reset()
  assert_eq(strategy.exercise_times(), [0.5, 1.0])
  strategy.next_step(state)
  assert_true(strategy.exercise(state))
}

///|
test "adapter keeps the first exercise date after the provider changes its flag" {
  let provider = parametric_provider_fixture([1, 1])
  let adapter = @callability.ParametricExerciseAdapter::new(provider, [
    [1.0],
    [2.0],
  ])
  provider.flags[0] = false
  check_first_exercise(adapter)
}

///|
test "adapter keeps the first variable buffer size after the provider changes its count" {
  let provider = parametric_provider_fixture([1, 1])
  let adapter = @callability.ParametricExerciseAdapter::new(provider, [
    [1.0],
    [2.0],
  ])
  provider.variable_counts[0] = 0
  check_first_exercise(adapter)
}
