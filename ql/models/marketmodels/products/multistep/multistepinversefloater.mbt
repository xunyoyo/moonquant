// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepinversefloater.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepinversefloater.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti

///|
pub struct MultiStepInverseFloater {
  priv product_base : @products.MultiProductMultiStepBase
  priv fixed_accruals : Array[Double]
  priv floating_accruals : Array[Double]
  priv fixed_strikes : Array[Double]
  priv fixed_multipliers : Array[Double]
  priv floating_spreads : Array[Double]
  priv payment_times : Array[Double]
  priv multiplier : Double
  priv last_index : Int32
  priv mut current_index : Int32
}

///|
pub fn MultiStepInverseFloater::new(
  rate_times : Array[Double],
  fixed_accruals : Array[Double],
  floating_accruals : Array[Double],
  fixed_strikes : Array[Double],
  fixed_multipliers : Array[Double],
  floating_spreads : Array[Double],
  payment_times : Array[Double],
  payer~ : Bool = true,
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  let last_index = rate_times.length() - 1
  @base.ql_require(
    fixed_accruals.length() == last_index,
    " Incorrect number of fixedAccruals given, should be {last_index} not {fixed_accruals.length()}",
  )
  @base.ql_require(
    floating_accruals.length() == last_index,
    " Incorrect number of floatingAccruals given, should be {last_index} not {floating_accruals.length()}",
  )
  @base.ql_require(
    fixed_strikes.length() == last_index,
    " Incorrect number of fixedStrikes given, should be {last_index} not {fixed_strikes.length()}",
  )
  @base.ql_require(
    fixed_multipliers.length() == last_index,
    " Incorrect number of fixedMultipliers given, should be {last_index} not {fixed_multipliers.length()}",
  )
  @base.ql_require(
    floating_spreads.length() == last_index,
    " Incorrect number of floatingSpreads given, should be {last_index} not {floating_spreads.length()}",
  )
  @base.ql_require(
    payment_times.length() == last_index,
    " Incorrect number of paymentTimes given, should be {last_index} not {payment_times.length()}",
  )
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    fixed_accruals: fixed_accruals.copy(),
    floating_accruals: floating_accruals.copy(),
    fixed_strikes: fixed_strikes.copy(),
    fixed_multipliers: fixed_multipliers.copy(),
    floating_spreads: floating_spreads.copy(),
    payment_times: payment_times.copy(),
    multiplier: if payer {
      -1.0
    } else {
      1.0
    },
    last_index,
    current_index: 0,
  }
}

///|
pub fn MultiStepInverseFloater::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepInverseFloater::number_of_products(_self : Self) -> Int32 {
  1
}

///|
pub fn MultiStepInverseFloater::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MultiStepInverseFloater::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn MultiStepInverseFloater::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise @base.QlError {
  let index = self.current_index
  let libor_rate = current_state.forward_rate(index)
  let inverse_floating_amount = self.fixed_strikes[index] -
    self.fixed_multipliers[index] * libor_rate
  let inverse_floating_coupon = (if inverse_floating_amount > 0.0 {
      inverse_floating_amount
    } else {
      0.0
    }) *
    self.fixed_accruals[index]
  let floating_coupon = (libor_rate + self.floating_spreads[index]) *
    self.floating_accruals[index]
  cash_flows_generated[0][0] = @marketmodels.CashFlow::new(
    index,
    self.multiplier * (inverse_floating_coupon - floating_coupon),
  )
  number_cash_flows_this_step[0] = 1
  self.current_index += 1
  self.current_index == self.last_index
}

///|
pub fn MultiStepInverseFloater::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepInverseFloater = {
    product_base: clone_multi_step_base(self.product_base),
    fixed_accruals: self.fixed_accruals.copy(),
    floating_accruals: self.floating_accruals.copy(),
    fixed_strikes: self.fixed_strikes.copy(),
    fixed_multipliers: self.fixed_multipliers.copy(),
    floating_spreads: self.floating_spreads.copy(),
    payment_times: self.payment_times.copy(),
    multiplier: self.multiplier,
    last_index: self.last_index,
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepInverseFloater with fn base(
  self,
) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn possible_cash_flow_times(
  self,
) {
  MultiStepInverseFloater::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn number_of_products(
  self,
) {
  MultiStepInverseFloater::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepInverseFloater::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn reset(
  self,
) {
  MultiStepInverseFloater::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepInverseFloater::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepInverseFloater with fn clone(
  self,
) {
  MultiStepInverseFloater::clone(self)
}
