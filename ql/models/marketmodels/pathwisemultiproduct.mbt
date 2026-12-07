// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisemultiproduct.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2008 Mark Joshi

///|
pub(all) struct PathwiseCashFlow {
  time_index : Int32
  amount : Array[Double]
}

///|
pub fn PathwiseCashFlow::new(
  time_index : Int32,
  amount : Array[Double],
) -> Self {
  { time_index, amount, }
}

///|
pub(open) trait MarketModelPathwiseMultiProduct {
  fn suggested_numeraires(Self) -> Array[Int32]
  fn evolution(Self) -> EvolutionDescription
  fn possible_cash_flow_times(Self) -> Array[Double]
  fn number_of_products(Self) -> Int32
  fn max_number_of_cash_flows_per_product_per_step(Self) -> Int32
  fn already_deflated(Self) -> Bool
  fn reset(Self) -> Unit
  fn next_time_step(
    Self,
    &CurveState,
    Array[Int32],
    Array[Array[PathwiseCashFlow]],
  ) -> Bool raise
  fn clone(Self) -> &MarketModelPathwiseMultiProduct
}
