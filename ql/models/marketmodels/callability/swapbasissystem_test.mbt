///|
fn change_evolution_snapshot(grid : @marketmodels.EvolutionDescription) -> Unit {
  grid.evolution_times[0] = 1.0
  grid.rate_times[0] = 1.0
  grid.relevance_rates[0] = (1, 1)
  grid.first_alive_rate[0] = 1
  grid.rate_taus[0] = 0.0
}

///|
fn assert_original_grid(
  provider : &@callability.MarketModelNodeDataProvider,
) -> Unit raise {
  let grid = provider.evolution()
  assert_eq(grid.evolution_times, [0.5, 1.0])
  assert_eq(grid.rate_times, [0.5, 1.0, 1.5])
  assert_eq(grid.relevance_rates, [(0, 2), (0, 2)])
  assert_eq(grid.first_alive_rate, [0, 1])
  assert_eq(grid.rate_taus, [0.5, 0.5])
}

///|
test "basis evolution snapshots remain independent through strategy clones" {
  let rates = [0.5, 1.0, 1.5]
  let times = [0.5, 1.0]
  let swap = @callability.SwapBasisSystem::new(rates, times)
  let forward = @callability.SwapForwardBasisSystem::new(rates, times)
  change_evolution_snapshot(swap.evolution())
  change_evolution_snapshot(forward.evolution())
  assert_original_grid(swap.clone())
  assert_original_grid(forward.clone())
  let bases : Array[&@callability.MarketModelBasisSystem] = [swap, forward]
  for basis in bases {
    let grid = @callability.MarketModelNodeDataProvider::evolution(basis)
    let rebate = @callability.NothingExerciseValue::new(rates)
    let ls = @callability.LongstaffSchwartzExerciseStrategy::new(
      basis,
      [[0.0], [1.0]],
      grid,
      [2, 2],
      rebate,
      rebate,
    )
    change_evolution_snapshot(grid)
    assert_original_grid(basis)
    assert_original_grid(basis.clone())
    let state : ZeroRateCurveState = {
      base: @marketmodels.CurveStateBase::new(rates),
    }
    let wrapped = ls.as_exercise_strategy().clone()
    let direct = ls.clone()
    assert_eq(direct.relevant_times(), times)
    assert_eq(wrapped.relevant_times(), times)
    direct.next_step(state)
    assert_true(direct.exercise(state))
    direct.next_step(state)
    assert_false(direct.exercise(state))
    wrapped.next_step(state)
    assert_true(wrapped.exercise(state))
    ls.next_step(state)
    assert_true(ls.exercise(state))
  }
}

///|
test "trigger evolution snapshots remain independent through adapter clones" {
  let rates = [0.5, 1.0, 1.5]
  let times = [0.5, 1.0]
  let trigger = @callability.TriggeredSwapExercise::new(rates, times, [
    0.0, 0.01,
  ])
  let adapter = @callability.ParametricExerciseAdapter::new(trigger, [
    [0.0],
    [0.01],
  ])
  change_evolution_snapshot(trigger.evolution())
  assert_original_grid(trigger.clone())
  let exercise : &@callability.MarketModelParametricExercise = trigger
  change_evolution_snapshot(
    @callability.MarketModelNodeDataProvider::evolution(exercise),
  )
  assert_original_grid(exercise)
  assert_original_grid(exercise.clone())
  let direct = adapter.clone()
  let wrapped = adapter.as_exercise_strategy().clone()
  assert_eq(adapter.relevant_times(), times)
  assert_eq(direct.relevant_times(), times)
  assert_eq(wrapped.relevant_times(), times)
  let state : ZeroRateCurveState = {
    base: @marketmodels.CurveStateBase::new(rates),
  }
  direct.next_step(state)
  assert_true(direct.exercise(state))
  direct.next_step(state)
  assert_false(direct.exercise(state))
  wrapped.next_step(state)
  assert_true(wrapped.exercise(state))
  adapter.next_step(state)
  assert_true(adapter.exercise(state))
}
