// Ported from QuantLib v1.44 ql/models/marketmodels/callability/marketmodelbasissystem.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(open) trait MarketModelBasisSystem: MarketModelNodeDataProvider {
  fn number_of_functions(Self) -> Array[Int32]
  fn number_of_data_impl(Self) -> Array[Int32] = _
  fn clone(Self) -> &MarketModelBasisSystem
}

///|
/// Implement `MarketModelNodeDataProvider::number_of_data` by delegating to
/// `MarketModelBasisSystem::number_of_data_impl`.
impl MarketModelBasisSystem with fn number_of_data_impl(self) {
  self.number_of_functions()
}
