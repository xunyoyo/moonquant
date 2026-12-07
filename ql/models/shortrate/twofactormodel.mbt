// Ported from QuantLib v1.44 ql/models/shortrate/twofactormodel.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/twofactormodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
/// Two-factor short-rate dynamics retain the two state-variable processes and
/// their Brownian correlation.
pub struct TwoFactorShortRateDynamicsBase {
  priv x_process : &@processes.StochasticProcess1D
  priv y_process : &@processes.StochasticProcess1D
  priv correlation : Double
}

///|
pub fn TwoFactorShortRateDynamicsBase::new(
  x_process : &@processes.StochasticProcess1D,
  y_process : &@processes.StochasticProcess1D,
  correlation : Double,
) -> TwoFactorShortRateDynamicsBase {
  { x_process, y_process, correlation, }
}

///|
pub fn TwoFactorShortRateDynamicsBase::x_process(
  self : TwoFactorShortRateDynamicsBase,
) -> &@processes.StochasticProcess1D {
  self.x_process
}

///|
pub fn TwoFactorShortRateDynamicsBase::y_process(
  self : TwoFactorShortRateDynamicsBase,
) -> &@processes.StochasticProcess1D {
  self.y_process
}

///|
pub fn TwoFactorShortRateDynamicsBase::correlation(
  self : TwoFactorShortRateDynamicsBase,
) -> Double {
  self.correlation
}

///|
/// Two-factor short-rate dynamics expose the short-rate function and the
/// correlated joint process.
pub(open) trait TwoFactorShortRateDynamics {
  fn base(Self) -> TwoFactorShortRateDynamicsBase
  fn short_rate(Self, Double, Double, Double) -> Double raise
  fn x_process(Self) -> &@processes.StochasticProcess1D = _
  fn y_process(Self) -> &@processes.StochasticProcess1D = _
  fn correlation(Self) -> Double = _
  fn process(Self) -> &@processes.StochasticProcess raise = _
}

///|
impl TwoFactorShortRateDynamics with fn x_process(self) {
  self.base().x_process()
}

///|
impl TwoFactorShortRateDynamics with fn y_process(self) {
  self.base().y_process()
}

///|
impl TwoFactorShortRateDynamics with fn correlation(self) {
  self.base().correlation()
}

///|
impl TwoFactorShortRateDynamics with fn process(self) raise {
  let correlation = @linear_algebra.Matrix::new(2, 2)
  correlation[(0, 0)] = 1.0
  correlation[(1, 1)] = 1.0
  correlation[(0, 1)] = self.correlation()
  correlation[(1, 0)] = self.correlation()
  let processes : Array[&@processes.StochasticProcess1D] = [
    self.x_process(),
    self.y_process(),
  ]
  @multi.StochasticProcessArray::new(processes, correlation)
}

///|
/// Two-factor short-rate models provide their dynamics and the default
/// two-dimensional trinomial lattice construction. Implement
/// ShortRateModel::tree by delegating to TwoFactorModel::two_factor_tree
/// (K0055) for each concrete model.
pub(open) trait TwoFactorModel: @models.ShortRateModel {
  fn dynamics(Self) -> &TwoFactorShortRateDynamics raise
  fn two_factor_tree(Self, @lattice.TimeGrid) -> TwoFactorShortRateTree raise = _
}

///|
/// This is the default body for the inherited ShortRateModel::tree slot.
/// Concrete TwoFactorModel implementations delegate that parent slot here.
impl TwoFactorModel with fn two_factor_tree(self, grid) raise {
  let dynamics = self.dynamics()
  let tree1 = @lattices.TrinomialTree::new(dynamics.x_process(), grid)
  let tree2 = @lattices.TrinomialTree::new(dynamics.y_process(), grid)
  TwoFactorShortRateTree::new(tree1, tree2, dynamics)
}

///|
/// Recombining lattice combining two trinomial trees and discounting with the
/// supplied two-factor short-rate dynamics.
pub struct TwoFactorShortRateTree {
  priv tree_lattice_2d_base : @lattices.TreeLattice2DBase
  priv tree1 : @lattices.TrinomialTree
  priv tree2 : @lattices.TrinomialTree
  priv dynamics : &TwoFactorShortRateDynamics
  priv time_grid : @lattice.TimeGrid
}

///|
pub fn TwoFactorShortRateTree::new(
  tree1 : @lattices.TrinomialTree,
  tree2 : @lattices.TrinomialTree,
  dynamics : &TwoFactorShortRateDynamics,
) -> TwoFactorShortRateTree raise @base.QlError {
  let tree_lattice_2d_base = @lattices.TreeLattice2DBase::new(
    tree1,
    tree2,
    dynamics.correlation(),
  )
  {
    tree_lattice_2d_base,
    time_grid: tree1.time_grid(),
    tree1,
    tree2,
    dynamics,
  }
}

///|
pub fn TwoFactorShortRateTree::size(
  self : TwoFactorShortRateTree,
  index : Int32,
) -> Int32 {
  self.tree1.size(index) * self.tree2.size(index)
}

///|
pub fn TwoFactorShortRateTree::discount(
  self : TwoFactorShortRateTree,
  index : Int32,
  node : Int32,
) -> Double raise {
  let modulo = self.tree1.size(index)
  let index1 = node % modulo
  let index2 = node / modulo
  let x = self.tree1.underlying(index, index1)
  let y = self.tree2.underlying(index, index2)
  let rate = self.dynamics.short_rate(self.time_grid.get(index), x, y)
  @math.exp(-rate * self.time_grid.dt(index))
}

///|
pub impl @lattices.TreeLattice2D for TwoFactorShortRateTree with fn tree_lattice_2d_base(
  self,
) {
  self.tree_lattice_2d_base
}

///|
pub impl @lattices.TreeLattice for TwoFactorShortRateTree with fn tree_lattice_base(
  self,
) {
  self.tree_lattice_2d_base.tree_lattice_base()
}

///|
pub impl @lattices.TreeLattice for TwoFactorShortRateTree with fn grid(
  self,
  time,
) raise {
  @lattices.TreeLattice2D::grid(self, time)
}

///|
pub impl @lattice.Lattice for TwoFactorShortRateTree with fn base(self) {
  @lattices.TreeLattice::base(self)
}

///|
pub impl @lattice.Lattice for TwoFactorShortRateTree with fn identity(self) {
  @lattices.TreeLattice::identity(self)
}

///|
pub impl @lattice.Lattice for TwoFactorShortRateTree with fn initialize(
  self,
  asset,
  time,
) raise {
  @lattices.TreeLattice::initialize(self, asset, time)
}

///|
pub impl @lattice.Lattice for TwoFactorShortRateTree with fn rollback(
  self,
  asset,
  time,
) raise {
  @lattices.TreeLattice::rollback(self, asset, time)
}

///|
pub impl @lattice.Lattice for TwoFactorShortRateTree with fn partial_rollback(
  self,
  asset,
  time,
) raise {
  @lattices.TreeLattice::partial_rollback(self, asset, time)
}

///|
pub impl @lattice.Lattice for TwoFactorShortRateTree with fn present_value(
  self,
  asset,
) raise {
  @lattices.TreeLattice::present_value(self, asset)
}

///|
pub impl @lattice.Lattice for TwoFactorShortRateTree with fn grid(self, time) raise {
  @lattices.TreeLattice2D::grid(self, time)
}

///|
pub impl @lattices.TreeLattice2D for TwoFactorShortRateTree with fn grid(
  self,
  time,
) raise {
  @lattices.TreeLattice2D::grid(self, time)
}

///|
pub impl @lattices.TreeLattice for TwoFactorShortRateTree with fn size(
  self,
  index,
) {
  @lattices.TreeLattice2D::size(self, index)
}

///|
pub impl @lattices.TreeLattice for TwoFactorShortRateTree with fn discount(
  self,
  index,
  node,
) raise {
  self.discount(index, node)
}

///|
pub impl @lattices.TreeLattice for TwoFactorShortRateTree with fn descendant(
  self,
  index,
  node,
  branch,
) {
  @lattices.TreeLattice2D::descendant(self, index, node, branch)
}

///|
pub impl @lattices.TreeLattice for TwoFactorShortRateTree with fn probability(
  self,
  index,
  node,
  branch,
) {
  @lattices.TreeLattice2D::probability(self, index, node, branch)
}
