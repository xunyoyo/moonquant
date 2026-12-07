// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/secondderivativeop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/secondderivativeop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Second derivative operator on a nonuniform finite-difference mesh.
pub struct SecondDerivativeOp {
  priv mut base_ : TripleBandLinearOp
}

///|
pub fn SecondDerivativeOp::new(
  direction : Int32,
  mesher : &FdmMesher,
) -> SecondDerivativeOp raise @base.QlError {
  let layout = mesher.layout()
  let dimensions = layout.dim()
  @base.ql_require(
    direction >= 0 && direction < dimensions.length(),
    "derivative direction out of range",
  )
  let base = TripleBandLinearOp::new(direction, mesher)
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let i = iter.index()
    let hm = mesher.dminus(iter, direction)
    let hp = mesher.dplus(iter, direction)
    let zetam1 = hm * (hm + hp)
    let zeta0 = hm * hp
    let zetap1 = hp * (hm + hp)
    let coordinate = iter.coordinates()[direction]
    if coordinate == 0 || coordinate == dimensions[direction] - 1 {
      base.base().set_lower(i, 0.0)
      base.base().set_diag(i, 0.0)
      base.base().set_upper(i, 0.0)
    } else {
      base.base().set_lower(i, 2.0 / zetam1)
      base.base().set_diag(i, -2.0 / zeta0)
      base.base().set_upper(i, 2.0 / zetap1)
    }
    iter.next()
  }
  { base_: base, }
}

///|
pub fn SecondDerivativeOp::apply(
  self : SecondDerivativeOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.base_.apply(values)
}

///|
pub fn SecondDerivativeOp::to_matrix(
  self : SecondDerivativeOp,
) -> @linear_algebra.SparseMatrix raise @base.QlError {
  self.base_.to_matrix()
}

///|
pub fn SecondDerivativeOp::solve_splitting(
  self : SecondDerivativeOp,
  rhs : @linear_algebra.QlArray,
  a : Double,
  b~ : Double = 1.0,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.base_.solve_splitting(rhs, a, b~)
}

///|
pub fn SecondDerivativeOp::mult(
  self : SecondDerivativeOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  self.base_.mult(values)
}

///|
pub fn SecondDerivativeOp::multR(
  self : SecondDerivativeOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp raise @base.QlError {
  self.base_.multR(values)
}

///|
pub fn SecondDerivativeOp::add(
  self : SecondDerivativeOp,
  other : TripleBandLinearOp,
) -> TripleBandLinearOp {
  self.base_.add(other)
}

///|
pub fn SecondDerivativeOp::add_diagonal(
  self : SecondDerivativeOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  self.base_.add_diagonal(values)
}

///|
pub fn SecondDerivativeOp::axpyb(
  self : SecondDerivativeOp,
  a : @linear_algebra.QlArray,
  x : TripleBandLinearOp,
  y : TripleBandLinearOp,
  b : @linear_algebra.QlArray,
) -> Unit {
  self.base_.axpyb(a, x, y, b)
}

///|
pub fn SecondDerivativeOp::swap(
  self : SecondDerivativeOp,
  other : SecondDerivativeOp,
) -> Unit {
  let base = self.base_
  self.base_ = other.base_
  other.base_ = base
}

///|
pub impl FdmLinearOp for SecondDerivativeOp with fn apply(self, values) {
  self.apply(values)
}

///|
pub impl FdmLinearOp for SecondDerivativeOp with fn to_matrix(self) {
  self.to_matrix()
}
