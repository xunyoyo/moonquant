// Ported from QuantLib v1.44 ql/models/marketmodels/callability/nothingexercisevalue.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/nothingexercisevalue.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct NothingExerciseValue {
  number_of_exercises_ : Int32
  rate_times_ : Array[Double]
  is_exercise_time_ : Array[Bool]
  evolution_ : @marketmodels.EvolutionDescription
  mut current_index_ : Int32
  mut cash_flow_ : @marketmodels.CashFlow
}

///|
pub fn NothingExerciseValue::new(
  rate_times : ArrayView[Double],
  is_exercise_time~ : ArrayView[Bool] = [],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  @base.ql_require(
    rate_times.length() >= 2,
    "Rate times must contain at least two values",
  )
  let times = rate_times.to_owned()
  let steps = times.length() - 1
  let evolution = @marketmodels.EvolutionDescription::new(
    times,
    evolution_times=times[:steps],
  )
  let exercise_times = if is_exercise_time.is_empty() {
    Array::make(steps, true)
  } else {
    @base.ql_require(
      is_exercise_time.length() == steps,
      "isExerciseTime (\{is_exercise_time.length()}) must have same size as rateTimes minus 1 (\{steps})",
    )
    is_exercise_time.to_owned()
  }
  let mut number_of_exercises = 0
  for exercise_time in exercise_times {
    if exercise_time {
      number_of_exercises += 1
    }
  }
  {
    number_of_exercises_: number_of_exercises,
    rate_times_: times,
    is_exercise_time_: exercise_times,
    evolution_: evolution,
    current_index_: 0,
    cash_flow_: @marketmodels.CashFlow::new(0, 0.0),
  }
}

///|
pub fn NothingExerciseValue::number_of_exercises(self : Self) -> Int32 {
  self.number_of_exercises_
}

///|
pub fn NothingExerciseValue::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  self.evolution_
}

///|
pub fn NothingExerciseValue::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.rate_times_.copy()
}

///|
pub fn NothingExerciseValue::next_step(
  self : Self,
  _state : &@marketmodels.CurveState,
) -> Unit {
  self.cash_flow_ = @marketmodels.CashFlow::new(self.current_index_, 0.0)
  self.current_index_ += 1
}

///|
pub fn NothingExerciseValue::reset(self : Self) -> Unit {
  self.current_index_ = 0
}

///|
pub fn NothingExerciseValue::is_exercise_time(self : Self) -> Array[Bool] {
  self.is_exercise_time_.copy()
}

///|
pub fn NothingExerciseValue::value(
  self : Self,
  _state : &@marketmodels.CurveState,
) -> @marketmodels.CashFlow {
  self.cash_flow_
}

///|
pub fn NothingExerciseValue::clone(self : Self) -> Self {
  {
    number_of_exercises_: self.number_of_exercises_,
    rate_times_: self.rate_times_.copy(),
    is_exercise_time_: self.is_exercise_time_.copy(),
    evolution_: self.evolution_,
    current_index_: self.current_index_,
    cash_flow_: self.cash_flow_,
  }
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn number_of_exercises(
  self,
) {
  self.number_of_exercises()
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn evolution(
  self,
) {
  self.evolution()
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn possible_cash_flow_times(
  self,
) {
  self.possible_cash_flow_times()
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn next_step(
  self,
  state,
) {
  self.next_step(state)
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn reset(self) {
  self.reset()
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn is_exercise_time(
  self,
) {
  self.is_exercise_time()
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn value(
  self,
  state,
) {
  self.value(state)
}

///|
pub impl MarketModelExerciseValue for NothingExerciseValue with fn clone(self) {
  self.clone()
}
