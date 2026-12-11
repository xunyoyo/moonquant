// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductswap.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
pub struct MarketModelPathwiseSwap {
  priv evolution : @marketmodels.EvolutionDescription
  priv accruals : Array[Double]
  priv strikes : Array[Double]
  priv multiplier : Double
  priv mut current_index : Int32
}

///|
pub fn MarketModelPathwiseSwap::new(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  strikes : ArrayView[Double],
  multiplier~ : Double = 1.0,
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  let rates = rate_times.length() - 1
  let expanded_accruals = match accruals {
    [accrual] => Array::make(rates, accrual)
    _ => accruals.to_owned()
  }
  @base.ql_require(
    expanded_accruals.length() == rates,
    "accruals.size() does not equal numberOfRates or 1",
  )
  // K0078: pathwiseproductswap.cpp:59 checks the original strike vector after expansion.
  @base.ql_require(
    strikes.length() == rates,
    "strikes.size() does not equal numberOfRates or 1",
  )
  {
    evolution: @marketmodels.EvolutionDescription::new(rate_times),
    accruals: expanded_accruals,
    strikes: strikes.to_owned(),
    multiplier,
    current_index: 0,
  }
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn suggested_numeraires(
  self,
) {
  Array::makei(self.evolution.number_of_rates(), i => i)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn evolution(
  self,
) {
  // K0033: copy the const reference so callers cannot mutate the schedule.
  try! copy_pathwise_evolution(self.evolution)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn possible_cash_flow_times(
  self,
) {
  // Keep the initial rate time for indexing. Payments start at index 1.
  self.evolution.rate_times()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn number_of_products(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn already_deflated(
  _self,
) {
  false
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn reset(
  self,
) {
  self.current_index = 0
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn next_time_step(
  self,
  current_state,
  counts,
  cash_flows,
) {
  let step = self.current_index
  let rates = self.evolution.number_of_rates()
  @base.ql_require(
    step < rates,
    "nextTimeStep: swap step \{step} is out of range",
  )
  let libor_rate = current_state.forward_rate(step)
  @base.ql_require(
    counts.length() > 0,
    "nextTimeStep: missing cash flow count for swap",
  )
  let amount = pathwise_flow_amount(cash_flows, 0, rates + 1)
  cash_flows[0][0] = @marketmodels.PathwiseCashFlow::new(step + 1, amount)
  let accrual = self.accruals[step]
  amount[0] = (libor_rate - self.strikes[step]) * accrual * self.multiplier
  counts[0] = 1
  for i in 1..<=rates {
    amount[i] = 0.0
  }
  amount[step + 1] = accrual * self.multiplier
  self.current_index += 1
  self.current_index == self.strikes.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseSwap with fn clone(
  self,
) {
  let copy : MarketModelPathwiseSwap = {
    ..self,
    current_index: self.current_index,
  }
  copy as &@marketmodels.MarketModelPathwiseMultiProduct
}

///|
pub extend MarketModelPathwiseSwap with @marketmodels.MarketModelPathwiseMultiProduct::{
  suggested_numeraires,
  evolution,
  possible_cash_flow_times,
  number_of_products,
  max_number_of_cash_flows_per_product_per_step,
  already_deflated,
  reset,
  next_time_step,
  clone,
}
