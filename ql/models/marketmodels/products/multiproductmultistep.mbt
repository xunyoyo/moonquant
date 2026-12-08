// Ported from QuantLib v1.44 ql/models/marketmodels/products/multiproductmultistep.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multiproductmultistep.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano

///|
/// Shared protected state for a multiple-step product.
pub struct MultiProductMultiStepBase {
  pub rate_times : Array[Double]
  pub mut evolution_description : @marketmodels.EvolutionDescription
}

///|
pub fn MultiProductMultiStepBase::new(
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  @base.ql_require(
    rate_times.length() > 1,
    "Rate times must contain at least two values",
  )
  let rates = rate_times.to_owned()
  let n = rates.length() - 1
  let evolution_times = Array::make(n, 0.0)
  let relevance_rates = Array::make(n, (0, 0))
  for i in 0..<n {
    evolution_times[i] = rates[i]
    relevance_rates[i] = (i, i + 1)
  }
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
pub fn MultiProductMultiStepBase::set_evolution_description(
  self : MultiProductMultiStepBase,
  description : @marketmodels.EvolutionDescription,
) -> Unit {
  self.evolution_description = description
}

///|
pub(open) trait MultiProductMultiStep: @marketmodels.MarketModelMultiProduct {
  fn base(Self) -> MultiProductMultiStepBase
  fn multi_step_evolution(Self) -> @marketmodels.EvolutionDescription = _
  fn multi_step_suggested_numeraires(Self) -> Array[Int32] = _
}

///|
/// Implement MarketModelMultiProduct::evolution by delegating to this helper.
impl MultiProductMultiStep with fn multi_step_evolution(self) {
  self.base().evolution_description
}

///|
/// Implement MarketModelMultiProduct::suggested_numeraires by delegating here.
impl MultiProductMultiStep with fn multi_step_suggested_numeraires(self) {
  let n = self.base().rate_times.length() - 1
  let numeraires = Array::make(n, 0)
  for i in 0..<n {
    numeraires[i] = i + 1
  }
  numeraires
}
