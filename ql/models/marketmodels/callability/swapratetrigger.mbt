// Ported from QuantLib v1.44 ql/models/marketmodels/callability/swapratetrigger.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/swapratetrigger.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct SwapRateTrigger {
  rate_times : Array[Double]
  swap_triggers : Array[Double]
  exercise_times : Array[Double]
  mut current_index : Int32
  rate_index : Array[Int32]
}

///|
pub fn SwapRateTrigger::new(
  rate_times : ArrayView[Double],
  swap_triggers : Array[Double],
  exercise_times : ArrayView[Double],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  @base.ql_require(
    rate_times.length() > 1,
    "Rate times must contain at least two values",
  )
  @marketmodels.checkIncreasingTimes(exercise_times)
  @base.ql_require(
    swap_triggers.length() == exercise_times.length(),
    "swapTriggers/exerciseTimes mismatch",
  )
  let rates = rate_times.to_owned()
  let exercises = exercise_times.to_owned()
  let indices = Array::make(exercises.length(), 0)
  let mut j = 0
  for i in 0..<exercises.length() {
    while j < rates.length() && rates[j] < exercises[i] {
      j += 1
    }
    indices[i] = j
  }
  {
    rate_times: rates,
    swap_triggers,
    exercise_times: exercises,
    current_index: 0,
    rate_index: indices,
  }
}

///|
pub fn SwapRateTrigger::exercise_times(self : Self) -> Array[Double] {
  self.exercise_times.copy()
}

///|
pub fn SwapRateTrigger::relevant_times(self : Self) -> Array[Double] {
  self.exercise_times.copy()
}

///|
pub fn SwapRateTrigger::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn SwapRateTrigger::exercise(
  self : Self,
  current_state : &@marketmodels.CurveState,
) -> Bool raise @base.QlError {
  @base.ql_require(
    self.current_index > 0 && self.current_index <= self.exercise_times.length(),
    "exercise called before nextStep or beyond the exercise schedule",
  )
  let index = self.current_index - 1
  let rate_index = self.rate_index[index]
  let current_swap_rate = current_state.coterminal_swap_rate(rate_index)
  self.swap_triggers[index] < current_swap_rate
}

///|
pub fn SwapRateTrigger::next_step(
  self : Self,
  _current_state : &@marketmodels.CurveState,
) -> Unit {
  self.current_index += 1
}

///|
pub fn SwapRateTrigger::clone(self : Self) -> SwapRateTrigger {
  {
    rate_times: self.rate_times.copy(),
    swap_triggers: self.swap_triggers.copy(),
    exercise_times: self.exercise_times.copy(),
    current_index: self.current_index,
    rate_index: self.rate_index.copy(),
  }
}

///|
pub fn SwapRateTrigger::as_exercise_strategy(
  self : Self,
) -> @montecarlo.ExerciseStrategy[&@marketmodels.CurveState] {
  @montecarlo.ExerciseStrategy::new(
    exercise_times=fn() { self.exercise_times() },
    relevant_times=fn() { self.relevant_times() },
    reset=fn() { self.reset() },
    exercise=fn(state) raise { self.exercise(state) },
    next_step=fn(state) { self.next_step(state) },
    clone=fn() { self.clone().as_exercise_strategy() },
  )
}
