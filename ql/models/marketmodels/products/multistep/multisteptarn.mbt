// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multisteptarn.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multisteptarn.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Mark Joshi

///|
pub struct MultiStepTarn {
  priv product_base : @products.MultiProductMultiStepBase
  priv accruals : Array[Double]
  priv accruals_floating : Array[Double]
  priv payment_times : Array[Double]
  priv payment_times_floating : Array[Double]
  priv all_payment_times : Array[Double]
  priv total_coupon : Double
  priv strikes : Array[Double]
  priv multipliers : Array[Double]
  priv floating_spreads : Array[Double]
  priv last_index : Int32
  priv mut coupon_paid : Double
  priv mut current_index : Int32
}

///|
pub fn MultiStepTarn::new(
  rate_times : Array[Double],
  accruals : Array[Double],
  accruals_floating : Array[Double],
  payment_times : Array[Double],
  payment_times_floating : Array[Double],
  total_coupon : Double,
  strikes : Array[Double],
  multipliers : Array[Double],
  floating_spreads : Array[Double],
) -> Self raise @base.QlError {
  let expected = rate_times.length() - 1
  @base.ql_require(
    accruals.length() == expected,
    "missized accruals in MultiStepTARN",
  )
  @base.ql_require(
    accruals_floating.length() == expected,
    "missized accrualsFloating in MultiStepTARN",
  )
  @base.ql_require(
    payment_times.length() == expected,
    "missized paymentTimes in MultiStepTARN",
  )
  @base.ql_require(
    payment_times_floating.length() == expected,
    "missized paymentTimesFloating in MultiStepTARN",
  )
  @base.ql_require(
    strikes.length() == expected,
    "missized strikes in MultiStepTARN",
  )
  @base.ql_require(
    floating_spreads.length() == expected,
    "missized floatingSpreads in MultiStepTARN",
  )
  let all_payment_times = payment_times.copy()
  for i in 0..<payment_times_floating.length() {
    // The QuantLib implementation appends paymentTimes[i] here.
    all_payment_times.push(payment_times[i])
  }
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    accruals: accruals.copy(),
    accruals_floating: accruals_floating.copy(),
    payment_times: payment_times.copy(),
    payment_times_floating: payment_times_floating.copy(),
    all_payment_times,
    total_coupon,
    strikes: strikes.copy(),
    multipliers: multipliers.copy(),
    floating_spreads: floating_spreads.copy(),
    last_index: accruals.length(),
    coupon_paid: 0.0,
    current_index: 0,
  }
}

///|
pub fn MultiStepTarn::possible_cash_flow_times(self : Self) -> Array[Double] {
  self.all_payment_times.copy()
}

///|
pub fn MultiStepTarn::number_of_products(_self : Self) -> Int32 {
  1
}

///|
pub fn MultiStepTarn::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  2
}

///|
pub fn MultiStepTarn::reset(self : Self) -> Unit {
  self.current_index = 0
  self.coupon_paid = 0.0
}

///|
pub fn MultiStepTarn::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise @base.QlError {
  let index = self.current_index
  let libor_rate = current_state.forward_rate(index)
  let floating_amount = (libor_rate + self.floating_spreads[index]) *
    self.accruals_floating[index]
  let obvious_coupon = (self.strikes[index] -
    self.multipliers[index] * libor_rate).max(0.0) *
    self.accruals[index]
  self.coupon_paid += obvious_coupon
  cash_flows_generated[0][0] = @marketmodels.CashFlow::new(
    self.last_index + index,
    floating_amount,
  )
  let done = !(self.coupon_paid < self.total_coupon &&
    self.current_index + 1 < self.last_index)
  let coupon = if done {
    obvious_coupon + (self.total_coupon - self.coupon_paid)
  } else {
    obvious_coupon
  }
  cash_flows_generated[0][1] = @marketmodels.CashFlow::new(index, -coupon)
  number_cash_flows_this_step[0] = 2
  self.current_index += 1
  done
}

///|
pub fn MultiStepTarn::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepTarn = {
    product_base: clone_multi_step_base(self.product_base),
    accruals: self.accruals.copy(),
    accruals_floating: self.accruals_floating.copy(),
    payment_times: self.payment_times.copy(),
    payment_times_floating: self.payment_times_floating.copy(),
    all_payment_times: self.all_payment_times.copy(),
    total_coupon: self.total_coupon,
    strikes: self.strikes.copy(),
    multipliers: self.multipliers.copy(),
    floating_spreads: self.floating_spreads.copy(),
    last_index: self.last_index,
    coupon_paid: self.coupon_paid,
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepTarn with fn base(self) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn possible_cash_flow_times(
  self,
) {
  MultiStepTarn::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn number_of_products(
  self,
) {
  MultiStepTarn::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepTarn::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn reset(
  self,
) {
  MultiStepTarn::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepTarn::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepTarn with fn clone(
  self,
) {
  MultiStepTarn::clone(self)
}
