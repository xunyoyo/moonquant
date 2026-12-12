///|
priv struct ExerciseValueFixture {
  description : @marketmodels.EvolutionDescription
  cash_flow_times : Array[Double]
  exercise_times : Array[Bool]
  mut steps : Int32
}

///|
fn ExerciseValueFixture::new(
  exercise_times : Array[Bool],
) -> Self raise @base.QlError {
  {
    description: @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5, 2.0], evolution_times=[
      0.25, 0.75, 1.0,
    ]),
    cash_flow_times: [0.75, 1.25],
    exercise_times,
    steps: 0,
  }
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn number_of_exercises(
  self,
) {
  self.exercise_times.iter().filter(time => time).count()
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn evolution(
  self,
) {
  self.description
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn possible_cash_flow_times(
  self,
) {
  self.cash_flow_times
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn next_step(
  self,
  _state,
) {
  self.steps += 1
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn reset(
  self,
) {
  self.steps = 0
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn is_exercise_time(
  self,
) {
  self.exercise_times
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn value(
  self,
  _state,
) {
  @marketmodels.CashFlow::new(1, self.steps.to_double())
}

///|
impl @callability.MarketModelExerciseValue for ExerciseValueFixture with fn clone(
  self,
) {
  let cloned = {
    ..self,
    cash_flow_times: self.cash_flow_times.copy(),
    exercise_times: self.exercise_times.copy(),
  }
  cloned as &@callability.MarketModelExerciseValue
}

///|
test "ExerciseAdapter preserves multi-step dispatch and writes only the first cash flow" {
  let exercise = ExerciseValueFixture::new([false, true, false])
  let adapter = @multistep.ExerciseAdapter::new(exercise, number_of_products=2)
  let multi_step : &@products.MultiProductMultiStep = adapter
  let product : &@marketmodels.MarketModelMultiProduct = multi_step
  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0, 1.5, 2.0])
  let counts = [7, 8, 9]
  let sentinel = @marketmodels.CashFlow::new(0, -1.0)
  let flows = [[sentinel], [sentinel]]

  assert_eq(product.number_of_products(), 2)
  assert_eq(product.max_number_of_cash_flows_per_product_per_step(), 1)
  assert_eq(product.suggested_numeraires(), [1, 2, 3])
  assert_eq(product.evolution().evolution_times(), [0.25, 0.75, 1.0])
  assert_eq(product.possible_cash_flow_times(), [0.75, 1.25])

  // The adapter stores a copy of the original exercise mask.
  exercise.exercise_times[0] = true
  exercise.exercise_times[1] = false
  assert_false(product.next_time_step(state, counts, flows))
  assert_eq(counts, [0, 0, 0])
  assert_eq(flows[0][0].amount(), -1.0)
  assert_true(product.next_time_step(state, counts, flows))
  assert_eq(counts, [1, 0, 0])
  assert_eq(flows[0][0].time_index(), 1)
  assert_eq(flows[0][0].amount(), 2.0)
  assert_eq(flows[1][0].amount(), -1.0)
  assert_eq(exercise.steps, 0)
}

///|
test "ExerciseAdapter clones the active step and resets each path independently" {
  let adapter = @multistep.ExerciseAdapter::new(
    ExerciseValueFixture::new([false, true, false]),
  )
  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0, 1.5, 2.0])
  let counts = [0]
  let flows = [[@marketmodels.CashFlow::new(0, 0.0)]]

  assert_eq(adapter.number_of_products(), 1)
  let times = adapter.possible_cash_flow_times()
  times[0] = 9.0
  assert_eq(adapter.possible_cash_flow_times(), [0.75, 1.25])
  let evolution = adapter.evolution()
  evolution.evolution_times[0] = 9.0
  assert_eq(adapter.evolution().evolution_times(), [0.25, 0.75, 1.0])

  assert_false(adapter.next_time_step(state, counts, flows))
  let exercise_snapshot = adapter.exercise_value()
  assert_eq(exercise_snapshot.value(state).amount(), 1.0)
  exercise_snapshot.reset()
  let cloned = adapter.clone()
  adapter.reset()
  assert_true(cloned.next_time_step(state, counts, flows))
  assert_eq(flows[0][0].amount(), 2.0)
  assert_false(adapter.next_time_step(state, counts, flows))
  assert_true(adapter.next_time_step(state, counts, flows))
  assert_eq(flows[0][0].amount(), 2.0)
}

///|
test "ExerciseAdapter finishes on the final non-exercise step" {
  let adapter = @multistep.ExerciseAdapter::new(
    ExerciseValueFixture::new([false, false, false]),
  )
  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0, 1.5, 2.0])
  let counts = [5]
  let flows : Array[Array[@marketmodels.CashFlow]] = []

  assert_false(adapter.next_time_step(state, counts, flows))
  assert_false(adapter.next_time_step(state, counts, flows))
  assert_true(adapter.next_time_step(state, counts, flows))
  assert_eq(counts, [0])
  assert_eq(adapter.exercise_value().value(state).amount(), 3.0)
  let after_end = Ok(adapter.next_time_step(state, counts, flows)) catch {
    error => Err(error)
  }
  assert_true(after_end is Err(@base.QlError::Requirement(_)))
}

///|
test "ExerciseAdapter reports missing exercise cash flow buffers" {
  let adapter = @multistep.ExerciseAdapter::new(
    ExerciseValueFixture::new([true, false, false]),
  )
  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0, 1.5, 2.0])
  let flows = [[@marketmodels.CashFlow::new(0, 0.0)]]
  let missing_count = Ok(adapter.next_time_step(state, [], flows)) catch {
    error => Err(error)
  }
  assert_true(missing_count is Err(@base.QlError::Requirement(_)))

  adapter.reset()
  let counts = [5]
  let missing_flow = Ok(adapter.next_time_step(state, counts, [[]])) catch {
    error => Err(error)
  }
  assert_true(missing_flow is Err(@base.QlError::Requirement(_)))
  assert_eq(counts, [0])
}
