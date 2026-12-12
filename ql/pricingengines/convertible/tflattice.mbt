// Ported from QuantLib v1.44 ql/methods/lattices/tflattice.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Theo Boafo
// Copyright (C) 2006 StatPro Italia srl

///|
let discretized_convertible_slot : Ref[DiscretizedConvertible?] = Ref(None)

///|
/// Publishes the original convertible to the cross-package dispatch slot (D0357, K0056).
pub fn publish_discretized_convertible(asset : DiscretizedConvertible) -> Unit {
  discretized_convertible_slot.val = Some(asset)
}

///|
/// Corresponds to `dynamic_cast<DiscretizedConvertible&>` at tflattice.hpp:139.
pub fn as_discretized_convertible(
  asset : &@lattice.DiscretizedAsset,
) -> DiscretizedConvertible? {
  discretized_convertible_slot.val = None
  @lattice.DiscretizedAsset::publish_self(asset)
  let result = discretized_convertible_slot.val
  discretized_convertible_slot.val = None
  result
}

///|
/// Binomial lattice approximating the Tsiveriotis-Fernandes model for
/// discretized convertible bonds.
pub struct TsiveriotisFernandesLattice {
  priv black_scholes : @lattices.BlackScholesLattice
  priv credit_spread : @base.Spread
}

///|
/// Volatility and dividend yield are retained in the constructor signature.
/// QuantLib v1.44 uses the supplied tree and does not read these arguments.
pub fn TsiveriotisFernandesLattice::new(
  tree : &@lattices.BinomialTree,
  risk_free_rate : @base.Rate,
  end : @base.Time,
  steps : @base.Size,
  credit_spread : @base.Spread,
  _volatility : @base.Volatility,
  _dividend_yield : @base.Spread,
) -> Self raise @base.QlError {
  let black_scholes = @lattices.BlackScholesLattice::new(
    tree, risk_free_rate, end, steps,
  )
  let up = black_scholes.up_probability()
  @base.ql_require(up <= 1.0, "probability (\{up}) higher than one")
  @base.ql_require(up >= 0.0, "negative (\{up}) probability")
  { black_scholes, credit_spread, }
}

///|
#alias(creditSpread)
pub fn TsiveriotisFernandesLattice::credit_spread(self : Self) -> @base.Spread {
  self.credit_spread
}

///|
#alias(riskFreeRate)
pub fn TsiveriotisFernandesLattice::risk_free_rate(self : Self) -> @base.Rate {
  self.black_scholes.risk_free_rate()
}

///|
pub fn TsiveriotisFernandesLattice::dt(self : Self) -> @base.Time {
  self.black_scholes.dt()
}

///|
pub fn TsiveriotisFernandesLattice::size(self : Self, index : Int32) -> Int32 {
  self.black_scholes.size(index)
}

///|
pub fn TsiveriotisFernandesLattice::discount(
  self : Self,
  index : Int32,
  node : Int32,
) -> Double {
  self.black_scholes.discount(index, node)
}

///|
pub fn TsiveriotisFernandesLattice::descendant(
  self : Self,
  index : Int32,
  node : Int32,
  branch : Int32,
) -> Int32 {
  self.black_scholes.descendant(index, node, branch)
}

///|
pub fn TsiveriotisFernandesLattice::probability(
  self : Self,
  index : Int32,
  node : Int32,
  branch : Int32,
) -> Double {
  self.black_scholes.probability(index, node, branch)
}

///|
pub fn TsiveriotisFernandesLattice::underlying(
  self : Self,
  index : Int32,
  node : Int32,
) -> Double {
  self.black_scholes.underlying(index, node)
}

///|
/// Rolls back values, conversion probabilities and spread-adjusted rates by
/// one level. Corresponds to the protected C++ stepback (K0016).
pub fn TsiveriotisFernandesLattice::stepback(
  self : Self,
  index : Int32,
  values : @linear_algebra.QlArray,
  conversion_probability : @linear_algebra.QlArray,
  spread_adjusted_rate : @linear_algebra.QlArray,
  new_values : @linear_algebra.QlArray,
  new_conversion_probability : @linear_algebra.QlArray,
  new_spread_adjusted_rate : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  let size = self.size(index)
  if size <= 0 {
    return
  }
  // Raise QlError for an undersized buffer, where C++ would index out of bounds.
  @base.ql_require(
    values.length() > size &&
    conversion_probability.length() > size &&
    spread_adjusted_rate.length() > size &&
    new_values.length() >= size &&
    new_conversion_probability.length() >= size &&
    new_spread_adjusted_rate.length() >= size,
    "insufficient array length for convertible stepback at level \{index}",
  )
  let down = self.black_scholes.down_probability()
  let up = self.black_scholes.up_probability()
  let risk_free_rate = self.risk_free_rate()
  let dt = self.dt()
  for j in 0..<size {
    let probability = down * conversion_probability[j] +
      up * conversion_probability[j + 1]
    new_conversion_probability[j] = probability
    new_spread_adjusted_rate[j] = probability * risk_free_rate +
      (1.0 - probability) * (risk_free_rate + self.credit_spread)
    new_values[j] = down * values[j] / (1.0 + spread_adjusted_rate[j] * dt) +
      up * values[j + 1] / (1.0 + spread_adjusted_rate[j + 1] * dt)
  }
}

///|
fn replace_convertible_step_array(
  target : @linear_algebra.QlArray,
  source : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  target.resize(source.length())
  for j in 0..<source.length() {
    target[j] = source[j]
  }
}

///|
pub impl @lattice.Lattice for TsiveriotisFernandesLattice with fn rollback(
  self,
  asset,
  to,
) raise {
  @lattice.Lattice::partial_rollback(self, asset, to)
  asset.adjust_values()
}

///|
pub impl @lattice.Lattice for TsiveriotisFernandesLattice with fn partial_rollback(
  self,
  asset,
  to,
) raise {
  let from = asset.time()
  if @math.close(from, to) {
    return
  }
  @base.ql_require(
    from > to,
    "cannot roll the asset back to\{to} (it is already at t = \{from})",
  )
  guard as_discretized_convertible(asset) is Some(convertible) else {
    @base.ql_fail(
      "TsiveriotisFernandesLattice requires a DiscretizedConvertible asset",
    )
  }
  let grid = @lattice.Lattice::time_grid(self)
  let from_index = grid.index(from)
  let to_index = grid.index(to)
  for index = from_index - 1; index >= to_index; index = index - 1 {
    let size = self.size(index)
    let new_values = @linear_algebra.QlArray::new(size)
    let new_rates = @linear_algebra.QlArray::new(size)
    let new_probabilities = @linear_algebra.QlArray::new(size)
    let rates = convertible.spread_adjusted_rate_mut()
    let probabilities = convertible.conversion_probability_mut()
    self.stepback(
      index,
      @lattice.DiscretizedAsset::values_mut(convertible),
      probabilities,
      rates,
      new_values,
      new_probabilities,
      new_rates,
    )
    @lattice.DiscretizedAsset::set_time(convertible, grid[index])
    @lattice.DiscretizedAsset::set_values(convertible, new_values)
    replace_convertible_step_array(rates, new_rates)
    replace_convertible_step_array(probabilities, new_probabilities)
    if index != to_index {
      @lattice.DiscretizedAsset::adjust_values(convertible)
    }
  }
}

///|
pub impl @lattice.Lattice for TsiveriotisFernandesLattice with fn base(self) {
  @lattices.TreeLattice::base(self)
}

///|
pub impl @lattice.Lattice for TsiveriotisFernandesLattice with fn identity(self) {
  @lattices.TreeLattice::identity(self)
}

///|
pub impl @lattice.Lattice for TsiveriotisFernandesLattice with fn initialize(
  self,
  asset,
  time,
) raise {
  @lattices.TreeLattice::initialize(self, asset, time)
}

///|
pub impl @lattice.Lattice for TsiveriotisFernandesLattice with fn present_value(
  self,
  asset,
) raise {
  @lattices.TreeLattice::present_value(self, asset)
}

///|
pub impl @lattice.Lattice for TsiveriotisFernandesLattice with fn grid(
  self,
  time,
) raise {
  @lattices.TreeLattice1D::grid(self, time)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn tree_lattice_base(
  self,
) {
  @lattices.TreeLattice::tree_lattice_base(self.black_scholes)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn size(
  self,
  index,
) {
  self.size(index)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn discount(
  self,
  index,
  node,
) {
  self.discount(index, node)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn descendant(
  self,
  index,
  node,
  branch,
) {
  self.descendant(index, node, branch)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn probability(
  self,
  index,
  node,
  branch,
) {
  self.probability(index, node, branch)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn grid(
  self,
  time,
) raise {
  @lattices.TreeLattice1D::grid(self, time)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn partial_rollback(
  self,
  asset,
  to,
) raise {
  @lattice.Lattice::partial_rollback(self, asset, to)
}

///|
pub impl @lattices.TreeLattice for TsiveriotisFernandesLattice with fn stepback(
  self,
  index,
  values,
  new_values,
) {
  self.black_scholes.stepback(index, values, new_values)
}

///|
pub impl @lattices.TreeLattice1D for TsiveriotisFernandesLattice with fn underlying(
  self,
  index,
  node,
) {
  self.underlying(index, node)
}
