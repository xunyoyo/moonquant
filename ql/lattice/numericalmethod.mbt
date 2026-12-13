// Ported from QuantLib v1.44 ql/numericalmethod.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb

///|
/// Holds the protected C++ time grid (K0016).
pub struct LatticeBase {
  priv mut time_grid : TimeGrid
}

///|
pub fn LatticeBase::new(time_grid : TimeGrid) -> LatticeBase {
  { time_grid, }
}

///|
/// Returns the grid, whose public API provides read-only access (K0033).
pub fn LatticeBase::time_grid(self : LatticeBase) -> TimeGrid {
  self.time_grid
}

///|
/// Replaces the lattice's time grid. Corresponds to protected `t_` in C++.
pub fn LatticeBase::set_time_grid(
  self : LatticeBase,
  time_grid : TimeGrid,
) -> Unit {
  self.time_grid = time_grid
}

///|
/// Stable identity token required for a MoonBit lattice adapter. Each adapter
/// must keep a distinct token, even when adapters share a LatticeBase.
pub struct LatticeIdentity {
  priv marker : Int32
}

///|
pub fn LatticeIdentity::new() -> LatticeIdentity {
  { marker: 0, }
}

///|
/// Numerical method used to evolve discretized assets.
pub(open) trait Lattice {
  fn base(Self) -> LatticeBase
  fn identity(Self) -> LatticeIdentity
  fn publish_self(Self) -> Unit = _
  fn time_grid(Self) -> TimeGrid = _
  fn initialize(Self, &DiscretizedAsset, @base.Time) -> Unit raise
  fn rollback(Self, &DiscretizedAsset, @base.Time) -> Unit raise
  fn partial_rollback(Self, &DiscretizedAsset, @base.Time) -> Unit raise
  fn present_value(Self, &DiscretizedAsset) -> @base.Real raise
  fn grid(Self, @base.Time) -> @linear_algebra.QlArray raise
}

///|
impl Lattice with fn publish_self(_self) {
  ()
}

///|
impl Lattice with fn time_grid(self) {
  self.base().time_grid()
}
