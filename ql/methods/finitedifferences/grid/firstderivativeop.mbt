// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/firstderivativeop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/firstderivativeop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// First derivative operator on a nonuniform finite-difference mesh.
pub struct FirstDerivativeOp {
  priv mut base_ : TripleBandLinearOp
}

///|
pub fn FirstDerivativeOp::new(
  direction : Int32,
  mesher : &FdmMesher,
) -> FirstDerivativeOp raise @base.QlError {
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
    if coordinate == 0 {
      base.base().set_lower(i, 0.0)
      let coefficient = 1.0 / hp
      base.base().set_diag(i, -coefficient)
      base.base().set_upper(i, coefficient)
    } else if coordinate == dimensions[direction] - 1 {
      let coefficient = 1.0 / hm
      base.base().set_lower(i, -coefficient)
      base.base().set_diag(i, coefficient)
      base.base().set_upper(i, 0.0)
    } else {
      base.base().set_lower(i, -hp / zetam1)
      base.base().set_diag(i, (hp - hm) / zeta0)
      base.base().set_upper(i, hm / zetap1)
    }
    iter.next()
  }
  { base_: base, }
}

///|
pub fn FirstDerivativeOp::apply(
  self : FirstDerivativeOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.base_.apply(values)
}

///|
pub fn FirstDerivativeOp::to_matrix(
  self : FirstDerivativeOp,
) -> @linear_algebra.SparseMatrix raise @base.QlError {
  self.base_.to_matrix()
}

///|
pub fn FirstDerivativeOp::solve_splitting(
  self : FirstDerivativeOp,
  rhs : @linear_algebra.QlArray,
  a : Double,
  b~ : Double = 1.0,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.base_.solve_splitting(rhs, a, b~)
}

///|
pub fn FirstDerivativeOp::mult(
  self : FirstDerivativeOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  self.base_.mult(values)
}

///|
pub fn FirstDerivativeOp::multR(
  self : FirstDerivativeOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp raise @base.QlError {
  self.base_.multR(values)
}

///|
pub fn FirstDerivativeOp::add(
  self : FirstDerivativeOp,
  other : TripleBandLinearOp,
) -> TripleBandLinearOp {
  self.base_.add(other)
}

///|
pub fn FirstDerivativeOp::add_diagonal(
  self : FirstDerivativeOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  self.base_.add_diagonal(values)
}

///|
pub fn FirstDerivativeOp::axpyb(
  self : FirstDerivativeOp,
  a : @linear_algebra.QlArray,
  x : TripleBandLinearOp,
  y : TripleBandLinearOp,
  b : @linear_algebra.QlArray,
) -> Unit {
  self.base_.axpyb(a, x, y, b)
}

///|
pub fn FirstDerivativeOp::swap(
  self : FirstDerivativeOp,
  other : FirstDerivativeOp,
) -> Unit {
  let base = self.base_
  self.base_ = other.base_
  other.base_ = base
}

///|
pub impl FdmLinearOp for FirstDerivativeOp with fn apply(self, values) {
  self.apply(values)
}

///|
pub impl FdmLinearOp for FirstDerivativeOp with fn to_matrix(self) {
  self.to_matrix()
}
