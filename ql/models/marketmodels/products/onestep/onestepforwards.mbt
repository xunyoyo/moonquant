// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepforwards.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepforwards.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi
//
// This file is part of QuantLib, a free-software/open-source library
// for financial quantitative analysts and developers - http://quantlib.org/
//
// QuantLib is free software: you can redistribute it and/or modify it
// under the terms of the QuantLib license.  You should have received a
// copy of the license along with this program.  If not, see
// <https://www.quantlib.org/license.shtml>.

///|
pub struct OneStepForwards {
  priv base_ : @products.MultiProductOneStepBase
  priv accruals_ : Array[Double]
  priv payment_times_ : Array[Double]
  priv strikes_ : Array[Double]
}

///|
pub fn OneStepForwards::new(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  payment_times : ArrayView[Double],
  strikes : ArrayView[Double],
) -> Self raise @base.QlError {
  let base = @products.MultiProductOneStepBase::new(rate_times)
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    base_: base,
    accruals_: accruals.to_owned(),
    payment_times_: payment_times.to_owned(),
    strikes_: strikes.to_owned(),
  }
}

///|
pub fn OneStepForwards::possible_cash_flow_times(self : Self) -> Array[Double] {
  // Return a snapshot of the C++ const reference, per K0033.
  self.payment_times_.copy()
}

///|
pub fn OneStepForwards::number_of_products(self : Self) -> Int32 {
  self.strikes_.length()
}

///|
pub fn OneStepForwards::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn OneStepForwards::reset(_self : Self) -> Unit {

}

///|
pub fn OneStepForwards::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  for i in 0..<self.strikes_.length() {
    let libor_rate = current_state.forward_rate(i)
    cash_flows_generated[i][0] = @marketmodels.CashFlow::new(
      i,
      (libor_rate - self.strikes_[i]) * self.accruals_[i],
    )
  }
  number_cash_flows_this_step.fill(1)
  true
}

///|
pub fn OneStepForwards::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : OneStepForwards = {
    base_: copy_one_step_base(self.base_),
    accruals_: self.accruals_.copy(),
    payment_times_: self.payment_times_.copy(),
    strikes_: self.strikes_.copy(),
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
pub impl @products.MultiProductOneStep for OneStepForwards with fn base(self) {
  self.base_
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn suggested_numeraires(
  self,
) {
  @products.MultiProductOneStep::one_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn evolution(
  self,
) {
  // Return a snapshot of the C++ const reference, per K0033.
  copy_one_step_base(self.base_).evolution_description
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn possible_cash_flow_times(
  self,
) {
  OneStepForwards::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn number_of_products(
  self,
) {
  OneStepForwards::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  OneStepForwards::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn reset(
  self,
) {
  OneStepForwards::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  OneStepForwards::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepForwards with fn clone(
  self,
) {
  OneStepForwards::clone(self)
}
