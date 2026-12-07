// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdm1dmesher.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Protected storage shared by one-dimensional FDM meshers.
pub struct Fdm1dMesherBase {
  priv locations_ : Array[Double]
  priv dplus_ : Array[Double]
  priv dminus_ : Array[Double]
}

///|
pub fn Fdm1dMesherBase::new(size : Int32) -> Fdm1dMesherBase {
  {
    locations_: Array::make(size, 0.0),
    dplus_: Array::make(size, 0.0),
    dminus_: Array::make(size, 0.0),
  }
}

///|
/// Writes a protected location entry for a derived mesher.
pub fn Fdm1dMesherBase::set_location(
  self : Fdm1dMesherBase,
  index : Int32,
  value : Double,
) -> Unit {
  self.locations_[index] = value
}

///|
/// Writes a protected forward spacing entry for a derived mesher.
pub fn Fdm1dMesherBase::set_dplus(
  self : Fdm1dMesherBase,
  index : Int32,
  value : Double,
) -> Unit {
  self.dplus_[index] = value
}

///|
/// Writes a protected backward spacing entry for a derived mesher.
pub fn Fdm1dMesherBase::set_dminus(
  self : Fdm1dMesherBase,
  index : Int32,
  value : Double,
) -> Unit {
  self.dminus_[index] = value
}

///|
pub(open) trait Fdm1dMesher {
  fn base(Self) -> Fdm1dMesherBase
  fn size(Self) -> Int32 = _
  fn dplus(Self, Int32) -> Double = _
  fn dminus(Self, Int32) -> Double = _
  fn location(Self, Int32) -> Double = _
  fn locations(Self) -> Array[Double] = _
}

///|
pub impl Fdm1dMesher for Fdm1dMesherBase with fn base(self) {
  self
}

///|
pub extend Fdm1dMesherBase with Fdm1dMesher::{
  size,
  dplus,
  dminus,
  location,
  locations,
}

///|
impl Fdm1dMesher with fn size(self) {
  self.base().locations_.length()
}

///|
impl Fdm1dMesher with fn dplus(self, index) {
  self.base().dplus_[index]
}

///|
impl Fdm1dMesher with fn dminus(self, index) {
  self.base().dminus_[index]
}

///|
impl Fdm1dMesher with fn location(self, index) {
  self.base().locations_[index]
}

///|
/// Returns a copy so callers cannot mutate the mesher's protected state (K0033).
impl Fdm1dMesher with fn locations(self) {
  self.base().locations_.copy()
}
