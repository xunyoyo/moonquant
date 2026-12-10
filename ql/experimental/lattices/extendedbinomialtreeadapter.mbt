// Ported from QuantLib v1.44 ql/pricingengines/vanilla/binomialengine.hpp.
// This adapter bridges C++ BinomialVanillaEngine<ExtendedTree> template
// instantiation to MoonBit's separate tree traits without changing values.
// Approved interface bridge under D0278, following K0059.

///|
/// Bridges an extended tree into the ordinary binomial lattice interface.
/// C++ passes ExtendedBinomialTree directly as the engine template argument.
/// This adapter only bridges interfaces, as approved by D0278 and K0059.
pub struct ExtendedBinomialTreeAdapter {
  priv tree : &ExtendedBinomialTree
  priv base : @methods_lattices.BinomialTreeBase
}

///|
pub fn ExtendedBinomialTreeAdapter::new(
  tree : &ExtendedBinomialTree,
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
) -> Self raise @base.QlError {
  { tree, base: @methods_lattices.BinomialTreeBase::new(process, end, steps), }
}

///|
pub impl @methods_lattices.Tree for ExtendedBinomialTreeAdapter with fn base(
  self,
) {
  self.base.tree_base()
}

///|
pub impl @methods_lattices.BinomialTree for ExtendedBinomialTreeAdapter with fn binomial_tree_base(
  self,
) {
  self.base
}

///|
pub impl @methods_lattices.BinomialTree for ExtendedBinomialTreeAdapter with fn size(
  self,
  level,
) {
  self.tree.size(level)
}

///|
pub impl @methods_lattices.BinomialTree for ExtendedBinomialTreeAdapter with fn descendant(
  self,
  level,
  index,
  branch,
) {
  self.tree.descendant(level, index, branch)
}

///|
pub impl @methods_lattices.BinomialTree for ExtendedBinomialTreeAdapter with fn underlying(
  self,
  level,
  index,
) {
  self.tree.underlying(level, index) catch {
    error => abort(error.message())
  }
}

///|
pub impl @methods_lattices.BinomialTree for ExtendedBinomialTreeAdapter with fn probability(
  self,
  level,
  index,
  branch,
) {
  self.tree.probability(level, index, branch) catch {
    error => abort(error.message())
  }
}
