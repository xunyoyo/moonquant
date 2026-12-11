// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/exerciseadapter.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/exerciseadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
/// Adapts a market-model exercise value to a multiple-step product.
pub struct ExerciseAdapter {
  priv product_base : @products.MultiProductMultiStepBase
  priv exercise : &@callability.MarketModelExerciseValue
  priv number_of_products : Int32
  priv is_exercise_time : Array[Bool]
  priv mut current_index : Int32
}

///|
pub fn ExerciseAdapter::new(
  exercise : &@callability.MarketModelExerciseValue,
  number_of_products~ : Int32 = 1,
) -> Self raise @base.QlError {
  let product_base = @products.MultiProductMultiStepBase::new(
    exercise.evolution().rate_times(),
  )
  let owned_exercise = exercise.clone()
  {
    product_base,
    exercise: owned_exercise,
    number_of_products,
    is_exercise_time: exercise.is_exercise_time().copy(),
    current_index: 0,
  }
}

///|
pub fn ExerciseAdapter::possible_cash_flow_times(self : Self) -> Array[Double] {
  self.exercise.possible_cash_flow_times().copy()
}

///|
pub fn ExerciseAdapter::number_of_products(self : Self) -> Int32 {
  self.number_of_products
}

///|
pub fn ExerciseAdapter::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  let evolution = self.exercise.evolution()
  // Return a snapshot of the exercise value's const reference (K0033).
  if evolution.number_of_rates() == 0 {
    @marketmodels.EvolutionDescription::default()
  } else {
    try! copy_evolution(evolution)
  }
}

///|
pub fn ExerciseAdapter::suggested_numeraires(self : Self) -> Array[Int32] {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub fn ExerciseAdapter::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn ExerciseAdapter::reset(self : Self) -> Unit {
  self.exercise.reset()
  self.current_index = 0
}

///|
pub fn ExerciseAdapter::exercise_value(
  self : Self,
) -> &@callability.MarketModelExerciseValue {
  // Return a snapshot of the const exercise value via its polymorphic clone (K0033).
  self.exercise.clone()
}

///|
pub fn ExerciseAdapter::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  generated_cash_flows : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise @base.QlError {
  number_cash_flows_this_step.fill(0)
  self.exercise.next_step(current_state)

  // D0317 maps the out-of-bounds accesses in exerciseadapter.cpp to QlError.
  let index = self.current_index
  if index >= self.is_exercise_time.length() {
    @base.ql_require(
      false,
      "ExerciseAdapter::next_time_step: exercise time index \{index} out of range",
    )
  }
  let is_exercise_time = self.is_exercise_time[index]
  if is_exercise_time {
    let cash_flow = self.exercise.value(current_state)
    @base.ql_require(
      number_cash_flows_this_step.length() > 0,
      "ExerciseAdapter::next_time_step: missing cash flow count for product 0",
    )
    @base.ql_require(
      generated_cash_flows.length() > 0 && generated_cash_flows[0].length() > 0,
      "ExerciseAdapter::next_time_step: missing cash flow slot 0 for product 0",
    )
    // QuantLib v1.44 emits only for product 0 even when multiple products are reported.
    number_cash_flows_this_step[0] = 1
    generated_cash_flows[0][0] = cash_flow
  }
  self.current_index += 1
  is_exercise_time || self.current_index == self.is_exercise_time.length()
}

///|
pub fn ExerciseAdapter::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : ExerciseAdapter = {
    product_base: clone_multi_step_base(self.product_base),
    exercise: self.exercise.clone(),
    number_of_products: self.number_of_products,
    is_exercise_time: self.is_exercise_time.copy(),
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
pub impl @products.MultiProductMultiStep for ExerciseAdapter with fn base(self) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn suggested_numeraires(
  self,
) {
  ExerciseAdapter::suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn evolution(
  self,
) {
  ExerciseAdapter::evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn possible_cash_flow_times(
  self,
) {
  ExerciseAdapter::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn number_of_products(
  self,
) {
  ExerciseAdapter::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  ExerciseAdapter::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn reset(
  self,
) {
  ExerciseAdapter::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  generated_cash_flows,
) {
  ExerciseAdapter::next_time_step(
    self, current_state, number_cash_flows_this_step, generated_cash_flows,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for ExerciseAdapter with fn clone(
  self,
) {
  ExerciseAdapter::clone(self)
}
