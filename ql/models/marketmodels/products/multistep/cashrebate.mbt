// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/cashrebate.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/cashrebate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct MarketModelCashRebate {
  priv evolution_ : @marketmodels.EvolutionDescription
  priv payment_times_ : Array[Double]
  priv amounts_ : @linear_algebra.Matrix
  priv number_of_products_ : Int32
  priv mut current_index_ : Int32
}

///|
fn copy_evolution(
  evolution : @marketmodels.EvolutionDescription,
) -> @marketmodels.EvolutionDescription raise @base.QlError {
  @marketmodels.EvolutionDescription::new(
    evolution.rate_times,
    evolution_times=evolution.evolution_times,
    relevance_rates=evolution.relevance_rates,
  )
}

///|
pub fn MarketModelCashRebate::new(
  evolution : @marketmodels.EvolutionDescription,
  payment_times : Array[Double],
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
    evolution.evolution_times().length() == payment_times.length(),
    "the number of evolution times must equal the number of payment times",
  )
  {
    evolution_: copy_evolution(evolution),
    payment_times_: payment_times.copy(),
    amounts_: amounts.copy(),
    number_of_products_: number_of_products,
    current_index_: 0,
  }
}

///|
/// Checked counterpart of the trait slot. QuantLib's QL_FAIL is at
/// cashrebate.cpp:71; this placeholder has no fallback value (D0225, D0231, K0057).
pub fn MarketModelCashRebate::suggested_numeraires_checked(
  _self : Self,
) -> Array[Int32] raise @base.QlError {
  @base.ql_fail("not implemented (yet?)")
}

///|
pub fn MarketModelCashRebate::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  // The private snapshot was validated at construction. Return a copy (K0033).
  try! copy_evolution(self.evolution_)
}

///|
pub fn MarketModelCashRebate::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.payment_times_.copy()
}

///|
pub fn MarketModelCashRebate::number_of_products(self : Self) -> Int32 {
  self.number_of_products_
}

///|
pub fn MarketModelCashRebate::max_number_of_cash_flows_per_product_per_step(
  _self : Self,
) -> Int32 {
  1
}

///|
pub fn MarketModelCashRebate::reset(self : Self) -> Unit {
  self.current_index_ = 0
}

///|
pub fn MarketModelCashRebate::next_time_step(
  self : Self,
  _current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  for i in 0..<self.number_of_products_ {
    number_cash_flows_this_step[i] = 1
    cash_flows_generated[i][0] = @marketmodels.CashFlow::new(
      self.current_index_,
      self.amounts_.at((i, self.current_index_)),
    )
  }
  self.current_index_ += 1
  true
}

///|
pub fn MarketModelCashRebate::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MarketModelCashRebate = {
    evolution_: try! copy_evolution(self.evolution_),
    payment_times_: self.payment_times_.copy(),
    amounts_: self.amounts_.copy(),
    number_of_products_: self.number_of_products_,
    current_index_: self.current_index_,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn suggested_numeraires(
  self,
) {
  MarketModelCashRebate::suggested_numeraires_checked(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn evolution(
  self,
) {
  MarketModelCashRebate::evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn possible_cash_flow_times(
  self,
) {
  MarketModelCashRebate::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn number_of_products(
  self,
) {
  MarketModelCashRebate::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MarketModelCashRebate::max_number_of_cash_flows_per_product_per_step(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn reset(
  self,
) {
  MarketModelCashRebate::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MarketModelCashRebate::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MarketModelCashRebate with fn clone(
  self,
) {
  MarketModelCashRebate::clone(self)
}
