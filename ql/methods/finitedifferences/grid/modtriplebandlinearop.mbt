// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/modtriplebandlinearop.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Klaus Spanderen

///|
/// Triple-band operator with indexed coefficient access.
pub struct ModTripleBandLinearOp {
  priv mut base_ : TripleBandLinearOp
}

///|
pub fn ModTripleBandLinearOp::new(
  direction : Int32,
  mesher : &FdmMesher,
) -> ModTripleBandLinearOp {
  { base_: TripleBandLinearOp::new(direction, mesher), }
}

///|
pub fn ModTripleBandLinearOp::from_operator(
  operator : TripleBandLinearOp,
) -> ModTripleBandLinearOp {
  { base_: operator.copy(), }
}

///|
pub fn ModTripleBandLinearOp::lower(
  self : ModTripleBandLinearOp,
  index : Int32,
) -> Double {
  self.base_.base_.lower_[index]
}

///|
pub fn ModTripleBandLinearOp::set_lower(
  self : ModTripleBandLinearOp,
  index : Int32,
  value : Double,
) -> Unit {
  self.base_.base_.lower_[index] = value
}

///|
pub fn ModTripleBandLinearOp::diag(
  self : ModTripleBandLinearOp,
  index : Int32,
) -> Double {
  self.base_.base_.diag_[index]
}

///|
pub fn ModTripleBandLinearOp::set_diag(
  self : ModTripleBandLinearOp,
  index : Int32,
  value : Double,
) -> Unit {
  self.base_.base_.diag_[index] = value
}

///|
pub fn ModTripleBandLinearOp::upper(
  self : ModTripleBandLinearOp,
  index : Int32,
) -> Double {
  self.base_.base_.upper_[index]
}

///|
pub fn ModTripleBandLinearOp::set_upper(
  self : ModTripleBandLinearOp,
  index : Int32,
  value : Double,
) -> Unit {
  self.base_.base_.upper_[index] = value
}

///|
pub fn ModTripleBandLinearOp::apply(
  self : ModTripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.base_.apply(values)
}

///|
pub fn ModTripleBandLinearOp::to_matrix(
  self : ModTripleBandLinearOp,
) -> @linear_algebra.SparseMatrix raise @base.QlError {
  self.base_.to_matrix()
}

///|
pub fn ModTripleBandLinearOp::solve_splitting(
  self : ModTripleBandLinearOp,
  rhs : @linear_algebra.QlArray,
  a : Double,
  b~ : Double = 1.0,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.base_.solve_splitting(rhs, a, b~)
}

///|
pub fn ModTripleBandLinearOp::mult(
  self : ModTripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  self.base_.mult(values)
}

///|
pub fn ModTripleBandLinearOp::multR(
  self : ModTripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp raise @base.QlError {
  self.base_.multR(values)
}

///|
pub fn ModTripleBandLinearOp::add(
  self : ModTripleBandLinearOp,
  other : TripleBandLinearOp,
) -> TripleBandLinearOp {
  self.base_.add(other)
}

///|
pub fn ModTripleBandLinearOp::add_diagonal(
  self : ModTripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  self.base_.add_diagonal(values)
}

///|
pub fn ModTripleBandLinearOp::axpyb(
  self : ModTripleBandLinearOp,
  a : @linear_algebra.QlArray,
  x : TripleBandLinearOp,
  y : TripleBandLinearOp,
  b : @linear_algebra.QlArray,
) -> Unit {
  self.base_.axpyb(a, x, y, b)
}

///|
pub fn ModTripleBandLinearOp::swap(
  self : ModTripleBandLinearOp,
  other : ModTripleBandLinearOp,
) -> Unit {
  let base = self.base_
  self.base_ = other.base_
  other.base_ = base
}

///|
pub impl FdmLinearOp for ModTripleBandLinearOp with fn apply(self, values) {
  self.apply(values)
}

///|
pub impl FdmLinearOp for ModTripleBandLinearOp with fn to_matrix(self) {
  self.to_matrix()
}
