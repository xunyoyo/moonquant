// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/secondordermixedderivativeop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/secondordermixedderivativeop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Nonuniform-grid second-order mixed derivative stencil.
pub struct SecondOrderMixedDerivativeOp {
  priv base_ : NinePointLinearOp
}

///|
pub fn SecondOrderMixedDerivativeOp::new(
  d0 : Int32,
  d1 : Int32,
  mesher : &FdmMesher,
) -> SecondOrderMixedDerivativeOp raise @base.QlError {
  // Correct a?? coefficient slot mapping to match NinePointLinearOp, per D0209.
  let base = NinePointLinearOp::new(d0, d1, mesher)
  let dimensions = mesher.layout().dim()
  let iter = mesher.layout().begin()
  let end = mesher.layout().end()
  while iter != end {
    let i = iter.index()
    let hm_d0 = mesher.dminus(iter, d0)
    let hp_d0 = mesher.dplus(iter, d0)
    let hm_d1 = mesher.dminus(iter, d1)
    let hp_d1 = mesher.dplus(iter, d1)

    let zetam1 = hm_d0 * (hm_d0 + hp_d0)
    let zeta0 = hm_d0 * hp_d0
    let zetap1 = hp_d0 * (hm_d0 + hp_d0)
    let phim1 = hm_d1 * (hm_d1 + hp_d1)
    let phi0 = hm_d1 * hp_d1
    let phip1 = hp_d1 * (hm_d1 + hp_d1)

    let coordinates = iter.coordinates()
    let c0 = coordinates[d0]
    let c1 = coordinates[d1]
    if c0 == 0 && c1 == 0 {
      base.set_coefficient(0, i, 0.0)
      base.set_coefficient(3, i, 0.0)
      base.set_coefficient(6, i, 0.0)
      base.set_coefficient(1, i, 0.0)
      base.set_coefficient(2, i, 0.0)
      base.set_coefficient(4, i, 1.0 / (hp_d0 * hp_d1))
      base.set_coefficient(8, i, 1.0 / (hp_d0 * hp_d1))
      base.set_coefficient(7, i, -1.0 / (hp_d0 * hp_d1))
      base.set_coefficient(5, i, -1.0 / (hp_d0 * hp_d1))
    } else if c0 == dimensions[d0] - 1 && c1 == 0 {
      base.set_coefficient(8, i, 0.0)
      base.set_coefficient(7, i, 0.0)
      base.set_coefficient(6, i, 0.0)
      base.set_coefficient(3, i, 0.0)
      base.set_coefficient(0, i, 0.0)
      base.set_coefficient(1, i, 1.0 / (hm_d0 * hp_d1))
      base.set_coefficient(5, i, 1.0 / (hm_d0 * hp_d1))
      base.set_coefficient(4, i, -1.0 / (hm_d0 * hp_d1))
      base.set_coefficient(2, i, -1.0 / (hm_d0 * hp_d1))
    } else if c0 == 0 && c1 == dimensions[d1] - 1 {
      base.set_coefficient(0, i, 0.0)
      base.set_coefficient(3, i, 0.0)
      base.set_coefficient(6, i, 0.0)
      base.set_coefficient(7, i, 0.0)
      base.set_coefficient(8, i, 0.0)
      base.set_coefficient(3, i, 1.0 / (hp_d0 * hm_d1))
      base.set_coefficient(7, i, 1.0 / (hp_d0 * hm_d1))
      base.set_coefficient(6, i, -1.0 / (hp_d0 * hm_d1))
      base.set_coefficient(4, i, -1.0 / (hp_d0 * hm_d1))
    } else if c0 == dimensions[d0] - 1 && c1 == dimensions[d1] - 1 {
      base.set_coefficient(6, i, 0.0)
      base.set_coefficient(7, i, 0.0)
      base.set_coefficient(8, i, 0.0)
      base.set_coefficient(7, i, 0.0)
      base.set_coefficient(6, i, 0.0)
      base.set_coefficient(0, i, 1.0 / (hm_d0 * hm_d1))
      base.set_coefficient(4, i, 1.0 / (hm_d0 * hm_d1))
      base.set_coefficient(3, i, -1.0 / (hm_d0 * hm_d1))
      base.set_coefficient(1, i, -1.0 / (hm_d0 * hm_d1))
    } else if c0 == 0 {
      base.set_coefficient(0, i, 0.0)
      base.set_coefficient(3, i, 0.0)
      base.set_coefficient(6, i, 0.0)
      base.set_coefficient(3, i, hp_d1 / (hp_d0 * phim1))
      base.set_coefficient(6, i, -hp_d1 / (hp_d0 * phim1))
      base.set_coefficient(7, i, (hp_d1 - hm_d1) / (hp_d0 * phi0))
      base.set_coefficient(4, i, -(hp_d1 - hm_d1) / (hp_d0 * phi0))
      base.set_coefficient(8, i, hm_d1 / (hp_d0 * phip1))
      base.set_coefficient(5, i, -hm_d1 / (hp_d0 * phip1))
    } else if c0 == dimensions[d0] - 1 {
      base.set_coefficient(2, i, 0.0)
      base.set_coefficient(5, i, 0.0)
      base.set_coefficient(8, i, 0.0)
      base.set_coefficient(0, i, hp_d1 / (hm_d0 * phim1))
      base.set_coefficient(3, i, -hp_d1 / (hm_d0 * phim1))
      base.set_coefficient(4, i, (hp_d1 - hm_d1) / (hm_d0 * phi0))
      base.set_coefficient(1, i, -(hp_d1 - hm_d1) / (hm_d0 * phi0))
      base.set_coefficient(5, i, hm_d1 / (hm_d0 * phip1))
      base.set_coefficient(2, i, -hm_d1 / (hm_d0 * phip1))
    } else if c1 == 0 {
      base.set_coefficient(0, i, 0.0)
      base.set_coefficient(3, i, 0.0)
      base.set_coefficient(6, i, 0.0)
      base.set_coefficient(1, i, hp_d0 / (zetam1 * hp_d1))
      base.set_coefficient(2, i, -hp_d0 / (zetam1 * hp_d1))
      base.set_coefficient(5, i, (hp_d0 - hm_d0) / (zeta0 * hp_d1))
      base.set_coefficient(4, i, -(hp_d0 - hm_d0) / (zeta0 * hp_d1))
      base.set_coefficient(8, i, hm_d0 / (zetap1 * hp_d1))
      base.set_coefficient(7, i, -hm_d0 / (zetap1 * hp_d1))
    } else if c1 == dimensions[d1] - 1 {
      base.set_coefficient(8, i, 0.0)
      base.set_coefficient(5, i, 0.0)
      base.set_coefficient(2, i, 0.0)
      base.set_coefficient(0, i, hp_d0 / (zetam1 * hm_d1))
      base.set_coefficient(1, i, -hp_d0 / (zetam1 * hm_d1))
      base.set_coefficient(4, i, (hp_d0 - hm_d0) / (zeta0 * hm_d1))
      base.set_coefficient(3, i, -(hp_d0 - hm_d0) / (zeta0 * hm_d1))
      base.set_coefficient(7, i, hm_d0 / (zetap1 * hm_d1))
      base.set_coefficient(6, i, -hm_d0 / (zetap1 * hm_d1))
    } else {
      base.set_coefficient(0, i, hp_d0 * hp_d1 / (zetam1 * phim1))
      base.set_coefficient(3, i, -(hp_d0 - hm_d0) * hp_d1 / (zeta0 * phim1))
      base.set_coefficient(6, i, -hm_d0 * hp_d1 / (zetap1 * phim1))
      base.set_coefficient(1, i, -hp_d0 * (hp_d1 - hm_d1) / (zetam1 * phi0))
      base.set_coefficient(
        4,
        i,
        (hp_d0 - hm_d0) * (hp_d1 - hm_d1) / (zeta0 * phi0),
      )
      base.set_coefficient(7, i, hm_d0 * (hp_d1 - hm_d1) / (zetap1 * phi0))
      base.set_coefficient(2, i, -hp_d0 * hm_d1 / (zetam1 * phip1))
      base.set_coefficient(5, i, hm_d1 * (hp_d0 - hm_d0) / (zeta0 * phip1))
      base.set_coefficient(8, i, hm_d0 * hm_d1 / (zetap1 * phip1))
    }
    iter.next()
  }
  { base_: base, }
}

///|
pub fn SecondOrderMixedDerivativeOp::apply(
  self : SecondOrderMixedDerivativeOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.base_.apply(values)
}

///|
pub fn SecondOrderMixedDerivativeOp::mult(
  self : SecondOrderMixedDerivativeOp,
  values : @linear_algebra.QlArray,
) -> NinePointLinearOp raise @base.QlError {
  self.base_.mult(values)
}

///|
pub fn SecondOrderMixedDerivativeOp::to_matrix(
  self : SecondOrderMixedDerivativeOp,
) -> @linear_algebra.SparseMatrix raise @base.QlError {
  self.base_.to_matrix()
}

///|
pub fn SecondOrderMixedDerivativeOp::copy(
  self : SecondOrderMixedDerivativeOp,
) -> SecondOrderMixedDerivativeOp {
  { base_: self.base_.copy(), }
}

///|
pub fn SecondOrderMixedDerivativeOp::assign(
  self : SecondOrderMixedDerivativeOp,
  other : SecondOrderMixedDerivativeOp,
) -> Unit {
  self.base_.assign(other.base_)
}

///|
pub fn SecondOrderMixedDerivativeOp::swap(
  self : SecondOrderMixedDerivativeOp,
  other : SecondOrderMixedDerivativeOp,
) -> Unit {
  self.base_.swap(other.base_)
}

///|
pub impl FdmLinearOp for SecondOrderMixedDerivativeOp with fn apply(
  self,
  values,
) {
  self.apply(values)
}

///|
pub impl FdmLinearOp for SecondOrderMixedDerivativeOp with fn to_matrix(self) {
  self.to_matrix()
}
