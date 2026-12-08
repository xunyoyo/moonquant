// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepratchet.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepratchet.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti

///|
pub struct MultiStepRatchet {
  priv product_base : @products.MultiProductMultiStepBase
  priv accruals : Array[Double]
  priv payment_times : Array[Double]
  priv gearing_of_floor : Double
  priv gearing_of_fixing : Double
  priv spread_of_floor : Double
  priv spread_of_fixing : Double
  priv multiplier : Double
  priv last_index : Int32
  priv initial_floor : Double
  priv mut floor : Double
  priv mut current_index : Int32
}

///|
pub fn MultiStepRatchet::new(
  rate_times : Array[Double],
  accruals : Array[Double],
  payment_times : Array[Double],
  gearing_of_floor : Double,
  gearing_of_fixing : Double,
  spread_of_floor : Double,
  spread_of_fixing : Double,
  initial_floor : Double,
  payer~ : Bool = true,
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    accruals: accruals.copy(),
    payment_times: payment_times.copy(),
    gearing_of_floor,
    gearing_of_fixing,
    spread_of_floor,
    spread_of_fixing,
    multiplier: if payer {
      1.0
    } else {
      -1.0
    },
    last_index: rate_times.length() - 1,
    initial_floor,
    floor: initial_floor,
    current_index: 0,
  }
}

///|
pub fn MultiStepRatchet::possible_cash_flow_times(self : Self) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepRatchet::number_of_products(_self : Self) -> Int32 {
  1
}

///|
pub fn MultiStepRatchet::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MultiStepRatchet::reset(self : Self) -> Unit {
  self.current_index = 0
  self.floor = self.initial_floor
}

///|
pub fn MultiStepRatchet::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise @base.QlError {
  let index = self.current_index
  let libor_rate = current_state.forward_rate(index)
  let floor_coupon = self.gearing_of_floor * self.floor + self.spread_of_floor
  let fixing_coupon = self.gearing_of_fixing * libor_rate +
    self.spread_of_fixing
  let current_coupon = if floor_coupon > fixing_coupon {
    floor_coupon
  } else {
    fixing_coupon
  }
  cash_flows_generated[0][0] = @marketmodels.CashFlow::new(
    index,
    self.multiplier * self.accruals[index] * current_coupon,
  )
  self.floor = current_coupon
  number_cash_flows_this_step[0] = 1
  self.current_index += 1
  self.current_index == self.last_index
}

///|
pub fn MultiStepRatchet::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepRatchet = {
    product_base: clone_multi_step_base(self.product_base),
    accruals: self.accruals.copy(),
    payment_times: self.payment_times.copy(),
    gearing_of_floor: self.gearing_of_floor,
    gearing_of_fixing: self.gearing_of_fixing,
    spread_of_floor: self.spread_of_floor,
    spread_of_fixing: self.spread_of_fixing,
    multiplier: self.multiplier,
    last_index: self.last_index,
    initial_floor: self.initial_floor,
    floor: self.floor,
    current_index: self.current_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepRatchet with fn base(self) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn possible_cash_flow_times(
  self,
) {
  MultiStepRatchet::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn number_of_products(
  self,
) {
  MultiStepRatchet::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepRatchet::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn reset(
  self,
) {
  MultiStepRatchet::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepRatchet::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepRatchet with fn clone(
  self,
) {
  MultiStepRatchet::clone(self)
}
