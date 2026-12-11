// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductcashrebate.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductcashrebate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
fn copy_pathwise_evolution(
  evolution : @marketmodels.EvolutionDescription,
) -> @marketmodels.EvolutionDescription raise @base.QlError {
  @marketmodels.EvolutionDescription::new(
    evolution.rate_times,
    evolution_times=evolution.evolution_times,
    relevance_rates=evolution.relevance_rates,
  )
}

///|
// D0317: a missing slot or amount component would be an out-of-bounds write in C++.
fn pathwise_flow_amount(
  cash_flows : Array[Array[@marketmodels.PathwiseCashFlow]],
  product : Int32,
  min_size : Int32,
) -> Array[Double] raise @base.QlError {
  guard cash_flows.get(product) is Some([flow, ..]) else {
    return @base.ql_fail(
      "nextTimeStep: missing cash flow slot for product \{product}",
    )
  }
  @base.ql_require(
    flow.amount.length() >= min_size,
    "nextTimeStep: cash flow amount for product \{product} needs \{min_size} entries",
  )
  flow.amount
}

///|
pub struct MarketModelPathwiseCashRebate {
  priv evolution : @marketmodels.EvolutionDescription
  priv payment_times : Array[Double]
  priv amounts : @linear_algebra.Matrix
  priv number_of_products : Int32
  priv mut current_index : Int32
}

///|
pub fn MarketModelPathwiseCashRebate::new(
  evolution : @marketmodels.EvolutionDescription,
  payment_times : ArrayView[Double],
  amounts : @linear_algebra.Matrix,
  number_of_products : Int32,
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(payment_times)
  @base.ql_require(
    amounts.rows() == number_of_products,
    "the number of rows in the matrix must equal the number of products",
  )
  @base.ql_require(
    amounts.columns() == payment_times.length(),
    "the number of columns in the matrix must equal the number of payment times",
  )
  @base.ql_require(
    evolution.number_of_steps() == payment_times.length(),
    "the number of evolution times must equal the number of payment times",
  )
  {
    evolution: copy_pathwise_evolution(evolution),
    payment_times: payment_times.to_owned(),
    amounts: amounts.copy(),
    number_of_products,
    current_index: 0,
  }
}

///|
/// Checked form of the QL_FAIL in pathwiseproductcashrebate.cpp:80 (K0059).
pub fn MarketModelPathwiseCashRebate::suggested_numeraires_checked(
  _self : Self,
) -> Array[Int32] raise @base.QlError {
  @base.ql_fail("not implemented (yet?)")
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn suggested_numeraires(
  self,
) {
  self.suggested_numeraires_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn evolution(
  self,
) {
  // K0033: copy the const reference so callers cannot mutate the schedule.
  try! copy_pathwise_evolution(self.evolution)
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn possible_cash_flow_times(
  self,
) {
  self.payment_times.copy()
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn number_of_products(
  self,
) {
  self.number_of_products
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn already_deflated(
  _self,
) {
  false
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn reset(
  self,
) {
  self.current_index = 0
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn next_time_step(
  self,
  _current_state,
  counts,
  cash_flows,
) {
  @base.ql_require(
    counts.length() >= self.number_of_products,
    "nextTimeStep: too few cash flow counts for rebate",
  )
  let step = self.current_index
  let rates = self.evolution.number_of_rates()
  for product in 0..<self.number_of_products {
    // D0317: check the amount matrix index before reading the rebate.
    let rebate = self.amounts.get_checked(product, step)
    let amount = pathwise_flow_amount(cash_flows, product, rates + 1)
    counts[product] = 1
    cash_flows[product][0] = @marketmodels.PathwiseCashFlow::new(step, amount)
    amount[0] = rebate
    for k in 1..<=rates {
      amount[k] = 0.0
    }
  }
  self.current_index += 1
  true
}

///|
pub impl @marketmodels.MarketModelPathwiseMultiProduct for MarketModelPathwiseCashRebate with fn clone(
  self,
) {
  let copy : MarketModelPathwiseCashRebate = {
    ..self,
    current_index: self.current_index,
  }
  copy as &@marketmodels.MarketModelPathwiseMultiProduct
}

///|
pub extend MarketModelPathwiseCashRebate with @marketmodels.MarketModelPathwiseMultiProduct::{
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
