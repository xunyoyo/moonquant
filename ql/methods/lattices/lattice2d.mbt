// Ported from QuantLib v1.44 ql/methods/lattices/lattice2d.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
/// Tree interface required by the two-dimensional lattice. This captures
/// the C++ tree template's static branch count and per-level operations.
pub(open) trait TreeLattice2DTree: Tree {
  fn branches(Self) -> Int32
  fn time_grid(Self) -> @lattice.TimeGrid
  fn size(Self, Int32) -> Int32
  fn underlying(Self, Int32, Int32) -> Double
  fn descendant(Self, Int32, Int32, Int32) -> Int32
  fn probability(Self, Int32, Int32, Int32) -> Double
}

///|
/// State held by a C++ TreeLattice2D base subobject.
pub struct TreeLattice2DBase {
  priv tree_lattice_base_ : TreeLatticeBase
  priv mut tree1_ : &TreeLattice2DTree
  priv mut tree2_ : &TreeLattice2DTree
  priv branches_ : Int32
  priv correlation_ : Double
  priv adjustment_ : @linear_algebra.Matrix
}

///|
/// Constructs the shared two-tree state and correlation correction matrix.
pub fn TreeLattice2DBase::new(
  tree1 : &TreeLattice2DTree,
  tree2 : &TreeLattice2DTree,
  correlation : Double,
) -> TreeLattice2DBase raise @base.QlError {
  let branches = TreeLattice2DTree::branches(tree1)
  let adjustment = @linear_algebra.Matrix::new(branches, branches)
  let tree_lattice_base = TreeLatticeBase::new(
    TreeLattice2DTree::time_grid(tree1),
    branches * branches,
  )
  if correlation < 0.0 && branches == TRINOMIAL_BRANCHES {
    adjustment[(0, 0)] = -1.0
    adjustment[(0, 1)] = -4.0
    adjustment[(0, 2)] = 5.0
    adjustment[(1, 0)] = -4.0
    adjustment[(1, 1)] = 8.0
    adjustment[(1, 2)] = -4.0
    adjustment[(2, 0)] = 5.0
    adjustment[(2, 1)] = -4.0
    adjustment[(2, 2)] = -1.0
  } else {
    adjustment[(0, 0)] = 5.0
    adjustment[(0, 1)] = -4.0
    adjustment[(0, 2)] = -1.0
    adjustment[(1, 0)] = -4.0
    adjustment[(1, 1)] = 8.0
    adjustment[(1, 2)] = -4.0
    adjustment[(2, 0)] = -1.0
    adjustment[(2, 1)] = -4.0
    adjustment[(2, 2)] = 5.0
  }
  {
    tree_lattice_base_: tree_lattice_base,
    tree1_: tree1,
    tree2_: tree2,
    branches_: branches,
    correlation_: correlation.abs(),
    adjustment_: adjustment,
  }
}

///|
/// Returns the inherited C++ TreeLattice state for derived adapters.
pub fn TreeLattice2DBase::tree_lattice_base(
  self : TreeLattice2DBase,
) -> TreeLatticeBase {
  self.tree_lattice_base_
}

///|
/// Accesses C++ protected `tree1_` for derived lattice adapters.
pub fn TreeLattice2DBase::tree1(self : TreeLattice2DBase) -> &TreeLattice2DTree {
  self.tree1_
}

///|
/// Replaces the C++ protected `tree1_` pointer used by inherited operations.
pub fn TreeLattice2DBase::set_tree1(
  self : TreeLattice2DBase,
  tree : &TreeLattice2DTree,
) -> Unit {
  self.tree1_ = tree
}

///|
/// Accesses C++ protected `tree2_` for derived lattice adapters.
pub fn TreeLattice2DBase::tree2(self : TreeLattice2DBase) -> &TreeLattice2DTree {
  self.tree2_
}

///|
/// Replaces the C++ protected `tree2_` pointer used by inherited operations.
pub fn TreeLattice2DBase::set_tree2(
  self : TreeLattice2DBase,
  tree : &TreeLattice2DTree,
) -> Unit {
  self.tree2_ = tree
}

///|
/// C++ `TreeLattice2D` is an abstract CRTP base. Derived lattice adapters
/// embed `TreeLattice2DBase` and inherit these implementations.
pub(open) trait TreeLattice2D: TreeLattice {
  fn tree_lattice_2d_base(Self) -> TreeLattice2DBase
  fn size(Self, Int32) -> Int32 = _
  fn descendant(Self, Int32, Int32, Int32) -> Int32 = _
  fn probability(Self, Int32, Int32, Int32) -> Double = _
  fn grid(Self, Double) -> @linear_algebra.QlArray raise @base.QlError = _
}

///|
impl TreeLattice2D with fn grid(_self, _time) raise {
  @base.ql_fail("not implemented")
}

///|
impl TreeLattice2D with fn size(self, index) {
  let base = self.tree_lattice_2d_base()
  TreeLattice2DTree::size(base.tree1_, index) *
  TreeLattice2DTree::size(base.tree2_, index)
}

///|
impl TreeLattice2D with fn descendant(self, index, node, branch) {
  let base = self.tree_lattice_2d_base()
  let size = TreeLattice2DTree::size(base.tree1_, index)
  let index1 = node % size
  let index2 = node / size
  let branch1 = branch % base.branches_
  let branch2 = branch / base.branches_
  let next_size = TreeLattice2DTree::size(base.tree1_, index + 1)
  TreeLattice2DTree::descendant(base.tree1_, index, index1, branch1) +
  TreeLattice2DTree::descendant(base.tree2_, index, index2, branch2) * next_size
}

///|
impl TreeLattice2D with fn probability(self, index, node, branch) {
  let base = self.tree_lattice_2d_base()
  let size = TreeLattice2DTree::size(base.tree1_, index)
  let index1 = node % size
  let index2 = node / size
  let branch1 = branch % base.branches_
  let branch2 = branch / base.branches_
  let prob1 = TreeLattice2DTree::probability(
    base.tree1_,
    index,
    index1,
    branch1,
  )
  let prob2 = TreeLattice2DTree::probability(
    base.tree2_,
    index,
    index2,
    branch2,
  )
  prob1 * prob2 +
  base.correlation_ * base.adjustment_[(branch1, branch2)] / 36.0
}

///|
pub impl TreeLattice2DTree for TrinomialTree with fn branches(_self) {
  TRINOMIAL_BRANCHES
}

///|
pub impl TreeLattice2DTree for TrinomialTree with fn time_grid(self) {
  self.time_grid()
}

///|
pub impl TreeLattice2DTree for TrinomialTree with fn size(self, index) {
  self.size(index)
}

///|
pub impl TreeLattice2DTree for TrinomialTree with fn underlying(
  self,
  index,
  node,
) {
  self.underlying(index, node)
}

///|
pub impl TreeLattice2DTree for TrinomialTree with fn descendant(
  self,
  index,
  node,
  branch,
) {
  self.descendant(index, node, branch)
}

///|
pub impl TreeLattice2DTree for TrinomialTree with fn probability(
  self,
  index,
  node,
  branch,
) {
  self.probability(index, node, branch)
}
