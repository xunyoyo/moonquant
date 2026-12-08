// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepcoterminalswaptions.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepcoterminalswaptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti

///|
pub struct MultiStepCoterminalSwaptions {
  priv product_base : @products.MultiProductMultiStepBase
  priv payment_times : Array[Double]
  priv payoffs : Array[&@instruments.StrikedTypePayoff]
  priv last_index : Int32
  priv mut current_index : Int32
}

///|
pub fn MultiStepCoterminalSwaptions::new(
  rate_times : Array[Double],
  payment_times : Array[Double],
  payoffs : Array[&@instruments.StrikedTypePayoff],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    payment_times: payment_times.copy(),
    payoffs: payoffs.copy(),
    last_index: rate_times.length() - 1,
    current_index: 0,
  }
}

///|
pub fn MultiStepCoterminalSwaptions::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepCoterminalSwaptions::number_of_products(self : Self) -> Int32 {
  self.last_index
}

///|
pub fn MultiStepCoterminalSwaptions::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MultiStepCoterminalSwaptions::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn MultiStepCoterminalSwaptions::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  let index = self.current_index
  let swap_rate = current_state.coterminal_swap_rate(index)
  let annuity = current_state.coterminal_swap_annuity(index, index)
  cash_flows_generated[index][0] = @marketmodels.CashFlow::new(
    index,
    @valuation.Payoff::evaluate(self.payoffs[index], swap_rate) * annuity,
  )
  for i in 0..<number_cash_flows_this_step.length() {
    number_cash_flows_this_step[i] = 0
  }
  number_cash_flows_this_step[index] = 1
  self.current_index += 1
  self.current_index == self.last_index
}

///|
pub fn MultiStepCoterminalSwaptions::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepCoterminalSwaptions = {
    product_base: clone_multi_step_base(self.product_base),
    payment_times: self.payment_times.copy(),
    payoffs: self.payoffs.copy(),
    last_index: self.last_index,
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepCoterminalSwaptions with fn base(
  self,
) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn possible_cash_flow_times(
  self,
) {
  MultiStepCoterminalSwaptions::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn number_of_products(
  self,
) {
  MultiStepCoterminalSwaptions::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepCoterminalSwaptions::max_number_of_cash_flows_per_product_per_step(
    self,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn reset(
  self,
) {
  MultiStepCoterminalSwaptions::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepCoterminalSwaptions::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepCoterminalSwaptions with fn clone(
  self,
) {
  MultiStepCoterminalSwaptions::clone(self)
}
