// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductinversefloater.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductinversefloater.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
pub struct MarketModelPathwiseInverseFloater {
  priv evolution : @marketmodels.EvolutionDescription
  priv fixed_accruals : Array[Double]
  priv floating_accruals : Array[Double]
  priv fixed_strikes : Array[Double]
  priv fixed_multipliers : Array[Double]
  priv floating_spreads : Array[Double]
  priv payment_times : Array[Double]
  priv multiplier : Double
  priv mut current_index : Int32
}

///|
pub fn MarketModelPathwiseInverseFloater::new(
  rate_times : ArrayView[Double],
  fixed_accruals : ArrayView[Double],
  floating_accruals : ArrayView[Double],
  fixed_strikes : ArrayView[Double],
  fixed_multipliers : ArrayView[Double],
  floating_spreads : ArrayView[Double],
  payment_times : ArrayView[Double],
  payer~ : Bool = true,
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  let rates = rate_times.length() - 1
  for
    (name, size) in [
      ("fixedAccruals", fixed_accruals.length()),
      ("floatingAccruals", floating_accruals.length()),
      ("fixedStrikes", fixed_strikes.length()),
      ("fixedMultipliers", fixed_multipliers.length()),
      ("floatingSpreads", floating_spreads.length()),
      ("paymentTimes", payment_times.length()),
    ] {
    @base.ql_require(
      size == rates,
      " Incorrect number of \{name} given, should be \{rates} not \{size}",
    )
  }
  {
    evolution: @marketmodels.EvolutionDescription::new(rate_times),
    fixed_accruals: fixed_accruals.to_owned(),
    floating_accruals: floating_accruals.to_owned(),
    fixed_strikes: fixed_strikes.to_owned(),
    fixed_multipliers: fixed_multipliers.to_owned(),
    floating_spreads: floating_spreads.to_owned(),
    payment_times: payment_times.to_owned(),
    multiplier: if payer {
      -1.0
    } else {
      1.0
    },
    current_index: 0,
  }
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn suggested_numeraires(
  self,
) {
  Array::makei(self.evolution.number_of_rates(), i => i)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn evolution(
  self,
) {
  // K0033: copy the const reference so callers cannot mutate the schedule.
  try! copy_pathwise_evolution(self.evolution)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn possible_cash_flow_times(
  self,
) {
  self.payment_times.copy()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn number_of_products(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn already_deflated(
  _self,
) {
  false
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn reset(
  self,
) {
  self.current_index = 0
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn next_time_step(
  self,
  current_state,
  counts,
  cash_flows,
) {
  let step = self.current_index
  let rates = self.evolution.number_of_rates()
  @base.ql_require(
    step < rates,
    "nextTimeStep: inverse floater step \{step} is out of range",
  )
  @base.ql_require(
    counts.length() > 0,
    "nextTimeStep: missing cash flow count for inverse floater",
  )
  let amount = pathwise_flow_amount(cash_flows, 0, rates + 1)
  counts[0] = 1
  for i in 1..<=rates {
    amount[i] = 0.0
  }
  let libor_rate = current_state.forward_rate(step)
  let fixed_multiplier = self.fixed_multipliers[step]
  let fixed_accrual = self.fixed_accruals[step]
  let floating_accrual = self.floating_accruals[step]
  let inverse_rate = self.fixed_strikes[step] - fixed_multiplier * libor_rate
  let inverse_coupon = (if inverse_rate < 0.0 { 0.0 } else { inverse_rate }) *
    fixed_accrual
  let floating_coupon = (libor_rate + self.floating_spreads[step]) *
    floating_accrual
  cash_flows[0][0] = @marketmodels.PathwiseCashFlow::new(step, amount)
  amount[0] = self.multiplier * (inverse_coupon - floating_coupon)
  amount[step + 1] = if inverse_coupon > 0.0 {
    self.multiplier * (-fixed_multiplier * fixed_accrual - floating_accrual)
  } else {
    -self.multiplier * floating_accrual
  }
  self.current_index += 1
  self.current_index == rates
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseInverseFloater with fn clone(
  self,
) {
  let copy : MarketModelPathwiseInverseFloater = {
    ..self,
    current_index: self.current_index,
  }
  copy as &@marketmodels.MarketModelPathwiseMultiProduct
}

///|
pub extend MarketModelPathwiseInverseFloater with @marketmodels.MarketModelPathwiseMultiProduct::{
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
