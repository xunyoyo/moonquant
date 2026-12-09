// Ported from QuantLib v1.44 ql/models/marketmodels/models/pseudorootfacade.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/pseudorootfacade.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
pub struct PseudoRootFacade {
  priv base_ : @marketmodels.MarketModelBase
  priv number_of_factors_ : Int32
  priv number_of_rates_ : Int32
  priv number_of_steps_ : Int32
  priv initial_rates_ : Array[Double]
  priv displacements_ : Array[Double]
  priv evolution_ : @marketmodels.EvolutionDescription
  priv covariance_pseudo_roots_ : Array[@linear_algebra.Matrix]
}

///|
pub fn PseudoRootFacade::new(
  covariance_pseudo_roots : Array[@linear_algebra.Matrix],
  rate_times : Array[Double],
  initial_rates : Array[Double],
  displacements : Array[Double],
) -> Self raise @base.QlError {
  @base.ql_require(
    covariance_pseudo_roots.length() > 0,
    "empty pseudo-root vector",
  )
  let number_of_factors = covariance_pseudo_roots[0].columns()
  let number_of_rates = covariance_pseudo_roots[0].rows()
  let number_of_steps = covariance_pseudo_roots.length()
  let evolution = @marketmodels.EvolutionDescription::new(rate_times)
  @marketmodels.checkIncreasingTimes(rate_times)
  @base.ql_require(
    rate_times.length() > 1,
    "Rate times must contain at least two values",
  )
  @base.ql_require(
    number_of_rates == rate_times.length() - 1,
    "mismatch between number of rates (\{number_of_rates}) and rate times",
  )
  @base.ql_require(
    number_of_rates == displacements.length(),
    "mismatch between number of rates (\{number_of_rates}) and displacements (\{displacements.length()})",
  )
  @base.ql_require(
    number_of_rates.to_int64() <=
    number_of_factors.to_int64() * number_of_steps.to_int64(),
    "number of rates (\{number_of_rates}) greater than number of factors (\{number_of_factors}) times number of steps (\{number_of_steps})",
  )
  @base.ql_require(
    number_of_rates == number_of_steps,
    "number of rates (\{number_of_rates}) must be equal to covariancePseudoRoots.size() (\{number_of_steps})",
  )
  for k in 0..<number_of_steps {
    let root = covariance_pseudo_roots[k]
    @base.ql_require(
      root.rows() == number_of_rates,
      "step \{k}: pseudoRoot has wrong number of rows: \{root.rows()} instead of \{number_of_rates}",
    )
    @base.ql_require(
      root.columns() == number_of_factors,
      "step \{k}: pseudoRoot has wrong number of columns: \{root.columns()} instead of \{number_of_factors}",
    )
  }
  PseudoRootFacade::from_roots(
    covariance_pseudo_roots, evolution, initial_rates, displacements,
  )
}

///|
/// Snapshot const-reference data for the MarketModel accessors (K0033).
fn PseudoRootFacade::from_roots(
  covariance_pseudo_roots : Array[@linear_algebra.Matrix],
  evolution : @marketmodels.EvolutionDescription,
  initial_rates : Array[Double],
  displacements : Array[Double],
) -> Self {
  let first_root = covariance_pseudo_roots[0]
  {
    base_: @marketmodels.MarketModelBase::new(),
    number_of_factors_: first_root.columns(),
    number_of_rates_: first_root.rows(),
    number_of_steps_: covariance_pseudo_roots.length(),
    initial_rates_: initial_rates.copy(),
    displacements_: displacements.copy(),
    evolution_: evolution,
    covariance_pseudo_roots_: covariance_pseudo_roots.map(root => root.copy()),
  }
}

///|
pub fn PseudoRootFacade::from_calibrator(
  calibrator : &CTSMMCapletCalibration,
) -> Self raise @base.QlError {
  let roots = calibrator.swap_pseudo_roots()
  @base.ql_require(roots.length() > 0, "empty pseudo-root vector")
  let curve_state = calibrator.curve_state()
  let initial_rates = curve_state.coterminal_swap_rates()
  let displacements = calibrator.displacements()
  let evolution = @marketmodels.EvolutionDescription::new(
    curve_state.rate_times(),
  )
  // QuantLib's calibrator constructor derives dimensions from its results.
  PseudoRootFacade::from_roots(roots, evolution, initial_rates, displacements)
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn base(self) {
  self.base_
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn initial_rates(
  self,
) {
  self.initial_rates_.copy()
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn displacements(
  self,
) {
  self.displacements_.copy()
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn evolution(self) {
  try! copy_evolution_description(self.evolution_)
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn number_of_rates(
  self,
) {
  self.number_of_rates_
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn number_of_factors(
  self,
) {
  self.number_of_factors_
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn number_of_steps(
  self,
) {
  self.number_of_steps_
}

///|
pub impl @marketmodels.MarketModel for PseudoRootFacade with fn pseudo_root(
  self,
  i,
) raise @base.QlError {
  @base.ql_require(
    i >= 0 && i < self.number_of_steps_,
    "the index \{i} is invalid: it must be less than number of steps (\{self.number_of_steps_})",
  )
  self.covariance_pseudo_roots_[i].copy()
}
