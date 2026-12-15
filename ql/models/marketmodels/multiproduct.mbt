// Ported from QuantLib v1.44 ql/models/marketmodels/multiproduct.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(all) struct CashFlow {
  time_index : Int32
  amount : Double
}

///|
pub fn CashFlow::new(time_index : Int32, amount : Double) -> Self {
  { time_index, amount, }
}

///|
pub fn CashFlow::time_index(self : Self) -> Int32 {
  self.time_index
}

///|
pub fn CashFlow::amount(self : Self) -> Double {
  self.amount
}

///|
pub(open) trait MarketModelMultiProduct {
  fn suggested_numeraires(Self) -> Array[Int32]
  fn evolution(Self) -> EvolutionDescription
  fn possible_cash_flow_times(Self) -> Array[Double]
  fn number_of_products(Self) -> Int32
  fn max_number_of_cash_flows_per_product_per_step(Self) -> Int32
  fn reset(Self) -> Unit
  fn next_time_step(Self, &CurveState, Array[Int32], Array[Array[CashFlow]]) -> Bool raise
  fn clone(Self) -> &MarketModelMultiProduct
  fn publish_self(Self) -> Unit = _
}

///|
impl MarketModelMultiProduct with fn publish_self(_) {
  ()
}
