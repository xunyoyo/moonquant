// Ported from QuantLib v1.44 ql/models/marketmodels/models/cotswaptofwdadapter.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/cotswaptofwdadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct CotSwapToFwdAdapter {
  priv base_ : @marketmodels.MarketModelBase
  priv coterminal_model : &@marketmodels.MarketModel
  priv initial_rates_ : Array[Double]
  priv pseudo_roots_ : Array[@linear_algebra.Matrix]
}

///|
pub fn CotSwapToFwdAdapter::new(
  coterminal_model : &@marketmodels.MarketModel,
) -> Self raise @base.QlError {
  let displacements = coterminal_model.displacements()
  for i in 1..<displacements.length() {
    @base.ql_require(
      displacements[i] == displacements[0],
      "displacements must be equal",
    )
  }
  let evolution = coterminal_model.evolution()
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
  let curve_state = @curvestates.CoterminalSwapCurveState::new(rate_times)
  curve_state.set_on_coterminal_swap_rates(coterminal_model.initial_rates())
  let initial_rates_ = curve_state.forward_rates()
  let zed = @curvestates.coterminal_swap_zed_matrix(
    curve_state,
    displacements[0],
  )
  let inverse = @linear_algebra.inverse(zed)
  let roots = Array::make(
    coterminal_model.number_of_steps(),
    @linear_algebra.Matrix::new(0, 0),
  )
  let alive = evolution.first_alive_rate()
  for k in 0..<roots.length() {
    let root = inverse.mul_checked(coterminal_model.pseudo_root(k))
    for i in 0..<alive[k] {
      for j in 0..<root.columns() {
        root.set((i, j), 0.0)
      }
    }
    roots[k] = root
  }
  {
    base_: @marketmodels.MarketModelBase::new(),
    coterminal_model,
    initial_rates_,
    pseudo_roots_: roots,
  }
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn base(self) {
  self.base_
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn initial_rates(
  self,
) {
  self.initial_rates_.copy()
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn displacements(
  self,
) {
  self.coterminal_model.displacements().copy()
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn evolution(
  self,
) {
  try! copy_evolution_description(self.coterminal_model.evolution())
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn number_of_rates(
  self,
) {
  self.coterminal_model.number_of_rates()
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn number_of_factors(
  self,
) {
  self.coterminal_model.number_of_factors()
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn number_of_steps(
  self,
) {
  self.coterminal_model.number_of_steps()
}

///|
pub impl @marketmodels.MarketModel for CotSwapToFwdAdapter with fn pseudo_root(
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
pub struct CotSwapToFwdAdapterFactory {
  node_ : @observe.Node
  coterminal_factory : &@marketmodels.MarketModelFactory
}

///|
pub fn CotSwapToFwdAdapterFactory::new(
  coterminal_factory : &@marketmodels.MarketModelFactory,
) -> Self raise @base.QlError {
  let node_ = @observe.Node::new()
  node_.register_with(@observe.Observable::node(coterminal_factory))
  { node_, coterminal_factory, }
}

///|
pub fn CotSwapToFwdAdapterFactory::create(
  self : Self,
  evolution : @marketmodels.EvolutionDescription,
  number_of_factors : Int32,
) -> &@marketmodels.MarketModel raise @base.QlError {
  CotSwapToFwdAdapter::new(
    self.coterminal_factory.create(evolution, number_of_factors),
  )
}

///|
pub fn CotSwapToFwdAdapterFactory::update(self : Self) -> Unit {
  self.node_.touch()
}

///|
pub impl @observe.Observable for CotSwapToFwdAdapterFactory with fn node(self) {
  self.node_
}

///|
pub impl @marketmodels.MarketModelFactory for CotSwapToFwdAdapterFactory with fn create(
  self,
  evolution,
  factors,
) raise @base.QlError {
  self.create(evolution, factors)
}
