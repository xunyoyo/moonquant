// Ported from QuantLib v1.44 ql/models/marketmodels/callability/triggeredswapexercise.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/triggeredswapexercise.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
pub struct TriggeredSwapExercise {
  priv rate_times : Array[Double]
  priv exercise_times : Array[Double]
  priv strikes : Array[Double]
  priv mut current_step : Int32
  priv rate_index : Array[Int32]
  priv evolution : @marketmodels.EvolutionDescription
}

///|
pub fn TriggeredSwapExercise::new(
  rate_times : Array[Double],
  exercise_times : Array[Double],
  strikes : Array[Double],
) -> Self raise @base.QlError {
  let rate_index = Array::make(exercise_times.length(), 0)
  let mut j = 0
  for i = 0; i < exercise_times.length(); i = i + 1 {
    while j < rate_times.length() && rate_times[j] < exercise_times[i] {
      j = j + 1
    }
    rate_index[i] = j
  }
  {
    rate_times: rate_times.copy(),
    exercise_times: exercise_times.copy(),
    strikes: strikes.copy(),
    current_step: 0,
    rate_index,
    evolution: @marketmodels.EvolutionDescription::new(
      rate_times[:],
      evolution_times=exercise_times[:],
    ),
  }
}

///|
pub fn TriggeredSwapExercise::number_of_exercises(self : Self) -> Int32 {
  self.exercise_times.length()
}

///|
pub fn TriggeredSwapExercise::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  clone_callability_evolution(self.evolution)
}

///|
pub fn TriggeredSwapExercise::next_step(
  self : Self,
  _state : &@marketmodels.CurveState,
) -> Unit {
  self.current_step = self.current_step + 1
}

///|
pub fn TriggeredSwapExercise::reset(self : Self) -> Unit {
  self.current_step = 0
}

///|
pub fn TriggeredSwapExercise::is_exercise_time(self : Self) -> Array[Bool] {
  Array::make(self.number_of_exercises(), true)
}

///|
pub fn TriggeredSwapExercise::values(
  self : Self,
  state : &@marketmodels.CurveState,
  results : Array[Double],
) -> Unit raise @base.QlError {
  let swap_index = self.rate_index[self.current_step - 1]
  results.clear()
  results.push(state.coterminal_swap_rate(swap_index))
}

///|
pub fn TriggeredSwapExercise::number_of_variables(self : Self) -> Array[Int32] {
  Array::make(self.number_of_exercises(), 1)
}

///|
pub fn TriggeredSwapExercise::number_of_parameters(self : Self) -> Array[Int32] {
  Array::make(self.number_of_exercises(), 1)
}

///|
pub fn TriggeredSwapExercise::exercise(
  self : Self,
  _exercise_number : Int32,
  parameters : Array[Double],
  variables : Array[Double],
) -> Bool {
  variables[0] >= parameters[0]
}

///|
pub fn TriggeredSwapExercise::guess(
  self : Self,
  exercise_index : Int32,
  parameters : Array[Double],
) -> Unit {
  parameters.clear()
  parameters.push(self.strikes[exercise_index])
}

///|
pub fn TriggeredSwapExercise::clone(
  self : Self,
) -> &MarketModelParametricExercise {
  let cloned : TriggeredSwapExercise = {
    rate_times: self.rate_times.copy(),
    exercise_times: self.exercise_times.copy(),
    strikes: self.strikes.copy(),
    current_step: self.current_step,
    rate_index: self.rate_index.copy(),
    evolution: clone_callability_evolution(self.evolution),
  }
  cloned as &MarketModelParametricExercise
}

///|
pub impl MarketModelNodeDataProvider for TriggeredSwapExercise with fn number_of_exercises(
  self,
) {
  self.number_of_exercises()
}

///|
pub impl MarketModelNodeDataProvider for TriggeredSwapExercise with fn number_of_data(
  self,
) {
  self.number_of_variables()
}

///|
pub impl MarketModelNodeDataProvider for TriggeredSwapExercise with fn evolution(
  self,
) {
  self.evolution()
}

///|
pub impl MarketModelNodeDataProvider for TriggeredSwapExercise with fn next_step(
  self,
  state,
) {
  self.next_step(state)
}

///|
pub impl MarketModelNodeDataProvider for TriggeredSwapExercise with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl MarketModelNodeDataProvider for TriggeredSwapExercise with fn is_exercise_time(
  self,
) {
  self.is_exercise_time()
}

///|
pub impl MarketModelNodeDataProvider for TriggeredSwapExercise with fn values(
  self,
  state,
  results,
) {
  self.values(state, results)
}

///|
pub impl @montecarlo.ParametricExercise for TriggeredSwapExercise with fn number_of_variables(
  self,
) {
  self.number_of_variables()
}

///|
pub impl @montecarlo.ParametricExercise for TriggeredSwapExercise with fn number_of_parameters(
  self,
) {
  self.number_of_parameters()
}

///|
pub impl @montecarlo.ParametricExercise for TriggeredSwapExercise with fn exercise(
  self,
  exercise_number,
  parameters,
  variables,
) {
  self.exercise(exercise_number, parameters, variables)
}

///|
pub impl @montecarlo.ParametricExercise for TriggeredSwapExercise with fn guess(
  self,
  exercise_number,
  parameters,
) {
  self.guess(exercise_number, parameters)
}

///|
pub impl MarketModelParametricExercise for TriggeredSwapExercise with fn number_of_data_impl(
  self,
) {
  self.number_of_variables()
}

///|
pub impl MarketModelParametricExercise for TriggeredSwapExercise with fn clone(
  self,
) {
  self.clone()
}
