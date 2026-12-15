// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductcaplet.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductcaplet.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
priv struct CapletSchedule {
  evolution : @marketmodels.EvolutionDescription
  accruals : Array[Double]
  payments : Array[Double]
  strikes : Array[Double]
}

///|
fn CapletSchedule::new(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  payments : ArrayView[Double],
  strikes : ArrayView[Double],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  @marketmodels.checkIncreasingTimes(payments)
  let n = accruals.length()
  @base.ql_require(
    rate_times.length() == n + 1,
    "rateTimes.size()<> numberOfRates+1",
  )
  @base.ql_require(
    payments.length() == n,
    "paymentTimes.size()<> numberOfRates",
  )
  @base.ql_require(strikes.length() == n, "strikes.size()<> numberOfRates")
  {
    evolution: @marketmodels.EvolutionDescription::new(rate_times),
    accruals: accruals.to_owned(),
    payments: payments.to_owned(),
    strikes: strikes.to_owned(),
  }
}

///|
fn CapletSchedule::generate(
  self : Self,
  step : Int32,
  state : &@marketmodels.CurveState,
  counts : Array[Int32],
  flows : Array[Array[@marketmodels.PathwiseCashFlow]],
  deflated~ : Bool,
) -> Unit raise @base.QlError {
  let n = self.accruals.length()
  @base.ql_require(step < n, "nextTimeStep: caplet path is complete")
  let libor = state.forward_rate(step)
  let amount = pathwise_flow_amount(flows, step, 1)
  flows[step][0] = @marketmodels.PathwiseCashFlow::new(step, amount)
  let payoff = (libor - self.strikes[step]) * self.accruals[step]
  amount[0] = if deflated {
    payoff * state.discount_ratio(step + 1, 0)
  } else {
    payoff
  }
  counts.fill(0)
  if amount[0] > 0.0 {
    @base.ql_require(
      counts.length() > step && amount.length() > n,
      "nextTimeStep: insufficient caplet output storage",
    )
    counts[step] = 1
    for i in 1..<=n {
      amount[i] = 0.0
    }
    amount[step + 1] = if deflated {
      self.accruals[step] * state.discount_ratio(step + 1, 0)
    } else {
      self.accruals[step]
    }
    if deflated {
      for i in 0..<=step {
        amount[i + 1] -= self.accruals[i] *
          state.discount_ratio(i + 1, i) *
          amount[0]
      }
    }
  }
}

///|
pub struct MarketModelPathwiseMultiCaplet {
  priv schedule : CapletSchedule
  priv mut step : Int32
}

///|
pub fn MarketModelPathwiseMultiCaplet::new(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  payments : ArrayView[Double],
  strikes : ArrayView[Double],
) -> Self raise @base.QlError {
  {
    schedule: CapletSchedule::new(rate_times, accruals, payments, strikes),
    step: 0,
  }
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn suggested_numeraires(
  self,
) {
  Array::makei(self.schedule.accruals.length(), i => i + 1)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn evolution(
  self,
) {
  try! copy_pathwise_evolution(self.schedule.evolution)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn possible_cash_flow_times(
  self,
) {
  self.schedule.payments.copy()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn number_of_products(
  self,
) {
  self.schedule.accruals.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn already_deflated(
  _self,
) {
  false
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn reset(
  self,
) {
  self.step = 0
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn next_time_step(
  self,
  state,
  counts,
  flows,
) {
  self.schedule.generate(self.step, state, counts, flows, deflated=false)
  self.step += 1
  self.step == self.schedule.accruals.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiCaplet with fn clone(
  self,
) {
  let copy : MarketModelPathwiseMultiCaplet = { ..self, step: self.step, }
  copy
}

///|
pub extend MarketModelPathwiseMultiCaplet with @marketmodels.MarketModelPathwiseMultiProduct::{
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
pub struct MarketModelPathwiseMultiDeflatedCaplet {
  priv schedule : CapletSchedule
  priv mut step : Int32
}

///|
pub fn MarketModelPathwiseMultiDeflatedCaplet::new(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  payments : ArrayView[Double],
  strikes : ArrayView[Double],
) -> Self raise @base.QlError {
  {
    schedule: CapletSchedule::new(rate_times, accruals, payments, strikes),
    step: 0,
  }
}

///|
pub fn MarketModelPathwiseMultiDeflatedCaplet::with_strike(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  payments : ArrayView[Double],
  strike : Double,
) -> Self raise @base.QlError {
  MarketModelPathwiseMultiDeflatedCaplet::new(
    rate_times,
    accruals,
    payments,
    Array::make(accruals.length(), strike),
  )
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn suggested_numeraires(
  self,
) {
  Array::makei(self.schedule.accruals.length(), i => i)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn evolution(
  self,
) {
  try! copy_pathwise_evolution(self.schedule.evolution)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn possible_cash_flow_times(
  self,
) {
  self.schedule.payments.copy()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn number_of_products(
  self,
) {
  self.schedule.accruals.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn already_deflated(
  _self,
) {
  true
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn reset(
  self,
) {
  self.step = 0
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn next_time_step(
  self,
  state,
  counts,
  flows,
) {
  self.schedule.generate(self.step, state, counts, flows, deflated=true)
  self.step += 1
  self.step == self.schedule.accruals.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCaplet with fn clone(
  self,
) {
  let copy : MarketModelPathwiseMultiDeflatedCaplet = {
    ..self,
    step: self.step,
  }
  copy
}

///|
pub extend MarketModelPathwiseMultiDeflatedCaplet with @marketmodels.MarketModelPathwiseMultiProduct::{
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
pub struct MarketModelPathwiseMultiDeflatedCap {
  priv underlying : MarketModelPathwiseMultiDeflatedCaplet
  priv ranges : Array[(Int32, Int32)]
  priv counts : Array[Int32]
  priv flows : Array[Array[@marketmodels.PathwiseCashFlow]]
}

///|
pub fn MarketModelPathwiseMultiDeflatedCap::new(
  rate_times : ArrayView[Double],
  accruals : ArrayView[Double],
  payments : ArrayView[Double],
  strike : Double,
  starts_and_ends : ArrayView[(Int32, Int32)],
) -> Self raise @base.QlError {
  let underlying = MarketModelPathwiseMultiDeflatedCaplet::with_strike(
    rate_times, accruals, payments, strike,
  )
  let n = accruals.length()
  for j, range in starts_and_ends {
    let (start, end) = range
    @base.ql_require(
      start >= 0 && start < end,
      "a cap must start before it ends: \{j}\{start}\{end}",
    )
    @base.ql_require(
      end <= n,
      "a cap must end when the underlying caplets: \{j}\{start}\{end}",
    )
  }
  {
    underlying,
    ranges: starts_and_ends.to_owned(),
    counts: Array::make(n, 0),
    flows: Array::makei(n, _ => {
      [@marketmodels.PathwiseCashFlow::new(0, Array::make(n + 1, 0.0))]
    }),
  }
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn suggested_numeraires(
  self,
) {
  self.underlying.suggested_numeraires()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn evolution(
  self,
) {
  self.underlying.evolution()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn possible_cash_flow_times(
  self,
) {
  self.underlying.possible_cash_flow_times()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn number_of_products(
  self,
) {
  self.ranges.length()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn already_deflated(
  _self,
) {
  true
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn reset(
  self,
) {
  self.underlying.reset()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn next_time_step(
  self,
  state,
  counts,
  flows,
) {
  let done = self.underlying.next_time_step(state, self.counts, self.flows)
  @base.ql_require(
    counts.length() >= self.ranges.length(),
    "nextTimeStep: missing cap counts",
  )
  for k in 0..<self.ranges.length() {
    counts[k] = 0
  }
  for j, count in self.counts {
    if count > 0 {
      for k, range in self.ranges {
        let (start, end) = range
        if start <= j && j < end {
          @base.ql_require(
            k < flows.length() && flows[k].length() > 0,
            "nextTimeStep: missing cap cash flow",
          )
          let flow = self.flows[j][0]
          flows[k][0] = @marketmodels.PathwiseCashFlow::new(
            flow.time_index,
            flow.amount.copy(),
          )
          counts[k] = 1
        }
      }
    }
  }
  done
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseMultiDeflatedCap with fn clone(
  self,
) {
  let underlying : MarketModelPathwiseMultiDeflatedCaplet = {
    ..self.underlying,
    step: self.underlying.step,
  }
  let copy : MarketModelPathwiseMultiDeflatedCap = {
    ..self,
    underlying,
    counts: self.counts.copy(),
    flows: self.flows.map(row => {
      row.map(flow => {
        @marketmodels.PathwiseCashFlow::new(flow.time_index, flow.amount.copy())
      })
    }),
  }
  copy
}

///|
pub extend MarketModelPathwiseMultiDeflatedCap with @marketmodels.MarketModelPathwiseMultiProduct::{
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
