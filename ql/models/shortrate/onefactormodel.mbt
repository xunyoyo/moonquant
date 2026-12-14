// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodel.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
/// Stores the process shared by the short-rate dynamics implementation.
pub struct ShortRateDynamicsBase {
  priv process : &@processes.StochasticProcess1D
}

///|
pub fn ShortRateDynamicsBase::new(
  process : &@processes.StochasticProcess1D,
) -> ShortRateDynamicsBase {
  { process, }
}

///|
pub fn ShortRateDynamicsBase::process(
  self : ShortRateDynamicsBase,
) -> &@processes.StochasticProcess1D {
  self.process
}

///|
/// Short-rate dynamics map between the state variable and the short rate.
pub(open) trait ShortRateDynamics {
  fn base(Self) -> ShortRateDynamicsBase
  fn variable(Self, Double, Double) -> Double raise
  fn short_rate(Self, Double, Double) -> Double raise
  fn process(Self) -> &@processes.StochasticProcess1D = _
}

///|
impl ShortRateDynamics with fn process(self) {
  self.base().process()
}

///|
/// One-factor short-rate models provide their dynamics. Implement
/// ShortRateModel::tree by delegating to one_factor_tree to use QuantLib's
/// default trinomial tree construction.
pub(open) trait OneFactorModel: @models.ShortRateModel {
  fn dynamics(Self) -> &ShortRateDynamics raise
  fn one_factor_tree(Self, @lattice.TimeGrid) -> ShortRateTree raise = _
}

///|
impl OneFactorModel with fn one_factor_tree(self, grid) raise {
  let dynamics = self.dynamics()
  let tree = @lattices.TrinomialTree::new(dynamics.process(), grid)
  ShortRateTree::new(tree, dynamics, grid)
}

///|
/// Trinomial tree lattice whose short-rate discounts include an additive spread.
pub struct ShortRateTree {
  priv tree_lattice_base : @lattices.TreeLatticeBase
  priv tree : @lattices.TrinomialTree
  priv dynamics : &ShortRateDynamics
  priv time_grid : @lattice.TimeGrid
  priv mut spread : Double
}

///|
pub fn ShortRateTree::new(
  tree : @lattices.TrinomialTree,
  dynamics : &ShortRateDynamics,
  time_grid : @lattice.TimeGrid,
) -> ShortRateTree raise @base.QlError {
  {
    tree_lattice_base: @lattices.TreeLatticeBase::new(
      time_grid,
      @lattices.TRINOMIAL_BRANCHES,
    ),
    tree,
    dynamics,
    time_grid,
    spread: 0.0,
  }
}

///|
priv struct ShortRateTreeFittingFunction {
  tree : ShortRateTree
  theta : &@models.ParameterImpl
  index : Int32
  discount_bond_price : Double
  size : Int32
  state_prices : @linear_algebra.QlArray
}

///|
impl @solvers1d.SolverFunction for ShortRateTreeFittingFunction with fn value(
  self,
  theta_value,
) raise {
  self.theta.change(theta_value)
  let mut value = self.discount_bond_price
  for node in 0..<self.size {
    value -= self.state_prices[node] * self.tree.discount(self.index, node)
  }
  value
}

///|
impl @solvers1d.SolverFunction for ShortRateTreeFittingFunction with fn derivative(
  _self,
  _theta_value,
) {
  None
}

///|
pub fn ShortRateTree::new_fitted(
  tree : @lattices.TrinomialTree,
  dynamics : &ShortRateDynamics,
  theta : @models.NumericalImpl,
  time_grid : @lattice.TimeGrid,
) -> ShortRateTree raise {
  let lattice = ShortRateTree::new(tree, dynamics, time_grid)
  theta.reset()
  let mut value = 1.0
  let lower_bound = -100.0
  let upper_bound = 100.0
  for index in 0..<(time_grid.size() - 1) {
    let discount_bond_price = theta
      .term_structure()
      .get()
      .discount_time(time_grid.get(index + 1))
    let state_prices = @lattices.TreeLattice::state_prices(lattice, index)
    theta.set(time_grid.get(index), 0.0)
    let helper = ShortRateTreeFittingFunction::{
      tree: lattice,
      theta,
      index,
      discount_bond_price,
      size: lattice.size(index),
      state_prices,
    }
    let solver = @solvers1d.Brent::new()
    solver.set_max_evaluations(1000)
    value = solver.solve_with_bracket(
      helper, 1.0e-7, value, lower_bound, upper_bound,
    )
    theta.change(value)
  }
  lattice
}

///|
pub fn ShortRateTree::size(self : ShortRateTree, index : Int32) -> Int32 {
  self.tree.size(index)
}

///|
pub fn ShortRateTree::discount(
  self : ShortRateTree,
  index : Int32,
  node : Int32,
) -> Double raise {
  let x = self.tree.underlying(index, node)
  let rate = self.dynamics.short_rate(self.time_grid.get(index), x) +
    self.spread
  @math.exp(-rate * self.time_grid.dt(index))
}

///|
pub fn ShortRateTree::underlying(
  self : ShortRateTree,
  index : Int32,
  node : Int32,
) -> Double {
  self.tree.underlying(index, node)
}

///|
pub fn ShortRateTree::descendant(
  self : ShortRateTree,
  index : Int32,
  node : Int32,
  branch : Int32,
) -> Int32 {
  self.tree.descendant(index, node, branch)
}

///|
pub fn ShortRateTree::probability(
  self : ShortRateTree,
  index : Int32,
  node : Int32,
  branch : Int32,
) -> Double {
  self.tree.probability(index, node, branch)
}

///|
pub fn ShortRateTree::set_spread(self : ShortRateTree, spread : Double) -> Unit {
  self.spread = spread
}

///|
let short_rate_tree_slot : Ref[ShortRateTree?] = Ref(None)

///|
/// Publishes the original short-rate tree through the lattice hook (D0389, K0056).
pub fn publish_short_rate_tree(tree : ShortRateTree) -> Unit {
  short_rate_tree_slot.val = Some(tree)
}

///|
/// Recovers the original one-factor short-rate tree from a lattice (D0389, K0056).
pub fn as_short_rate_tree(lattice : &@lattice.Lattice) -> ShortRateTree? {
  short_rate_tree_slot.val = None
  @lattice.Lattice::publish_self(lattice)
  let result = short_rate_tree_slot.val
  short_rate_tree_slot.val = None
  result
}

///|
pub impl @lattices.TreeLattice for ShortRateTree with fn tree_lattice_base(self) {
  self.tree_lattice_base
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn base(self) {
  @lattices.TreeLattice::base(self)
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn identity(self) {
  @lattices.TreeLattice::identity(self)
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn publish_self(self) {
  publish_short_rate_tree(self)
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn initialize(
  self,
  asset,
  time,
) raise {
  @lattices.TreeLattice::initialize(self, asset, time)
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn rollback(self, asset, time) raise {
  @lattices.TreeLattice::rollback(self, asset, time)
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn partial_rollback(
  self,
  asset,
  time,
) raise {
  @lattices.TreeLattice::partial_rollback(self, asset, time)
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn present_value(self, asset) raise {
  @lattices.TreeLattice::present_value(self, asset)
}

///|
pub impl @lattice.Lattice for ShortRateTree with fn grid(self, time) raise {
  @lattices.TreeLattice1D::grid(self, time)
}

///|
pub impl @lattices.TreeLattice for ShortRateTree with fn size(self, index) {
  self.size(index)
}

///|
pub impl @lattices.TreeLattice for ShortRateTree with fn discount(
  self,
  index,
  node,
) raise {
  self.discount(index, node)
}

///|
pub impl @lattices.TreeLattice for ShortRateTree with fn descendant(
  self,
  index,
  node,
  branch,
) {
  self.descendant(index, node, branch)
}

///|
pub impl @lattices.TreeLattice for ShortRateTree with fn probability(
  self,
  index,
  node,
  branch,
) {
  self.probability(index, node, branch)
}

///|
pub impl @lattices.TreeLattice for ShortRateTree with fn grid(self, time) raise {
  @lattices.TreeLattice1D::grid(self, time)
}

///|
pub impl @lattices.TreeLattice1D for ShortRateTree with fn underlying(
  self,
  index,
  node,
) raise {
  self.underlying(index, node)
}

///|
/// Single-factor affine models provide A(t,T) and B(t,T) for
/// P(t,T,r) = A(t,T) exp(-B(t,T) r). Implementations of AffineModel must
/// delegate discount to affine_discount and discount_bond to
/// affine_discount_bond. They must implement discount_bond_option themselves
/// because QuantLib leaves that operation pure virtual here.
pub(open) trait OneFactorAffineModel: OneFactorModel + @models.AffineModel {
  fn a(Self, Double, Double) -> Double raise
  fn b(Self, Double, Double) -> Double raise
  fn affine_discount_bond(Self, Double, Double, @linear_algebra.QlArray) -> Double raise = _
  fn affine_discount_bond_rate(Self, Double, Double, Double) -> Double raise = _
  fn affine_discount(Self, Double) -> Double raise = _
}

///|
impl OneFactorAffineModel with fn affine_discount_bond_rate(
  self,
  now,
  maturity,
  rate,
) raise {
  self.a(now, maturity) * @math.exp(-self.b(now, maturity) * rate)
}

///|
impl OneFactorAffineModel with fn affine_discount_bond(
  self,
  now,
  maturity,
  factors,
) raise {
  self.affine_discount_bond_rate(now, maturity, factors[0])
}

///|
impl OneFactorAffineModel with fn affine_discount(self, t) raise {
  let dynamics = OneFactorModel::dynamics(self)
  let x0 = dynamics.process().x0()
  let rate = dynamics.short_rate(0.0, x0)
  self.affine_discount_bond_rate(0.0, t, rate)
}
