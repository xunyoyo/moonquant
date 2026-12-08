// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/callspecifiedmultiproduct.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/callspecifiedmultiproduct.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct CallSpecifiedMultiProduct {
  priv underlying_ : &@marketmodels.MarketModelMultiProduct
  priv strategy_ : @montecarlo.ExerciseStrategy[&@marketmodels.CurveState]
  priv rebate_ : &@marketmodels.MarketModelMultiProduct
  priv evolution_ : @marketmodels.EvolutionDescription
  priv is_present : Array[Array[Bool]]
  priv cash_flow_times : Array[Double]
  priv rebate_offset : Int32
  priv mut was_called : Bool
  priv dummy_cash_flows_this_step : Array[Int32]
  priv dummy_cash_flows_generated : Array[Array[@marketmodels.CashFlow]]
  priv mut current_index : Int32
  priv mut callable : Bool
}

///|
fn copy_call_specified_evolution(
  evolution : @marketmodels.EvolutionDescription,
) -> @marketmodels.EvolutionDescription raise @base.QlError {
  @marketmodels.EvolutionDescription::new(
    evolution.rate_times(),
    evolution_times=evolution.evolution_times(),
    relevance_rates=evolution.relevance_rates(),
  )
}

///|
pub fn CallSpecifiedMultiProduct::new(
  underlying : &@marketmodels.MarketModelMultiProduct,
  strategy : @montecarlo.ExerciseStrategy[&@marketmodels.CurveState],
  rebate? : &@marketmodels.MarketModelMultiProduct,
) -> Self raise @base.QlError {
  let underlying = underlying.clone()
  let strategy = strategy.clone()
  let products = underlying.number_of_products()
  let underlying_evolution = underlying.evolution()
  let rate_times = underlying_evolution.rate_times()
  let exercise_times = strategy.exercise_times()
  let rebate = match rebate {
    Some(product) => product.clone()
    None => {
      let description = @marketmodels.EvolutionDescription::new(
        rate_times,
        evolution_times=exercise_times,
      )
      let amounts = @linear_algebra.Matrix::new(
        products,
        exercise_times.length(),
      )
      let zero_rebate : MarketModelCashRebate = MarketModelCashRebate::new(
        description, exercise_times, amounts, products,
      )
      zero_rebate as &@marketmodels.MarketModelMultiProduct
    }
  }
  let rebate_evolution = rebate.evolution()
  @base.ql_require(
    rate_times.length() == rebate_evolution.rate_times().length(),
    "incompatible rate times",
  )
  for i in 0..<rate_times.length() {
    @base.ql_require(
      rate_times[i] == rebate_evolution.rate_times()[i],
      "incompatible rate times",
    )
  }
  let all_evolution_times = [
    underlying_evolution.evolution_times(),
    exercise_times,
    rebate_evolution.evolution_times(),
    strategy.relevant_times(),
  ]
  let merged_evolution_times : Array[Double] = []
  let is_present : Array[Array[Bool]] = []
  @marketmodels.mergeTimes(
    all_evolution_times, merged_evolution_times, is_present,
  )
  let evolution = @marketmodels.EvolutionDescription::new(
    rate_times,
    evolution_times=merged_evolution_times,
  )
  let cash_flow_times = underlying.possible_cash_flow_times()
  let rebate_offset = cash_flow_times.length()
  for time in rebate.possible_cash_flow_times() {
    cash_flow_times.push(time)
  }
  let dummy_cash_flows_this_step = Array::make(products, 0)
  let dummy_cash_flows_generated : Array[Array[@marketmodels.CashFlow]] = []
  for _ in 0..<products {
    dummy_cash_flows_generated.push(
      Array::make(
        rebate.max_number_of_cash_flows_per_product_per_step(),
        @marketmodels.CashFlow::new(0, 0.0),
      ),
    )
  }
  {
    underlying_: underlying,
    strategy_: strategy,
    rebate_: rebate,
    evolution_: evolution,
    is_present,
    cash_flow_times,
    rebate_offset,
    was_called: false,
    dummy_cash_flows_this_step,
    dummy_cash_flows_generated,
    current_index: 0,
    callable: true,
  }
}

///|
pub fn CallSpecifiedMultiProduct::suggested_numeraires(
  self : Self,
) -> Array[Int32] {
  self.underlying_.suggested_numeraires().copy()
}

///|
pub fn CallSpecifiedMultiProduct::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  try! copy_call_specified_evolution(self.evolution_)
}

///|
pub fn CallSpecifiedMultiProduct::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.cash_flow_times.copy()
}

///|
pub fn CallSpecifiedMultiProduct::number_of_products(self : Self) -> Int32 {
  self.underlying_.number_of_products()
}

///|
pub fn CallSpecifiedMultiProduct::max_number_of_cash_flows_per_product_per_step(
  self : Self,
) -> Int32 {
  self.underlying_
  .max_number_of_cash_flows_per_product_per_step()
  .max(self.rebate_.max_number_of_cash_flows_per_product_per_step())
}

///|
pub fn CallSpecifiedMultiProduct::reset(self : Self) -> Unit {
  self.underlying_.reset()
  self.rebate_.reset()
  self.strategy_.reset()
  self.current_index = 0
  self.was_called = false
}

///|
pub fn CallSpecifiedMultiProduct::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  let is_underlying_time = self.is_present[0][self.current_index]
  let is_exercise_time = self.is_present[1][self.current_index]
  let is_rebate_time = self.is_present[2][self.current_index]
  let is_strategy_relevant_time = self.is_present[3][self.current_index]
  let mut done = false
  if !self.was_called && is_strategy_relevant_time {
    self.strategy_.next_step(current_state)
  }
  if !self.was_called && is_exercise_time && self.callable {
    self.was_called = self.strategy_.exercise(current_state)
  }
  if self.was_called {
    if is_rebate_time {
      done = self.rebate_.next_time_step(
        current_state, number_cash_flows_this_step, cash_flows_generated,
      )
      for i in 0..<number_cash_flows_this_step.length() {
        for j in 0..<number_cash_flows_this_step[i] {
          let cash_flow = cash_flows_generated[i][j]
          cash_flows_generated[i][j] = @marketmodels.CashFlow::new(
            cash_flow.time_index() + self.rebate_offset,
            cash_flow.amount(),
          )
        }
      }
    }
  } else {
    if is_rebate_time {
      ignore(
        self.rebate_.next_time_step(
          current_state,
          self.dummy_cash_flows_this_step,
          self.dummy_cash_flows_generated,
        ),
      )
    }
    if is_underlying_time {
      done = self.underlying_.next_time_step(
        current_state, number_cash_flows_this_step, cash_flows_generated,
      )
    }
  }
  self.current_index += 1
  done || self.current_index == self.evolution_.evolution_times().length()
}

///|
pub fn CallSpecifiedMultiProduct::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : CallSpecifiedMultiProduct = {
    underlying_: self.underlying_.clone(),
    strategy_: self.strategy_.clone(),
    rebate_: self.rebate_.clone(),
    evolution_: try! copy_call_specified_evolution(self.evolution_),
    is_present: self.is_present.map(row => row.copy()),
    cash_flow_times: self.cash_flow_times.copy(),
    rebate_offset: self.rebate_offset,
    was_called: self.was_called,
    dummy_cash_flows_this_step: self.dummy_cash_flows_this_step.copy(),
    dummy_cash_flows_generated: self.dummy_cash_flows_generated.map(row => {
      row.copy()
    }),
    current_index: self.current_index,
    callable: self.callable,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
pub fn CallSpecifiedMultiProduct::underlying(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  self.underlying_.clone()
}

///|
pub fn CallSpecifiedMultiProduct::strategy(
  self : Self,
) -> @montecarlo.ExerciseStrategy[&@marketmodels.CurveState] {
  self.strategy_.clone()
}

///|
pub fn CallSpecifiedMultiProduct::rebate(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  self.rebate_.clone()
}

///|
pub fn CallSpecifiedMultiProduct::enable_callability(self : Self) -> Unit {
  self.callable = true
}

///|
pub fn CallSpecifiedMultiProduct::disable_callability(self : Self) -> Unit {
  self.callable = false
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn suggested_numeraires(
  self,
) {
  CallSpecifiedMultiProduct::suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn evolution(
  self,
) {
  CallSpecifiedMultiProduct::evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn possible_cash_flow_times(
  self,
) {
  CallSpecifiedMultiProduct::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn number_of_products(
  self,
) {
  CallSpecifiedMultiProduct::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  CallSpecifiedMultiProduct::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn reset(
  self,
) {
  CallSpecifiedMultiProduct::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  CallSpecifiedMultiProduct::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for CallSpecifiedMultiProduct with fn clone(
  self,
) {
  CallSpecifiedMultiProduct::clone(self)
}
