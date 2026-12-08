// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepoptionlets.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepoptionlets.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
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
pub struct OneStepOptionlets {
  priv base_ : @products.MultiProductOneStepBase
  priv accruals_ : Array[Double]
  priv payment_times_ : Array[Double]
  priv payoffs_ : Array[&@valuation.Payoff]
}

///|
pub fn OneStepOptionlets::new(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  payment_times : ArrayView[Double],
  payoffs : ArrayView[&@valuation.Payoff],
) -> Self raise @base.QlError {
  let base = @products.MultiProductOneStepBase::new(rate_times)
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    base_: base,
    accruals_: accruals.to_owned(),
    payment_times_: payment_times.to_owned(),
    payoffs_: payoffs.to_owned(),
  }
}

///|
pub fn OneStepOptionlets::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  // Return a snapshot of the C++ const reference, per K0033.
  self.payment_times_.copy()
}

///|
pub fn OneStepOptionlets::number_of_products(self : Self) -> Int32 {
  self.payoffs_.length()
}

///|
pub fn OneStepOptionlets::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn OneStepOptionlets::reset(_self : Self) -> Unit {

}

///|
pub fn OneStepOptionlets::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  number_cash_flows_this_step.fill(0)
  for i in 0..<self.payoffs_.length() {
    let libor_rate = current_state.forward_rate(i)
    let payoff = self.payoffs_[i].evaluate(libor_rate)
    if payoff > 0.0 {
      number_cash_flows_this_step[i] = 1
      cash_flows_generated[i][0] = @marketmodels.CashFlow::new(
        i,
        payoff * self.accruals_[i],
      )
    }
  }
  true
}

///|
pub fn OneStepOptionlets::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : OneStepOptionlets = {
    base_: copy_one_step_base(self.base_),
    accruals_: self.accruals_.copy(),
    payment_times_: self.payment_times_.copy(),
    payoffs_: self.payoffs_.copy(),
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
pub impl @products.MultiProductOneStep for OneStepOptionlets with fn base(self) {
  self.base_
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn suggested_numeraires(
  self,
) {
  @products.MultiProductOneStep::one_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn evolution(
  self,
) {
  // Return a snapshot of the C++ const reference, per K0033.
  copy_one_step_base(self.base_).evolution_description
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn possible_cash_flow_times(
  self,
) {
  OneStepOptionlets::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn number_of_products(
  self,
) {
  OneStepOptionlets::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  OneStepOptionlets::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn reset(
  self,
) {
  OneStepOptionlets::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  OneStepOptionlets::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepOptionlets with fn clone(
  self,
) {
  OneStepOptionlets::clone(self)
}
