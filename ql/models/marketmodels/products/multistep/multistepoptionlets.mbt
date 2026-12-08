// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepoptionlets.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepoptionlets.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi

///|
pub struct MultiStepOptionlets {
  priv product_base : @products.MultiProductMultiStepBase
  priv accruals : Array[Double]
  priv payment_times : Array[Double]
  priv payoffs : Array[&@valuation.Payoff]
  priv mut current_index : Int32
}

///|
pub fn MultiStepOptionlets::new(
  rate_times : Array[Double],
  accruals : Array[Double],
  payment_times : Array[Double],
  payoffs : Array[&@valuation.Payoff],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    accruals: accruals.copy(),
    payment_times: payment_times.copy(),
    payoffs: payoffs.copy(),
    current_index: 0,
  }
}

///|
pub fn MultiStepOptionlets::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepOptionlets::number_of_products(self : Self) -> Int32 {
  self.payoffs.length()
}

///|
pub fn MultiStepOptionlets::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MultiStepOptionlets::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn MultiStepOptionlets::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  let index = self.current_index
  let libor_rate = current_state.forward_rate(index)
  cash_flows_generated[index][0] = @marketmodels.CashFlow::new(
    index,
    @valuation.Payoff::evaluate(self.payoffs[index], libor_rate) *
    self.accruals[index],
  )
  for i in 0..<number_cash_flows_this_step.length() {
    number_cash_flows_this_step[i] = 0
  }
  number_cash_flows_this_step[index] = 1
  self.current_index += 1
  self.current_index == self.payoffs.length()
}

///|
pub fn MultiStepOptionlets::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepOptionlets = {
    product_base: clone_multi_step_base(self.product_base),
    accruals: self.accruals.copy(),
    payment_times: self.payment_times.copy(),
    payoffs: self.payoffs.copy(),
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepOptionlets with fn base(self) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn possible_cash_flow_times(
  self,
) {
  MultiStepOptionlets::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn number_of_products(
  self,
) {
  MultiStepOptionlets::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepOptionlets::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn reset(
  self,
) {
  MultiStepOptionlets::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepOptionlets::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepOptionlets with fn clone(
  self,
) {
  MultiStepOptionlets::clone(self)
}
