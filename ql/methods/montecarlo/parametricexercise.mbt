// Ported from QuantLib v1.44 ql/methods/montecarlo/parametricexercise.hpp.
// Ported from QuantLib v1.44 ql/methods/montecarlo/parametricexercise.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
/// Interface for parameterized early-exercise decisions.
pub(open) trait ParametricExercise {
  fn number_of_variables(Self) -> Array[Int32]
  fn number_of_parameters(Self) -> Array[Int32]
  fn exercise(Self, Int32, Array[Double], Array[Double]) -> Bool raise @base.QlError
  fn guess(Self, Int32, Array[Double]) -> Unit raise @base.QlError
}

///|
struct ParametricValueEstimate {
  simulation_data : Array[NodeData]
  exercise : &ParametricExercise
  exercise_index : Int32
}

///|
impl @optimization.CostFunction for ParametricValueEstimate with fn value(
  self,
  parameters,
) {
  let mut sum = 0.0
  let mut count = 0
  for node in self.simulation_data {
    if node.is_valid {
      count += 1
      if self.exercise.exercise(
          self.exercise_index,
          Array::from_iter(parameters.iter()),
          node.values,
        ) {
        sum += node.exercise_value
      } else {
        sum += node.cumulated_cash_flows
      }
    }
  }
  @base.ql_require(count > 0, "no valid paths")
  -sum / count.to_double()
}

///|
impl @optimization.CostFunction for ParametricValueEstimate with fn values(_, _) {
  @base.ql_fail("values method not implemented")
}

///|
/// Optimizes exercise parameters backward and returns the biased estimate.
pub fn generic_early_exercise_optimization(
  simulation_data : Array[Array[NodeData]],
  exercise : &ParametricExercise,
  parameters : Array[Array[Double]],
  end_criteria : @optimization.EndCriteria,
  optimization_method : &@optimization.OptimizationMethod,
) -> Double raise {
  let steps = simulation_data.length()
  @base.ql_require(steps > 0, "simulation data must contain an initial step")
  parameters.resize(steps - 1, [])

  for i = steps - 1; i != 0; i = i - 1 {
    let exercise_data = simulation_data[i]
    let parameter_count = exercise.number_of_parameters()[i - 1]
    parameters[i - 1].resize(parameter_count, 0.0)
    @base.ql_require(exercise_data.any(node => node.is_valid), "no valid paths")
    exercise.guess(i - 1, parameters[i - 1])

    let cost = ParametricValueEstimate::{
      simulation_data: exercise_data,
      exercise,
      exercise_index: i - 1,
    }
    let initial_guess = @linear_algebra.QlArray::from_iter(
      parameters[i - 1].iter(),
    )
    let problem = @optimization.Problem::new(
      cost,
      @optimization.NoConstraint::new(),
      initial_value=initial_guess,
    )
    ignore(
      @optimization.OptimizationMethod::minimize(
        optimization_method, problem, end_criteria,
      ),
    )
    let result = problem.current_value()
    parameters[i - 1] = Array::from_iter(result.iter())

    let previous_data = simulation_data[i - 1]
    for j in 0..<previous_data.length() {
      if exercise_data[j].is_valid {
        let value = if exercise.exercise(
            i - 1,
            parameters[i - 1],
            exercise_data[j].values,
          ) {
          exercise_data[j].exercise_value
        } else {
          exercise_data[j].cumulated_cash_flows
        }
        previous_data[j].cumulated_cash_flows += value
      }
    }
  }

  let initial_data = simulation_data[0]
  let mut sum = 0.0
  for node in initial_data {
    sum += node.cumulated_cash_flows
  }
  sum / initial_data.length().to_double()
}
