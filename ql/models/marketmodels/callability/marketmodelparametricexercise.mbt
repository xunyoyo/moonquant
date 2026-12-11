// Ported from QuantLib v1.44 ql/models/marketmodels/callability/marketmodelparametricexercise.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(open) trait MarketModelParametricExercise: MarketModelNodeDataProvider + @montecarlo.ParametricExercise {
  fn number_of_data_impl(Self) -> Array[Int32] = _
  fn clone(Self) -> &MarketModelParametricExercise
}

///|
/// Implement `MarketModelNodeDataProvider::number_of_data` by delegating to
/// `MarketModelParametricExercise::number_of_data_impl`.
impl MarketModelParametricExercise with fn number_of_data_impl(self) {
  @montecarlo.ParametricExercise::number_of_variables(self)
}
