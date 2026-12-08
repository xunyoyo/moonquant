// Ported from QuantLib v1.44 ql/models/marketmodels/models/fwdtocotswapadapter.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/fwdtocotswapadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct FwdToCotSwapAdapter {
  priv base_ : @marketmodels.MarketModelBase
  priv forward_model : &@marketmodels.MarketModel
  priv initial_rates_ : Array[Double]
  priv pseudo_roots_ : Array[@linear_algebra.Matrix]
}

///|
pub fn FwdToCotSwapAdapter::new(
  forward_model : &@marketmodels.MarketModel,
) -> Self raise @base.QlError {
  let displacements = forward_model.displacements()
  for i in 1..<displacements.length() {
    @base.ql_require(
      displacements[i] == displacements[0],
      "displacements must be equal",
    )
  }
  let evolution = forward_model.evolution()
  let rate_times = evolution.rate_times()
  let evolution_times = evolution.evolution_times()
  for i in 0..<rate_times.length() {
    if rate_times[i] <= evolution_times[evolution_times.length() - 1] {
      @base.ql_require(
        evolution_times.contains(rate_times[i]),
        "skipping rate time",
      )
    }
  }
  let curve_state = @curvestates.LMMCurveState::new(rate_times)
  curve_state.set_on_forward_rates(forward_model.initial_rates())
  let initial_rates_ = curve_state.coterminal_swap_rates()
  let zed = @curvestates.coterminal_swap_zed_matrix(
    curve_state,
    displacements[0],
  )
  let roots = Array::make(
    forward_model.number_of_steps(),
    @linear_algebra.Matrix::new(0, 0),
  )
  let alive = evolution.first_alive_rate()
  for k in 0..<roots.length() {
    let root = zed.mul_checked(forward_model.pseudo_root(k))
    for i in 0..<alive[k] {
      for j in 0..<root.columns() {
        root.set((i, j), 0.0)
      }
    }
    roots[k] = root
  }
  {
    base_: @marketmodels.MarketModelBase::new(),
    forward_model,
    initial_rates_,
    pseudo_roots_: roots,
  }
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn base(self) {
  self.base_
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn initial_rates(
  self,
) {
  self.initial_rates_.copy()
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn displacements(
  self,
) {
  self.forward_model.displacements().copy()
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn evolution(
  self,
) {
  try! copy_evolution_description(self.forward_model.evolution())
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn number_of_rates(
  self,
) {
  self.forward_model.number_of_rates()
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn number_of_factors(
  self,
) {
  self.forward_model.number_of_factors()
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn number_of_steps(
  self,
) {
  self.forward_model.number_of_steps()
}

///|
pub impl @marketmodels.MarketModel for FwdToCotSwapAdapter with fn pseudo_root(
  self,
  i,
) raise @base.QlError {
  @base.ql_require(
    i >= 0 && i < self.pseudo_roots_.length(),
    "invalid step index",
  )
  self.pseudo_roots_[i].copy()
}

///|
pub struct FwdToCotSwapAdapterFactory {
  node_ : @observe.Node
  forward_factory : &@marketmodels.MarketModelFactory
}

///|
pub fn FwdToCotSwapAdapterFactory::new(
  forward_factory : &@marketmodels.MarketModelFactory,
) -> Self raise @base.QlError {
  let node_ = @observe.Node::new()
  node_.register_with(@observe.Observable::node(forward_factory))
  { node_, forward_factory, }
}

///|
pub fn FwdToCotSwapAdapterFactory::create(
  self : Self,
  evolution : @marketmodels.EvolutionDescription,
  number_of_factors : Int32,
) -> &@marketmodels.MarketModel raise @base.QlError {
  FwdToCotSwapAdapter::new(
    self.forward_factory.create(evolution, number_of_factors),
  )
}

///|
pub fn FwdToCotSwapAdapterFactory::update(self : Self) -> Unit {
  self.node_.touch()
}

///|
pub impl @observe.Observable for FwdToCotSwapAdapterFactory with fn node(self) {
  self.node_
}

///|
pub impl @marketmodels.MarketModelFactory for FwdToCotSwapAdapterFactory with fn create(
  self,
  evolution,
  factors,
) raise @base.QlError {
  self.create(evolution, factors)
}
