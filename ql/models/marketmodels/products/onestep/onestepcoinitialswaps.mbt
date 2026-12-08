// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepcoinitialswaps.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/onestep/onestepcoinitialswaps.cpp.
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
pub struct OneStepCoinitialSwaps {
  priv base_ : @products.MultiProductOneStepBase
  priv fixed_accruals_ : Array[Double]
  priv floating_accruals_ : Array[Double]
  priv payment_times_ : Array[Double]
  priv fixed_rate_ : Double
  priv last_index_ : Int32
}

///|
fn copy_one_step_base(
  base : @products.MultiProductOneStepBase,
) -> @products.MultiProductOneStepBase {
  // Stored evolution descriptions come from the validating constructor, so
  // cloning them through it cannot fail for an unchanged base (K0033).
  let copied = try! @products.MultiProductOneStepBase::new(base.rate_times)
  copied.set_evolution_description(
    try! @marketmodels.EvolutionDescription::new(
      base.evolution_description.rate_times,
      evolution_times=base.evolution_description.evolution_times,
      relevance_rates=base.evolution_description.relevance_rates,
    ),
  )
  copied
}

///|
pub fn OneStepCoinitialSwaps::new(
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
pub fn OneStepCoinitialSwaps::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  // Return a snapshot of the C++ const reference, per K0033.
  self.payment_times_.copy()
}

///|
pub fn OneStepCoinitialSwaps::number_of_products(self : Self) -> Int32 {
  self.last_index_
}

///|
pub fn OneStepCoinitialSwaps::max_number_of_cash_flows_per_product_per_step(
  self : Self,
) -> Int32 {
  2 * self.last_index_
}

///|
pub fn OneStepCoinitialSwaps::reset(_self : Self) -> Unit {

}

///|
pub fn OneStepCoinitialSwaps::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  number_cash_flows_this_step.fill(0)
  for index_of_time in 0..<self.last_index_ {
    let libor_rate = current_state.forward_rate(index_of_time)
    for i in index_of_time..<self.last_index_ {
      let cash_flow_index = index_of_time * 2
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
pub fn OneStepCoinitialSwaps::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : OneStepCoinitialSwaps = {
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
pub impl @products.MultiProductOneStep for OneStepCoinitialSwaps with fn base(
  self,
) {
  self.base_
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn suggested_numeraires(
  self,
) {
  @products.MultiProductOneStep::one_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn evolution(
  self,
) {
  // Return a snapshot of the C++ const reference, per K0033.
  copy_one_step_base(self.base_).evolution_description
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn possible_cash_flow_times(
  self,
) {
  OneStepCoinitialSwaps::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn number_of_products(
  self,
) {
  OneStepCoinitialSwaps::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  OneStepCoinitialSwaps::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn reset(
  self,
) {
  OneStepCoinitialSwaps::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  OneStepCoinitialSwaps::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for OneStepCoinitialSwaps with fn clone(
  self,
) {
  OneStepCoinitialSwaps::clone(self)
}
