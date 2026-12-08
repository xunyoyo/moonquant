// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepcoterminalswaps.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepcoterminalswaps.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti
//
// This file is part of QuantLib, a free-software/open-source library
// for financial quantitative analysts and developers - http://quantlib.org/
//
// QuantLib is free software: you can redistribute it and/or modify it
// under the terms of the QuantLib license.  You should have received a
// copy of the license along with this program.  If not, see
// <https://www.quantlib.org/license.shtml>.

///|
pub struct OneStepCoterminalSwaps {
  priv base_ : @products.MultiProductOneStepBase
  priv fixed_accruals_ : Array[Double]
  priv floating_accruals_ : Array[Double]
  priv payment_times_ : Array[Double]
  priv fixed_rate_ : Double
  priv last_index_ : Int32
}

///|
pub fn OneStepCoterminalSwaps::new(
  rate_times : ArrayView[Double],
  fixed_accruals : ArrayView[Double],
  floating_accruals : ArrayView[Double],
  payment_times : ArrayView[Double],
  fixed_rate : Double,
) -> Self raise @base.QlError {
  let base = @products.MultiProductOneStepBase::new(rate_times)
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    base_: base,
    fixed_accruals_: fixed_accruals.to_owned(),
    floating_accruals_: floating_accruals.to_owned(),
    payment_times_: payment_times.to_owned(),
    fixed_rate_: fixed_rate,
    last_index_: rate_times.length() - 1,
  }
}

///|
pub fn OneStepCoterminalSwaps::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  // Return a snapshot of the C++ const reference, per K0033.
  self.payment_times_.copy()
}

///|
pub fn OneStepCoterminalSwaps::number_of_products(self : Self) -> Int32 {
  self.last_index_
}

///|
pub fn OneStepCoterminalSwaps::max_number_of_cash_flows_per_product_per_step(
  self : Self,
) -> Int32 {
  2 * self.last_index_
}

///|
pub fn OneStepCoterminalSwaps::reset(_self : Self) -> Unit {

}

///|
pub fn OneStepCoterminalSwaps::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  number_cash_flows_this_step.fill(0)
  for index_of_time in 0..<self.last_index_ {
    let libor_rate = current_state.forward_rate(index_of_time)
    for i in 0..<=index_of_time {
      let cash_flow_index = (index_of_time - i) * 2
      cash_flows_generated[i][cash_flow_index] = @marketmodels.CashFlow::new(
        index_of_time,
        -self.fixed_rate_ * self.fixed_accruals_[index_of_time],
      )
      cash_flows_generated[i][cash_flow_index + 1] = @marketmodels.CashFlow::new(
        index_of_time,
        libor_rate * self.floating_accruals_[index_of_time],
      )
      number_cash_flows_this_step[i] += 2
    }
  }
  true
}

///|
pub fn OneStepCoterminalSwaps::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : OneStepCoterminalSwaps = {
    base_: copy_one_step_base(self.base_),
    fixed_accruals_: self.fixed_accruals_.copy(),
    floating_accruals_: self.floating_accruals_.copy(),
    payment_times_: self.payment_times_.copy(),
    fixed_rate_: self.fixed_rate_,
    last_index_: self.last_index_,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
pub impl @products.MultiProductOneStep for OneStepCoterminalSwaps with fn base(
  self,
) {
  self.base_
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn suggested_numeraires(
  self,
) {
  @products.MultiProductOneStep::one_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn evolution(
  self,
) {
  // Return a snapshot of the C++ const reference, per K0033.
  copy_one_step_base(self.base_).evolution_description
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn possible_cash_flow_times(
  self,
) {
  OneStepCoterminalSwaps::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn number_of_products(
  self,
) {
  OneStepCoterminalSwaps::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  OneStepCoterminalSwaps::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn reset(
  self,
) {
  OneStepCoterminalSwaps::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  OneStepCoterminalSwaps::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoterminalSwaps with fn clone(
  self,
) {
  OneStepCoterminalSwaps::clone(self)
}
