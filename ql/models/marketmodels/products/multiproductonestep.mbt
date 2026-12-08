// Ported from QuantLib v1.44 ql/models/marketmodels/products/multiproductonestep.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multiproductonestep.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano

///|
/// Shared protected state for a single-step product.
pub struct MultiProductOneStepBase {
  pub rate_times : Array[Double]
  pub mut evolution_description : @marketmodels.EvolutionDescription
}

///|
pub fn MultiProductOneStepBase::new(
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  @base.ql_require(
    rate_times.length() > 1,
    "Rate times must contain at least two values",
  )
  let rates = rate_times.to_owned()
  let evolution_times = [rates[rates.length() - 2]]
  let relevance_rates = [(0, rates.length() - 1)]
  {
    rate_times: rates,
    evolution_description: @marketmodels.EvolutionDescription::new(
      rates,
      evolution_times~,
      relevance_rates~,
    ),
  }
}

///|
/// Replaces the protected evolution description during derived construction.
pub fn MultiProductOneStepBase::set_evolution_description(
  self : MultiProductOneStepBase,
  description : @marketmodels.EvolutionDescription,
) -> Unit {
  self.evolution_description = description
}

///|
pub(open) trait MultiProductOneStep: @marketmodels.MarketModelMultiProduct {
  fn base(Self) -> MultiProductOneStepBase
  fn one_step_evolution(Self) -> @marketmodels.EvolutionDescription = _
  fn one_step_suggested_numeraires(Self) -> Array[Int32] = _
}

///|
/// Implement MarketModelMultiProduct::evolution by delegating to this helper.
impl MultiProductOneStep with fn one_step_evolution(self) {
  self.base().evolution_description
}

///|
/// Implement MarketModelMultiProduct::suggested_numeraires by delegating here.
impl MultiProductOneStep with fn one_step_suggested_numeraires(self) {
  [self.base().rate_times.length() - 1]
}
