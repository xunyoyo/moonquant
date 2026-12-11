// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductswaption.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
priv struct CoterminalSwaptionsPath {
  evolution : @marketmodels.EvolutionDescription
  strikes : Array[Double]
  mut current_index : Int32
}

///|
fn CoterminalSwaptionsPath::new(
  rate_times : ArrayView[Double],
  strikes : ArrayView[Double],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  @base.ql_require(
    strikes.length() == rate_times.length() - 1,
    "strikes.size()<> numberOfRates",
  )
  {
    evolution: @marketmodels.EvolutionDescription::new(rate_times),
    strikes: strikes.to_owned(),
    current_index: 0,
  }
}

///|
fn CoterminalSwaptionsPath::prepare_cash_flow(
  self : Self,
  current_state : &@marketmodels.CurveState,
  counts : Array[Int32],
  cash_flows : Array[Array[@marketmodels.PathwiseCashFlow]],
) -> Array[Double] raise @base.QlError {
  let step = self.current_index
  let rates = self.strikes.length()
  @base.ql_require(
    step < rates,
    "nextTimeStep: swaption step \{step} is out of range",
  )
  let swap_rate = current_state.coterminal_swap_rate(step)
  let amount = pathwise_flow_amount(cash_flows, step, 1)
  cash_flows[step][0] = @marketmodels.PathwiseCashFlow::new(step, amount)
  let annuity = current_state.coterminal_swap_annuity(step, step)
  amount[0] = (swap_rate - self.strikes[step]) * annuity
  counts.fill(0)
  if amount[0] > 0.0 {
    // D0317: both buffers must contain the entries written for an exercised option.
    @base.ql_require(
      step < counts.length(),
      "nextTimeStep: missing cash flow count for swaption \{step}",
    )
    @base.ql_require(
      amount.length() > rates,
      "nextTimeStep: cash flow amount for swaption \{step} needs \{rates + 1} entries",
    )
    counts[step] = 1
    for i in 1..<=rates {
      amount[i] = 0.0
    }
  }
  amount
}

///|
pub struct MarketModelPathwiseCoterminalSwaptionsDeflated {
  priv path : CoterminalSwaptionsPath
}

///|
pub fn MarketModelPathwiseCoterminalSwaptionsDeflated::new(
  rate_times : ArrayView[Double],
  strikes : ArrayView[Double],
) -> Self raise @base.QlError {
  { path: CoterminalSwaptionsPath::new(rate_times, strikes), }
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn suggested_numeraires(
  self,
) {
  Array::makei(self.path.strikes.length(), i => i)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn evolution(
  self,
) {
  // K0033: copy the const reference so callers cannot mutate the schedule.
  try! copy_pathwise_evolution(self.path.evolution)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn possible_cash_flow_times(
  self,
) {
  self.path.evolution.rate_times()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn number_of_products(
  self,
) {
  self.path.strikes.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn already_deflated(
  _self,
) {
  false
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn reset(
  self,
) {
  self.path.current_index = 0
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn next_time_step(
  self,
  current_state,
  counts,
  cash_flows,
) {
  let path = self.path
  let step = path.current_index
  let rates = path.strikes.length()
  let amount = path.prepare_cash_flow(current_state, counts, cash_flows)
  if amount[0] > 0.0 {
    let strike = path.strikes[step]
    let taus = path.evolution.rate_taus
    for k in step..<rates {
      amount[k + 1] = taus[k] * current_state.discount_ratio(k + 1, step)
      let multiplier = -taus[k] * current_state.discount_ratio(k + 1, k)
      for l in k..<rates {
        amount[k + 1] += (current_state.forward_rate(l) - strike) *
          taus[l] *
          multiplier *
          current_state.discount_ratio(l + 1, step)
      }
    }
  }
  path.current_index += 1
  path.current_index == rates
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsDeflated with fn clone(
  self,
) {
  let path = self.path
  let copy : MarketModelPathwiseCoterminalSwaptionsDeflated = {
    path: { ..path, current_index: path.current_index, },
  }
  copy as &@marketmodels.MarketModelPathwiseMultiProduct
}

///|
pub extend MarketModelPathwiseCoterminalSwaptionsDeflated with @marketmodels.MarketModelPathwiseMultiProduct::{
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

///|
pub struct MarketModelPathwiseCoterminalSwaptionsNumericalDeflated {
  priv path : CoterminalSwaptionsPath
  priv bump_size : Double
  priv up : @curvestates.LMMCurveState
  priv down : @curvestates.LMMCurveState
}

///|
pub fn MarketModelPathwiseCoterminalSwaptionsNumericalDeflated::new(
  rate_times : ArrayView[Double],
  strikes : ArrayView[Double],
  bump_size : Double,
) -> Self raise @base.QlError {
  let up = @curvestates.LMMCurveState::new(rate_times)
  let down = @curvestates.LMMCurveState::new(rate_times)
  {
    path: CoterminalSwaptionsPath::new(rate_times, strikes),
    bump_size,
    up,
    down,
  }
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn suggested_numeraires(
  self,
) {
  Array::makei(self.path.strikes.length(), i => i)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn evolution(
  self,
) {
  // K0033: copy the const reference so callers cannot mutate the schedule.
  try! copy_pathwise_evolution(self.path.evolution)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn possible_cash_flow_times(
  self,
) {
  self.path.evolution.rate_times()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn number_of_products(
  self,
) {
  self.path.strikes.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn already_deflated(
  _self,
) {
  false
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn reset(
  self,
) {
  self.path.current_index = 0
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn next_time_step(
  self,
  current_state,
  counts,
  cash_flows,
) {
  let path = self.path
  let step = path.current_index
  let rates = path.strikes.length()
  let amount = path.prepare_cash_flow(current_state, counts, cash_flows)
  if amount[0] > 0.0 {
    let strike = path.strikes[step]
    let bump = self.bump_size
    for k in step..<rates {
      let forwards = current_state.forward_rates().copy()
      @base.ql_require(
        k < forwards.length(),
        "nextTimeStep: swaption forward rate \{k} is out of range",
      )
      forwards[k] += bump
      self.up.set_on_forward_rates(forwards)
      forwards[k] -= bump
      forwards[k] -= bump
      self.down.set_on_forward_rates(forwards)
      let up_rate = self.up.coterminal_swap_rate(step)
      let up_annuity = self.up.coterminal_swap_annuity(step, step)
      let up_value = (up_rate - strike) * up_annuity
      let down_rate = self.down.coterminal_swap_rate(step)
      let down_annuity = self.down.coterminal_swap_annuity(step, step)
      let down_value = (down_rate - strike) * down_annuity
      amount[k + 1] = (up_value - down_value) / (2.0 * bump)
    }
  }
  path.current_index += 1
  path.current_index == rates
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with fn clone(
  self,
) {
  let path = self.path
  let rate_times = path.evolution.rate_times
  // Each bump overwrites both scratch curves from the current path's forwards.
  let copy : MarketModelPathwiseCoterminalSwaptionsNumericalDeflated = {
    path: { ..path, current_index: path.current_index, },
    bump_size: self.bump_size,
    up: try! @curvestates.LMMCurveState::new(rate_times),
    down: try! @curvestates.LMMCurveState::new(rate_times),
  }
  copy as &@marketmodels.MarketModelPathwiseMultiProduct
}

///|
pub extend MarketModelPathwiseCoterminalSwaptionsNumericalDeflated with @marketmodels.MarketModelPathwiseMultiProduct::{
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
