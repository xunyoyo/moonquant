// Ported from QuantLib v1.44 ql/methods/lattices/lattice1d.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
/// One-dimensional tree lattice adapter. Implementations provide the
/// underlying value at each level and node, as in C++ TreeLattice1D.
pub(open) trait TreeLattice1D: TreeLattice {
  fn underlying(Self, Int32, Int32) -> Double raise @base.QlError
  fn grid(Self, Double) -> @linear_algebra.QlArray raise @base.QlError = _
}

///|
/// Builds a one-dimensional grid from the tree's underlying values.
impl TreeLattice1D with fn grid(self, time) raise {
  let index = @lattice.Lattice::time_grid(self).index(time)
  let values = @linear_algebra.QlArray::new(TreeLattice::size(self, index))
  for node in 0..<values.length() {
    values[node] = TreeLattice1D::underlying(self, index, node)
  }
  values
}
