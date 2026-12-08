// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepperiodcapletswaptions.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multistepperiodcapletswaptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
pub struct MultiStepPeriodCapletSwaptions {
  priv product_base : @products.MultiProductMultiStepBase
  priv payment_times : Array[Double]
  priv forward_option_payment_times : Array[Double]
  priv swaption_payment_times : Array[Double]
  priv forward_payoffs : Array[&@instruments.StrikedTypePayoff]
  priv swap_payoffs : Array[&@instruments.StrikedTypePayoff]
  priv last_index : Int32
  priv period : Int32
  priv offset : Int32
  priv number_fras : Int32
  priv number_big_fras : Int32
  priv mut current_index : Int32
  priv mut product_index : Int32
}

///|
pub fn MultiStepPeriodCapletSwaptions::new(
  rate_times : Array[Double],
  forward_option_payment_times : Array[Double],
  swaption_payment_times : Array[Double],
  forward_payoffs : Array[&@instruments.StrikedTypePayoff],
  swap_payoffs : Array[&@instruments.StrikedTypePayoff],
  period : Int32,
  offset : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(
    rate_times.length() >= 2,
    "we need at least two rate times in MultiStepPeriodCapletSwaptions ",
  )
  @marketmodels.checkIncreasingTimes(forward_option_payment_times)
  @marketmodels.checkIncreasingTimes(swaption_payment_times)
  let last_index = rate_times.length() - 1
  let number_fras = last_index
  let number_big_fras = (number_fras - offset) / period
  @base.ql_require(
    offset < period,
    "the offset must be less then the period in MultiStepPeriodCapletSwaptions ",
  )
  @base.ql_require(
    number_big_fras > 0,
    "we must have at least one FRA after the periodizing in  MultiStepPeriodCapletSwaptions ",
  )
  @base.ql_require(
    forward_option_payment_times.length() == number_big_fras,
    "we must have precisely one payment time for each forward option  MultiStepPeriodCapletSwaptions ",
  )
  @base.ql_require(
    forward_payoffs.length() == number_big_fras,
    "we must have precisely one payoff  for each forward option  MultiStepPeriodCapletSwaptions ",
  )
  @base.ql_require(
    swaption_payment_times.length() == number_big_fras,
    "we must have precisely one payment time for each swaption in MultiStepPeriodCapletSwaptions ",
  )
  @base.ql_require(
    swap_payoffs.length() == number_big_fras,
    "we must have precisely one payoff  for each swaption in  MultiStepPeriodCapletSwaptions ",
  )
  let payment_times = forward_option_payment_times.copy()
  for time in swaption_payment_times {
    payment_times.push(time)
  }
  {
    product_base: @products.MultiProductMultiStepBase::new(rate_times),
    payment_times,
    forward_option_payment_times: forward_option_payment_times.copy(),
    swaption_payment_times: swaption_payment_times.copy(),
    forward_payoffs: forward_payoffs.copy(),
    swap_payoffs: swap_payoffs.copy(),
    last_index,
    period,
    offset,
    number_fras,
    number_big_fras,
    current_index: 0,
    product_index: 0,
  }
}

///|
pub fn MultiStepPeriodCapletSwaptions::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times.copy()
}

///|
pub fn MultiStepPeriodCapletSwaptions::number_of_products(self : Self) -> Int32 {
  self.number_big_fras * 2
}

///|
pub fn MultiStepPeriodCapletSwaptions::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MultiStepPeriodCapletSwaptions::reset(self : Self) -> Unit {
  self.current_index = 0
  self.product_index = 0
}

///|
pub fn MultiStepPeriodCapletSwaptions::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  for i in 0..<number_cash_flows_this_step.length() {
    number_cash_flows_this_step[i] = 0
  }
  let index = self.current_index
  if index >= self.offset && (index - self.offset) % self.period == 0 {
    let product_index = self.product_index
    let discount_ratio = current_state.discount_ratio(
      index + self.period,
      index,
    )
    let tau = self.product_base.rate_times[index + self.period] -
      self.product_base.rate_times[index]
    let forward = (1.0 / discount_ratio - 1.0) / tau
    let value = @valuation.Payoff::evaluate(
        self.forward_payoffs[product_index],
        forward,
      ) *
      tau *
      current_state.discount_ratio(index + self.period, index)
    if value > 0.0 {
      number_cash_flows_this_step[product_index] = 1
      cash_flows_generated[product_index][0] = @marketmodels.CashFlow::new(
        product_index, value,
      )
    }

    let number_periods = self.number_big_fras - product_index
    let mut annuity = 0.0
    let end_discount = current_state.discount_ratio(
      index + number_periods * self.period,
      index,
    )
    for i in 0..<number_periods {
      let start_rate = index + i * self.period
      let end_rate = index + (i + 1) * self.period
      let period_tau = self.product_base.rate_times[end_rate] -
        self.product_base.rate_times[start_rate]
      annuity += period_tau * current_state.discount_ratio(end_rate, index)
    }
    let swap_rate = (1.0 - end_discount) / annuity
    let swaption_value = @valuation.Payoff::evaluate(
        self.swap_payoffs[product_index],
        swap_rate,
      ) *
      annuity
    if swaption_value > 0.0 {
      let swaption_product = product_index + self.number_big_fras
      number_cash_flows_this_step[swaption_product] = 1
      cash_flows_generated[swaption_product][0] = @marketmodels.CashFlow::new(
        swaption_product, swaption_value,
      )
    }
    self.product_index += 1
  }
  self.current_index += 1
  self.product_index >= self.number_big_fras
}

///|
pub fn MultiStepPeriodCapletSwaptions::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiStepPeriodCapletSwaptions = {
    product_base: clone_multi_step_base(self.product_base),
    payment_times: self.payment_times.copy(),
    forward_option_payment_times: self.forward_option_payment_times.copy(),
    swaption_payment_times: self.swaption_payment_times.copy(),
    forward_payoffs: self.forward_payoffs.copy(),
    swap_payoffs: self.swap_payoffs.copy(),
    last_index: self.last_index,
    period: self.period,
    offset: self.offset,
    number_fras: self.number_fras,
    number_big_fras: self.number_big_fras,
    current_index: self.current_index,
    product_index: self.product_index,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
impl @products.MultiProductMultiStep for MultiStepPeriodCapletSwaptions with fn base(
  self,
) {
  self.product_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn evolution(
  self,
) {
  @products.MultiProductMultiStep::multi_step_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn suggested_numeraires(
  self,
) {
  @products.MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn possible_cash_flow_times(
  self,
) {
  MultiStepPeriodCapletSwaptions::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn number_of_products(
  self,
) {
  MultiStepPeriodCapletSwaptions::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiStepPeriodCapletSwaptions::max_number_of_cash_flows_per_product_per_step(
    self,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn reset(
  self,
) {
  MultiStepPeriodCapletSwaptions::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiStepPeriodCapletSwaptions::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiStepPeriodCapletSwaptions with fn clone(
  self,
) {
  MultiStepPeriodCapletSwaptions::clone(self)
}
