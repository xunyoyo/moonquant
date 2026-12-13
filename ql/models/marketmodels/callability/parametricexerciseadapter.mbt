// Ported from QuantLib v1.44 ql/models/marketmodels/callability/parametricexerciseadapter.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/parametricexerciseadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
pub struct ParametricExerciseAdapter {
  priv exercise : &MarketModelParametricExercise
  priv parameters : Array[Array[Double]]
  priv exercise_times : Array[Double]
  priv mut current_step : Int32
  priv mut current_exercise : Int32
  priv is_exercise_time : Array[Bool]
  priv number_of_variables : Array[Int32]
  priv mut variables : Array[Double]
}

///|
pub fn ParametricExerciseAdapter::new(
  exercise : &MarketModelParametricExercise,
  parameters : Array[Array[Double]],
) -> Self {
  let owned_exercise = MarketModelParametricExercise::clone(exercise)
  let is_exercise_time = MarketModelNodeDataProvider::is_exercise_time(exercise).copy()
  let evolution_times = MarketModelNodeDataProvider::evolution(owned_exercise).evolution_times()
  let exercise_times = []
  for i = 0; i < evolution_times.length(); i = i + 1 {
    if is_exercise_time[i] {
      exercise_times.push(evolution_times[i])
    }
  }
  {
    exercise: owned_exercise,
    parameters: parameters.map(fn(row) { row.copy() }),
    exercise_times,
    current_step: 0,
    current_exercise: 0,
    is_exercise_time,
    number_of_variables: @montecarlo.ParametricExercise::number_of_variables(
      exercise,
    ).copy(),
    variables: [],
  }
}

///|
pub fn ParametricExerciseAdapter::exercise_times(self : Self) -> Array[Double] {
  self.exercise_times.copy()
}

///|
pub fn ParametricExerciseAdapter::relevant_times(self : Self) -> Array[Double] {
  MarketModelNodeDataProvider::evolution(self.exercise).evolution_times()
}

///|
pub fn ParametricExerciseAdapter::reset(self : Self) -> Unit {
  MarketModelNodeDataProvider::reset(self.exercise)
  self.current_step = 0
  self.current_exercise = 0
}

///|
pub fn ParametricExerciseAdapter::next_step(
  self : Self,
  state : &@marketmodels.CurveState,
) -> Unit raise @base.QlError {
  MarketModelNodeDataProvider::next_step(self.exercise, state)
  if self.is_exercise_time[self.current_step] {
    self.current_exercise += 1
  }
  self.current_step += 1
}

///|
pub fn ParametricExerciseAdapter::exercise(
  self : Self,
  state : &@marketmodels.CurveState,
) -> Bool raise @base.QlError {
  let index = self.current_exercise - 1
  self.variables = Array::make(self.number_of_variables[index], 0.0)
  MarketModelNodeDataProvider::values(self.exercise, state, self.variables)
  @montecarlo.ParametricExercise::exercise(
    self.exercise,
    index,
    self.parameters[index],
    self.variables,
  )
}

///|
pub fn ParametricExerciseAdapter::clone(self : Self) -> Self {
  {
    exercise: MarketModelParametricExercise::clone(self.exercise),
    parameters: self.parameters.map(fn(parameters) { parameters.copy() }),
    exercise_times: self.exercise_times.copy(),
    current_step: self.current_step,
    current_exercise: self.current_exercise,
    is_exercise_time: self.is_exercise_time.copy(),
    number_of_variables: self.number_of_variables.copy(),
    variables: self.variables.copy(),
  }
}

///|
pub fn ParametricExerciseAdapter::as_exercise_strategy(
  self : Self,
) -> @montecarlo.ExerciseStrategy[&@marketmodels.CurveState] {
  @montecarlo.ExerciseStrategy::new(
    exercise_times=fn() { self.exercise_times() },
    relevant_times=fn() { self.relevant_times() },
    reset=fn() { self.reset() },
    exercise=fn(state) raise { self.exercise(state) },
    next_step=fn(state) raise { self.next_step(state) },
    clone=fn() { self.clone().as_exercise_strategy() },
  )
}
