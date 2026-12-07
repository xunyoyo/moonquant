// Ported from QuantLib v1.44 ql/methods/lattices/lattice.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
/// Shared state for the C++ CRTP TreeLattice base. `state_prices_` is the
/// protected Arrow-Debreu price table and `n_` is its private branch count.
pub struct TreeLatticeBase {
  priv lattice_base : @lattice.LatticeBase
  priv identity : @lattice.LatticeIdentity
  priv n_ : Int32
  priv mut state_prices_ : Array[@linear_algebra.QlArray]
  priv mut state_prices_limit_ : Int32
}

///|
pub fn TreeLatticeBase::new(
  time_grid : @lattice.TimeGrid,
  branches : Int32,
) -> TreeLatticeBase raise @base.QlError {
  @base.ql_require(branches > 0, "there is no zeronomial lattice!")
  {
    lattice_base: @lattice.LatticeBase::new(time_grid),
    identity: @lattice.LatticeIdentity::new(),
    n_: branches,
    state_prices_: [@linear_algebra.QlArray::new(1, fill=1.0)],
    state_prices_limit_: 0,
  }
}

///|
/// C++ `computeStatePrices` is protected. This method is public so derived
/// lattice implementations in other packages can use it (K0016).
pub fn TreeLatticeBase::compute_state_prices(
  self : TreeLatticeBase,
  until : Int32,
  size : (Int32) -> Int32,
  discount : (Int32, Int32) -> Double raise,
  descendant : (Int32, Int32, Int32) -> Int32,
  probability : (Int32, Int32, Int32) -> Double,
) -> Unit raise {
  for i = self.state_prices_limit_; i < until; i = i + 1 {
    self.state_prices_.push(@linear_algebra.QlArray::new(size(i + 1)))
    let next_prices = self.state_prices_[i + 1]
    let current_prices = self.state_prices_[i]
    for j = 0; j < size(i); j = j + 1 {
      let discount_factor = discount(i, j)
      let discounted_price = current_prices[j] * discount_factor
      for branch = 0; branch < self.n_; branch = branch + 1 {
        let next_index = descendant(i, j, branch)
        next_prices[next_index] = next_prices[next_index] +
          discounted_price * probability(i, j, branch)
      }
    }
  }
  self.state_prices_limit_ = until
}

///|
/// Returns a snapshot of C++ `statePrices(i)`, which returns a const reference
/// (K0033).
pub fn TreeLatticeBase::state_prices(
  self : TreeLatticeBase,
  index : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.state_prices_.length(),
    "state price index out of range",
  )
  self.state_prices_[index].copy()
}

///|
/// Mutable access for derived implementations, corresponding to protected
/// C++ `statePrices_`.
pub fn TreeLatticeBase::state_prices_mut(
  self : TreeLatticeBase,
) -> Array[@linear_algebra.QlArray] {
  self.state_prices_
}

///|
/// C++ TreeLattice uses CRTP to obtain size, discount, descendant,
/// probability and optionally stepback from its concrete implementation.
pub(open) trait TreeLattice: @lattice.Lattice {
  fn tree_lattice_base(Self) -> TreeLatticeBase
  fn base(Self) -> @lattice.LatticeBase = _
  fn identity(Self) -> @lattice.LatticeIdentity = _
  fn size(Self, Int32) -> Int32
  fn discount(Self, Int32, Int32) -> Double raise
  fn descendant(Self, Int32, Int32, Int32) -> Int32
  fn probability(Self, Int32, Int32, Int32) -> Double
  fn grid(Self, Double) -> @linear_algebra.QlArray raise @base.QlError
  fn initialize(Self, &@lattice.DiscretizedAsset, Double) -> Unit raise = _
  fn rollback(Self, &@lattice.DiscretizedAsset, Double) -> Unit raise = _
  fn partial_rollback(Self, &@lattice.DiscretizedAsset, Double) -> Unit raise = _
  fn present_value(Self, &@lattice.DiscretizedAsset) -> Double raise = _
  fn state_prices(Self, Int32) -> @linear_algebra.QlArray raise = _
  fn stepback(Self, Int32, @linear_algebra.QlArray, @linear_algebra.QlArray) -> Unit raise = _
}

///|
impl TreeLattice with fn base(self) {
  self.tree_lattice_base().lattice_base
}

///|
impl TreeLattice with fn identity(self) {
  self.tree_lattice_base().identity
}

///|
impl TreeLattice with fn initialize(self, asset, time) raise {
  let index = @lattice.Lattice::time_grid(self).index(time)
  asset.set_time(time)
  asset.reset(self.size(index))
}

///|
impl TreeLattice with fn rollback(self, asset, to) raise {
  @lattice.Lattice::partial_rollback(self, asset, to)
  asset.adjust_values()
}

///|
impl TreeLattice with fn partial_rollback(self, asset, to) raise {
  let from = asset.time()
  if @math.close(from, to) {
    return
  }
  @base.ql_require(
    from > to,
    "cannot roll the asset back to \{to} (it is already at t = \{from})",
  )
  let grid = @lattice.Lattice::time_grid(self)
  let from_index = grid.index(from)
  let to_index = grid.index(to)
  for index = from_index - 1; index >= to_index; index = index - 1 {
    let new_values = @linear_algebra.QlArray::new(self.size(index))
    self.stepback(index, asset.values(), new_values)
    asset.set_time(grid[index])
    asset.set_values(new_values)
    if index != to_index {
      asset.adjust_values()
    }
  }
}

///|
impl TreeLattice with fn present_value(self, asset) raise {
  let index = @lattice.Lattice::time_grid(self).index(asset.time())
  asset.values().dot_product(self.state_prices(index))
}

///|
impl TreeLattice with fn state_prices(self, index) raise {
  let base = self.tree_lattice_base()
  if index > base.state_prices_limit_ {
    base.compute_state_prices(
      index,
      fn(i) { self.size(i) },
      fn(i, j) raise { self.discount(i, j) },
      fn(i, j, branch) { self.descendant(i, j, branch) },
      fn(i, j, branch) { self.probability(i, j, branch) },
    )
  }
  base.state_prices(index)
}

///|
impl TreeLattice with fn stepback(self, index, values, new_values) raise {
  for node = 0; node < self.size(index); node = node + 1 {
    let mut value = 0.0
    for branch = 0; branch < self.tree_lattice_base().n_; branch = branch + 1 {
      value = value +
        self.probability(index, node, branch) *
        values[self.descendant(index, node, branch)]
    }
    value = value * self.discount(index, node)
    new_values[node] = value
  }
}
