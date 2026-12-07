///|
struct ThresholdExercise {}

///|
impl ParametricExercise for ThresholdExercise with fn number_of_variables(_) {
  [1]
}

///|
impl ParametricExercise for ThresholdExercise with fn number_of_parameters(_) {
  [2]
}

///|
impl ParametricExercise for ThresholdExercise with fn exercise(
  _,
  _,
  parameters,
  _,
) {
  parameters[0] >= 2.0
}

///|
impl ParametricExercise for ThresholdExercise with fn guess(_, _, parameters) {
  parameters[1] = 1.0
}

///|
struct PreserveInitialParameters {}

///|
impl @optimization.OptimizationMethod for PreserveInitialParameters with fn minimize(
  _,
  problem,
  _,
) {
  problem.set_function_value(problem.value(problem.current_value()))
  @optimization.Type::StationaryPoint
}

///|
test "generic early exercise keeps existing parameter guesses" {
  let initial = NodeData::new(0.0, 0.0, [], 0.0, true)
  let at_exercise = NodeData::new(10.0, 2.0, [1.0], 0.0, true)
  let simulation_data = [[initial], [at_exercise]]
  let parameters = [[3.0, 0.0]]
  let method : &@optimization.OptimizationMethod = PreserveInitialParameters::{
  }
  let criteria = @optimization.EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)

  let estimate = generic_early_exercise_optimization(
    simulation_data,
    ThresholdExercise::{ },
    parameters,
    criteria,
    method,
  )

  assert_eq(estimate, 10.0)
  assert_eq(parameters[0][0], 3.0)
  assert_eq(parameters[0][1], 1.0)
}

///|
test "generic early exercise resizes parameters before rejecting invalid paths" {
  let initial = NodeData::new(0.0, 0.0, [], 0.0, true)
  let invalid = NodeData::new(10.0, 2.0, [1.0], 0.0, false)
  let simulation_data = [[initial], [invalid]]
  let parameters = [[3.0]]
  let method : &@optimization.OptimizationMethod = PreserveInitialParameters::{
  }
  let criteria = @optimization.EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)

  let rejected = try {
    ignore(
      generic_early_exercise_optimization(
        simulation_data,
        ThresholdExercise::{ },
        parameters,
        criteria,
        method,
      ),
    )
    false
  } catch {
    _ => true
  }

  assert_true(rejected)
  assert_eq(parameters[0].length(), 2)
  assert_eq(parameters[0][0], 3.0)
  assert_eq(parameters[0][1], 0.0)
}
