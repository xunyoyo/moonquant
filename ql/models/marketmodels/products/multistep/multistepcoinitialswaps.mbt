// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepcoinitialswaps.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepcoinitialswaps.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti

///|
pub struct MultiStepCoinitialSwaps {
  priv product_base : @products.MultiProductMultiStepBase
  priv fixed_accruals : Array[Double]
  priv floating_accruals : Array[Double]
  priv payment_times : Array[Double]
  priv fixed_rate : Double
  priv last_index : Int32
  priv mut current_index : Int32
}

///|
pub fn MultiStepCoinitialSwaps::new(
  rate_times : Array[Double],
  fixed_accruals : Array[Double],
  floating_accruals : Array[Double],
  payment_times : Array[Double],
  fixed_rate : Double,
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    fixed_accruals: fixed_accruals.copy(),
    floating_accruals: floating_accruals.copy(),
    payment_times: payment_times.copy(),
    fixed_rate,
    last_index: rate_times.length() - 1,
    current_index: 0,
  }
}

///|
pub fn MultiStepCoinitialSwaps::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepCoinitialSwaps::number_of_products(self : Self) -> Int32 {
  self.last_index
}

///|
pub fn MultiStepCoinitialSwaps::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  2
}

///|
pub fn MultiStepCoinitialSwaps::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn MultiStepCoinitialSwaps::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise @base.QlError {
  let index = self.current_index
  let libor_rate = current_state.forward_rate(index)
  for i in 0..<number_cash_flows_this_step.length() {
    number_cash_flows_this_step[i] = 0
  }
  for i in index..<self.last_index {
    cash_flows_generated[i][0] = @marketmodels.CashFlow::new(
      index,
      -self.fixed_rate * self.fixed_accruals[index],
    )
    cash_flows_generated[i][1] = @marketmodels.CashFlow::new(
      index,
      libor_rate * self.floating_accruals[index],
    )
    number_cash_flows_this_step[i] = 2
  }
  self.current_index += 1
  self.current_index == self.last_index
}

///|
pub fn MultiStepCoinitialSwaps::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepCoinitialSwaps = {
    product_base: clone_multi_step_base(self.product_base),
    fixed_accruals: self.fixed_accruals.copy(),
    floating_accruals: self.floating_accruals.copy(),
    payment_times: self.payment_times.copy(),
    fixed_rate: self.fixed_rate,
    last_index: self.last_index,
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepCoinitialSwaps with fn base(
  self,
) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn possible_cash_flow_times(
  self,
) {
  MultiStepCoinitialSwaps::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn number_of_products(
  self,
) {
  MultiStepCoinitialSwaps::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepCoinitialSwaps::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn reset(
  self,
) {
  MultiStepCoinitialSwaps::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepCoinitialSwaps::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoinitialSwaps with fn clone(
  self,
) {
  MultiStepCoinitialSwaps::clone(self)
}
