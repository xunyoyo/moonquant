// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepnothing.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepnothing.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct MultiStepNothing {
  priv product_base : @products.MultiProductMultiStepBase
  priv number_of_products_ : Int32
  priv done_index : Int32
  priv mut current_index : Int32
}

///|
pub fn MultiStepNothing::new(
  evolution : @marketmodels.EvolutionDescription,
  number_of_products~ : Int32 = 1,
  done_index~ : Int32 = 0,
) -> Self raise @base.QlError {
  {
    product_base: @products.MultiProductMultiStepBase::new(
      evolution.rate_times(),
    ),
    number_of_products_: number_of_products,
    done_index,
    current_index: 0,
  }
}

///|
pub fn MultiStepNothing::possible_cash_flow_times(
  _self : Self,
) -> Array[Double] {
  []
}

///|
pub fn MultiStepNothing::number_of_products(self : Self) -> Int32 {
  self.number_of_products_
}

///|
pub fn MultiStepNothing::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  0
}

///|
pub fn MultiStepNothing::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn MultiStepNothing::next_time_step(
  self : Self,
  _current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  _cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool {
  for i in 0..<number_cash_flows_this_step.length() {
    number_cash_flows_this_step[i] = 0
  }
  self.current_index += 1
  self.current_index >= self.done_index
}

///|
pub fn MultiStepNothing::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepNothing = {
    product_base: clone_multi_step_base(self.product_base),
    number_of_products_: self.number_of_products_,
    done_index: self.done_index,
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepNothing with fn base(self) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn possible_cash_flow_times(
  self,
) {
  MultiStepNothing::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn number_of_products(
  self,
) {
  MultiStepNothing::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepNothing::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn reset(
  self,
) {
  MultiStepNothing::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepNothing::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepNothing with fn clone(
  self,
) {
  MultiStepNothing::clone(self)
}
