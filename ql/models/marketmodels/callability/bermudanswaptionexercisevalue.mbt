// Ported from QuantLib v1.44 ql/models/marketmodels/callability/bermudanswaptionexercisevalue.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/bermudanswaptionexercisevalue.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct BermudanSwaptionExerciseValue {
  number_of_exercises_ : Int32
  rate_times_ : Array[Double]
  payoffs_ : Array[&@valuation.Payoff]
  evolution_ : @marketmodels.EvolutionDescription
  mut current_index_ : Int32
  mut cash_flow_ : @marketmodels.CashFlow
}

///|
pub fn BermudanSwaptionExerciseValue::new(
  rate_times : ArrayView[Double],
  payoffs : Array[&@valuation.Payoff],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  let number_of_exercises = if rate_times.length() == 0 {
    0
  } else {
    rate_times.length() - 1
  }
  @base.ql_require(
    number_of_exercises > 0,
    "Rate times must contain at least two values",
  )
  let times = rate_times.to_owned()
  let evolution_times = times[:number_of_exercises]
  {
    number_of_exercises_: number_of_exercises,
    rate_times_: times,
    payoffs_: payoffs.copy(),
    evolution_: @marketmodels.EvolutionDescription::new(times, evolution_times~),
    current_index_: 0,
    cash_flow_: @marketmodels.CashFlow::new(0, 0.0),
  }
}

///|
pub fn BermudanSwaptionExerciseValue::number_of_exercises(self : Self) -> Int32 {
  self.number_of_exercises_
}

///|
pub fn BermudanSwaptionExerciseValue::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  self.evolution_
}

///|
pub fn BermudanSwaptionExerciseValue::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.rate_times_.copy()
}

///|
pub fn BermudanSwaptionExerciseValue::next_step(
  self : Self,
  state : &@marketmodels.CurveState,
) -> Unit raise @base.QlError {
  let payoff = self.payoffs_[self.current_index_]
  let amount = state.coterminal_swap_annuity(
      self.current_index_,
      self.current_index_,
    ) *
    @base.ql_wrap(fn() raise {
      payoff.evaluate(state.coterminal_swap_rate(self.current_index_))
    })
  let amount = if amount < 0.0 { 0.0 } else { amount }
  self.cash_flow_ = @marketmodels.CashFlow::new(self.current_index_, amount)
  self.current_index_ += 1
}

///|
pub fn BermudanSwaptionExerciseValue::reset(self : Self) -> Unit {
  self.current_index_ = 0
}

///|
pub fn BermudanSwaptionExerciseValue::is_exercise_time(
  self : Self,
) -> Array[Bool] {
  Array::make(self.number_of_exercises_, true)
}

///|
pub fn BermudanSwaptionExerciseValue::value(
  self : Self,
  _state : &@marketmodels.CurveState,
) -> @marketmodels.CashFlow {
  self.cash_flow_
}

///|
pub fn BermudanSwaptionExerciseValue::clone(self : Self) -> Self {
  {
    number_of_exercises_: self.number_of_exercises_,
    rate_times_: self.rate_times_.copy(),
    payoffs_: self.payoffs_.copy(),
    evolution_: self.evolution_,
    current_index_: self.current_index_,
    cash_flow_: self.cash_flow_,
  }
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn number_of_exercises(
  self,
) {
  self.number_of_exercises()
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn evolution(
  self,
) {
  self.evolution()
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn possible_cash_flow_times(
  self,
) {
  self.possible_cash_flow_times()
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn next_step(
  self,
  state,
) raise @base.QlError {
  self.next_step(state)
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn is_exercise_time(
  self,
) {
  self.is_exercise_time()
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn value(
  self,
  state,
) raise @base.QlError {
  self.value(state)
}

///|
pub impl MarketModelExerciseValue for BermudanSwaptionExerciseValue with fn clone(
  self,
) {
  self.clone()
}
