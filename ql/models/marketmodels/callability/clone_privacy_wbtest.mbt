///|
fn clone_evolution_fixture() -> @marketmodels.EvolutionDescription {
  try! @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5], evolution_times=[
    0.5, 1.0,
  ])
}

///|
test "basis system clone reset leaves source state unchanged" {
  let basis : SwapBasisSystem = {
    rate_times: [0.5, 1.0, 1.5],
    exercise_times: [0.5, 1.0],
    current_index: 4,
    rate_index: [0, 1],
    evolution: clone_evolution_fixture(),
  }
  let cloned = MarketModelBasisSystem::clone(basis)
  MarketModelNodeDataProvider::reset(cloned)
  assert_eq(basis.current_index, 4)
  let cloned_evolution = MarketModelNodeDataProvider::evolution(cloned)
  cloned_evolution.evolution_times[0] = 0.75
  assert_eq(basis.evolution.evolution_times[0], 0.5)
}

///|
test "forward basis system clone reset leaves source state unchanged" {
  let basis : SwapForwardBasisSystem = {
    rate_times: [0.5, 1.0, 1.5],
    exercise_times: [0.5, 1.0],
    current_index: 4,
    rate_index: [0, 1],
    evolution: clone_evolution_fixture(),
  }
  let cloned = MarketModelBasisSystem::clone(basis)
  MarketModelNodeDataProvider::reset(cloned)
  assert_eq(basis.current_index, 4)
  let cloned_evolution = MarketModelNodeDataProvider::evolution(cloned)
  cloned_evolution.evolution_times[0] = 0.75
  assert_eq(basis.evolution.evolution_times[0], 0.5)
}

///|
test "triggered exercise and adapter clones have independent state" {
  let exercise : TriggeredSwapExercise = {
    rate_times: [0.5, 1.0, 1.5],
    exercise_times: [0.5, 1.0],
    strikes: [0.03, 0.04],
    current_step: 7,
    rate_index: [0, 1],
    evolution: clone_evolution_fixture(),
  }
  let cloned = MarketModelParametricExercise::clone(exercise)
  MarketModelNodeDataProvider::reset(cloned)
  assert_eq(exercise.current_step, 7)
  let cloned_evolution = MarketModelNodeDataProvider::evolution(cloned)
  cloned_evolution.evolution_times[0] = 0.75
  assert_eq(exercise.evolution.evolution_times[0], 0.5)

  let parametric : &MarketModelParametricExercise = exercise
  let adapter = ParametricExerciseAdapter::new(parametric, [[0.03]])
  let adapter_clone = adapter.clone()
  let strategy_clone = adapter.as_exercise_strategy().clone()
  exercise.evolution.evolution_times[0] = 0.75
  assert_eq(adapter_clone.relevant_times()[0], 0.5)
  assert_eq(strategy_clone.relevant_times()[0], 0.5)
  adapter_clone.reset()
  assert_eq(exercise.current_step, 7)
}
