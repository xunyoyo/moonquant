// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepswaption.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti

///|
pub struct MultiStepSwaption {
  priv product_base : @products.MultiProductMultiStepBase
  priv start_index : Int32
  priv end_index : Int32
  priv payoff : &@instruments.StrikedTypePayoff
  priv payment_times : Array[Double]
  priv mut current_index : Int32
}

///|
pub fn MultiStepSwaption::new(
  rate_times : Array[Double],
  start_index : Int32,
  end_index : Int32,
  payoff : &@instruments.StrikedTypePayoff,
) -> Self raise @base.QlError {
  @base.ql_require(
    start_index < end_index,
    " start index must be before end index",
  )
  @base.ql_require(
    end_index < rate_times.length(),
    "end index be before the end of the rates.",
  )
  let payment_times = [rate_times[start_index]]
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    start_index,
    end_index,
    payoff,
    payment_times,
    current_index: 0,
  }
}

///|
pub fn MultiStepSwaption::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepSwaption::number_of_products(_self : Self) -> Int32 {
  1
}

///|
pub fn MultiStepSwaption::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MultiStepSwaption::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn MultiStepSwaption::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  if self.current_index == self.start_index {
    let swap_rate = current_state.cm_swap_rate(
      self.start_index,
      self.end_index - self.start_index,
    )
    let annuity = current_state.cm_swap_annuity(
      self.start_index,
      self.start_index,
      self.end_index - self.start_index,
    )
    let amount = @valuation.Payoff::evaluate(self.payoff, swap_rate) * annuity
    cash_flows_generated[0][0] = @marketmodels.CashFlow::new(0, amount)
    number_cash_flows_this_step[0] = if amount != 0.0 { 1 } else { 0 }
    true
  } else {
    number_cash_flows_this_step[0] = 0
    self.current_index += 1
    false
  }
}

///|
pub fn MultiStepSwaption::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepSwaption = {
    product_base: clone_multi_step_base(self.product_base),
    start_index: self.start_index,
    end_index: self.end_index,
    payoff: self.payoff,
    payment_times: self.payment_times.copy(),
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepSwaption with fn base(self) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn possible_cash_flow_times(
  self,
) {
  MultiStepSwaption::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn number_of_products(
  self,
) {
  MultiStepSwaption::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepSwaption::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn reset(
  self,
) {
  MultiStepSwaption::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepSwaption::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepSwaption with fn clone(
  self,
) {
  MultiStepSwaption::clone(self)
}
