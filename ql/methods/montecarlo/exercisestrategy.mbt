// Ported from QuantLib v1.44 ql/methods/montecarlo/exercisestrategy.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
/// Exercise schedule and state-dependent exercise decision interface.
pub struct ExerciseStrategy[State] {
  priv exercise_times : () -> Array[Double]
  priv relevant_times : () -> Array[Double]
  priv reset : () -> Unit
  priv exercise : (State) -> Bool raise
  priv next_step : (State) -> Unit raise
  priv clone : () -> ExerciseStrategy[State]
}

///|
/// Creates an exercise strategy from its callbacks.
pub fn[State] ExerciseStrategy::new(
  exercise_times~ : () -> Array[Double],
  relevant_times~ : () -> Array[Double],
  reset~ : () -> Unit,
  exercise~ : (State) -> Bool raise,
  next_step~ : (State) -> Unit raise,
  clone~ : () -> ExerciseStrategy[State],
) -> ExerciseStrategy[State] {
  { exercise_times, relevant_times, reset, exercise, next_step, clone, }
}

///|
/// Exercise times supported by this strategy.
pub fn[State] ExerciseStrategy::exercise_times(
  self : ExerciseStrategy[State],
) -> Array[Double] {
  (self.exercise_times)().copy()
}

///|
/// Times at which the strategy needs state information.
pub fn[State] ExerciseStrategy::relevant_times(
  self : ExerciseStrategy[State],
) -> Array[Double] {
  (self.relevant_times)().copy()
}

///|
/// Resets the strategy state.
pub fn[State] ExerciseStrategy::reset(self : ExerciseStrategy[State]) -> Unit {
  (self.reset)()
}

///|
/// Decides whether to exercise at the current state.
pub fn[State] ExerciseStrategy::exercise(
  self : ExerciseStrategy[State],
  current_state : State,
) -> Bool raise {
  (self.exercise)(current_state)
}

///|
/// Advances the strategy with the current state.
pub fn[State] ExerciseStrategy::next_step(
  self : ExerciseStrategy[State],
  current_state : State,
) -> Unit raise {
  (self.next_step)(current_state)
}

///|
/// Clones the strategy, including its state.
pub fn[State] ExerciseStrategy::clone(
  self : ExerciseStrategy[State],
) -> ExerciseStrategy[State] {
  (self.clone)()
}
