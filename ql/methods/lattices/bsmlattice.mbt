// Ported from QuantLib v1.44 ql/methods/lattices/bsmlattice.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
/// A binomial lattice under the Black-Scholes-Merton model.
pub struct BlackScholesLattice {
  priv tree_lattice_base_ : TreeLatticeBase
  priv mut tree_ : &BinomialTree
  priv mut risk_free_rate_ : Double
  priv mut dt_ : Double
  priv mut discount_ : Double
  priv mut pd_ : Double
  priv mut pu_ : Double
}

///|
/// Constructs the lattice and stores the first-step probabilities used by
/// QuantLib's specialized two-branch rollback.
pub fn BlackScholesLattice::new(
  tree : &BinomialTree,
  risk_free_rate : Double,
  end : Double,
  steps : Int32,
) -> BlackScholesLattice raise @base.QlError {
  let dt = end / steps.to_double()
  {
    tree_lattice_base_: TreeLatticeBase::new(
      @lattice.TimeGrid::new(end, steps),
      BINOMIAL_BRANCHES,
    ),
    tree_: tree,
    risk_free_rate_: risk_free_rate,
    dt_: dt,
    discount_: @core_math.exp(-risk_free_rate * dt),
    pd_: BinomialTree::probability(tree, 0, 0, 0),
    pu_: BinomialTree::probability(tree, 0, 0, 1),
  }
}

///|
pub fn BlackScholesLattice::risk_free_rate(
  self : BlackScholesLattice,
) -> Double {
  self.risk_free_rate_
}

///|
/// Updates the C++ protected `riskFreeRate_` state.
pub fn BlackScholesLattice::set_risk_free_rate(
  self : BlackScholesLattice,
  value : Double,
) -> Unit {
  self.risk_free_rate_ = value
}

///|
/// C++ spelling of the public risk-free rate accessor.
pub fn BlackScholesLattice::riskFreeRate(self : BlackScholesLattice) -> Double {
  self.risk_free_rate_
}

///|
pub fn BlackScholesLattice::dt(self : BlackScholesLattice) -> Double {
  self.dt_
}

///|
/// Updates the C++ protected `dt_` state.
pub fn BlackScholesLattice::set_dt(
  self : BlackScholesLattice,
  value : Double,
) -> Unit {
  self.dt_ = value
}

///|
/// Updates the C++ protected per-step discount factor.
pub fn BlackScholesLattice::set_discount(
  self : BlackScholesLattice,
  value : Double,
) -> Unit {
  self.discount_ = value
}

///|
/// Replaces the C++ protected tree pointer used by lattice operations.
pub fn BlackScholesLattice::set_tree(
  self : BlackScholesLattice,
  tree : &BinomialTree,
) -> Unit {
  self.tree_ = tree
}

///|
pub fn BlackScholesLattice::size(
  self : BlackScholesLattice,
  index : Int32,
) -> Int32 {
  BinomialTree::size(self.tree_, index)
}

///|
pub fn BlackScholesLattice::discount(
  self : BlackScholesLattice,
  _index : Int32,
  _node : Int32,
) -> Double {
  self.discount_
}

///|
/// Rolls back values with the cached down and up probabilities, preserving
/// the multiplication and addition order in QuantLib.
pub fn BlackScholesLattice::stepback(
  self : BlackScholesLattice,
  index : Int32,
  values : @linear_algebra.QlArray,
  new_values : @linear_algebra.QlArray,
) -> Unit {
  for node = 0; node < self.size(index); node = node + 1 {
    new_values[node] = (self.pd_ * values[node] + self.pu_ * values[node + 1]) *
      self.discount_
  }
}

///|
pub fn BlackScholesLattice::underlying(
  self : BlackScholesLattice,
  index : Int32,
  node : Int32,
) -> Double {
  BinomialTree::underlying(self.tree_, index, node)
}

///|
pub fn BlackScholesLattice::descendant(
  self : BlackScholesLattice,
  index : Int32,
  node : Int32,
  branch : Int32,
) -> Int32 {
  BinomialTree::descendant(self.tree_, index, node, branch)
}

///|
pub fn BlackScholesLattice::probability(
  self : BlackScholesLattice,
  index : Int32,
  node : Int32,
  branch : Int32,
) -> Double {
  BinomialTree::probability(self.tree_, index, node, branch)
}

///|
/// Accesses the C++ protected `tree_` member for derived adapters.
pub fn BlackScholesLattice::tree(self : BlackScholesLattice) -> &BinomialTree {
  self.tree_
}

///|
/// Accesses the C++ protected `pd_` member for derived adapters.
pub fn BlackScholesLattice::down_probability(
  self : BlackScholesLattice,
) -> Double {
  self.pd_
}

///|
/// Updates the C++ protected `pd_` rollback weight.
pub fn BlackScholesLattice::set_down_probability(
  self : BlackScholesLattice,
  value : Double,
) -> Unit {
  self.pd_ = value
}

///|
/// Accesses the C++ protected `pu_` member for derived adapters.
pub fn BlackScholesLattice::up_probability(
  self : BlackScholesLattice,
) -> Double {
  self.pu_
}

///|
/// Updates the C++ protected `pu_` rollback weight.
pub fn BlackScholesLattice::set_up_probability(
  self : BlackScholesLattice,
  value : Double,
) -> Unit {
  self.pu_ = value
}

///|
pub impl TreeLattice for BlackScholesLattice with fn tree_lattice_base(self) {
  self.tree_lattice_base_
}

///|
pub impl @lattice.Lattice for BlackScholesLattice with fn base(self) {
  TreeLattice::base(self)
}

///|
pub impl @lattice.Lattice for BlackScholesLattice with fn identity(self) {
  TreeLattice::identity(self)
}

///|
pub impl @lattice.Lattice for BlackScholesLattice with fn initialize(
  self,
  asset,
  time,
) raise {
  TreeLattice::initialize(self, asset, time)
}

///|
pub impl @lattice.Lattice for BlackScholesLattice with fn rollback(
  self,
  asset,
  to,
) raise {
  TreeLattice::rollback(self, asset, to)
}

///|
pub impl @lattice.Lattice for BlackScholesLattice with fn partial_rollback(
  self,
  asset,
  to,
) raise {
  TreeLattice::partial_rollback(self, asset, to)
}

///|
pub impl @lattice.Lattice for BlackScholesLattice with fn present_value(
  self,
  asset,
) raise {
  TreeLattice::present_value(self, asset)
}

///|
pub impl @lattice.Lattice for BlackScholesLattice with fn grid(self, time) raise {
  TreeLattice::grid(self, time)
}

///|
pub impl TreeLattice for BlackScholesLattice with fn size(self, index) {
  self.size(index)
}

///|
pub impl TreeLattice for BlackScholesLattice with fn discount(self, index, node) {
  self.discount(index, node)
}

///|
pub impl TreeLattice for BlackScholesLattice with fn descendant(
  self,
  index,
  node,
  branch,
) {
  self.descendant(index, node, branch)
}

///|
pub impl TreeLattice for BlackScholesLattice with fn probability(
  self,
  index,
  node,
  branch,
) {
  self.probability(index, node, branch)
}

///|
pub impl TreeLattice1D for BlackScholesLattice with fn underlying(
  self,
  index,
  node,
) {
  self.underlying(index, node)
}

///|
pub impl TreeLattice for BlackScholesLattice with fn stepback(
  self,
  index,
  values,
  new_values,
) {
  self.stepback(index, values, new_values)
}

///|
pub impl TreeLattice for BlackScholesLattice with fn grid(self, time) raise {
  let index = @lattice.Lattice::time_grid(self).index(time)
  let values = @linear_algebra.QlArray::new(self.size(index))
  for node = 0; node < values.length(); node = node + 1 {
    values[node] = self.underlying(index, node)
  }
  values
}
