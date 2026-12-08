// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepforwards.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepforwards.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
fn clone_multi_step_base(
  base : @products.MultiProductMultiStepBase,
) -> @products.MultiProductMultiStepBase {
  let copied = try! @products.MultiProductMultiStepBase::new(base.rate_times)
  let evolution = base.evolution_description
  let copied_evolution = try! @marketmodels.EvolutionDescription::new(
    evolution.rate_times(),
    evolution_times=evolution.evolution_times(),
    relevance_rates=evolution.relevance_rates(),
  )
  copied.set_evolution_description(copied_evolution)
  copied
}

///|
pub struct MultiStepForwards {
  priv product_base : @products.MultiProductMultiStepBase
  priv accruals : Array[Double]
  priv payment_times : Array[Double]
  priv strikes : Array[Double]
  priv mut current_index : Int32
}

///|
pub fn MultiStepForwards::new(
  rate_times : Array[Double],
  accruals : Array[Double],
  payment_times : Array[Double],
  strikes : Array[Double],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    accruals: accruals.copy(),
    payment_times: payment_times.copy(),
    strikes: strikes.copy(),
    current_index: 0,
  }
}

///|
pub fn MultiStepForwards::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepForwards::number_of_products(self : Self) -> Int32 {
  self.strikes.length()
}

///|
pub fn MultiStepForwards::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MultiStepForwards::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn MultiStepForwards::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise @base.QlError {
  let index = self.current_index
  let forward = current_state.forward_rate(index)
  cash_flows_generated[index][0] = @marketmodels.CashFlow::new(
    index,
    (forward - self.strikes[index]) * self.accruals[index],
  )
  for i in 0..<number_cash_flows_this_step.length() {
    number_cash_flows_this_step[i] = 0
  }
  number_cash_flows_this_step[index] = 1
  self.current_index += 1
  self.current_index == self.strikes.length()
}

///|
pub fn MultiStepForwards::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepForwards = {
    product_base: clone_multi_step_base(self.product_base),
    accruals: self.accruals.copy(),
    payment_times: self.payment_times.copy(),
    strikes: self.strikes.copy(),
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepForwards with fn base(self) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn possible_cash_flow_times(
  self,
) {
  MultiStepForwards::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn number_of_products(
  self,
) {
  MultiStepForwards::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepForwards::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn reset(
  self,
) {
  MultiStepForwards::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepForwards::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepForwards with fn clone(
  self,
) {
  MultiStepForwards::clone(self)
}
