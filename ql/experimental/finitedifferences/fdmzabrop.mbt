// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmzabrop.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmzabrop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
/// Protected state shared by the forward and volatility directions.
pub struct FdmZabrPartBase {
  priv volatility_values_ : @linear_algebra.QlArray
  priv forward_values_ : @linear_algebra.QlArray
  priv map_t_ : @grid.TripleBandLinearOp
}

///|
/// Copies the coefficients into the live directional operator.
pub fn FdmZabrPartBase::set_map(
  self : FdmZabrPartBase,
  map : @grid.TripleBandLinearOp,
) -> Unit {
  self.map_t_.assign(map)
}

///|
pub struct FdmZabrUnderlyingPart {
  base : FdmZabrPartBase
  mesher_ : &@grid.FdmMesher
}

///|
/// Snapshots of the protected const grid values for derived parts (K0033).
pub fn FdmZabrUnderlyingPart::volatility_values(
  self : FdmZabrUnderlyingPart,
) -> @linear_algebra.QlArray {
  self.base.volatility_values_.copy()
}

///|
pub fn FdmZabrUnderlyingPart::forward_values(
  self : FdmZabrUnderlyingPart,
) -> @linear_algebra.QlArray {
  self.base.forward_values_.copy()
}

///|
pub fn FdmZabrUnderlyingPart::new(
  mesher : &@grid.FdmMesher,
  beta : Double,
  _nu : Double,
  _rho : Double,
  _gamma : Double,
) -> FdmZabrUnderlyingPart raise @base.QlError {
  let volatility = mesher.locations(1)
  let forward = mesher.locations(0)
  let coefficient = volatility
    .mul_scalar(0.5)
    .mul_checked(volatility)
    .mul_checked(forward.pow(2.0 * beta))
  let map = @grid.SecondDerivativeOp::new(0, mesher).mult(coefficient)
  {
    base: {
      volatility_values_: volatility,
      forward_values_: forward,
      map_t_: map,
    },
    mesher_: mesher,
  }
}

///|
pub fn FdmZabrUnderlyingPart::set_time(
  _self : FdmZabrUnderlyingPart,
  _t1 : Double,
  _t2 : Double,
) -> Unit {

}

///|
/// Returns a snapshot of the directional operator (K0033).
pub fn FdmZabrUnderlyingPart::getMap(
  self : FdmZabrUnderlyingPart,
) -> @grid.TripleBandLinearOp {
  self.base.map_t_.copy()
}

///|
pub struct FdmZabrVolatilityPart {
  base : FdmZabrPartBase
  mesher_ : &@grid.FdmMesher
}

///|
/// Snapshots of the protected const grid values for derived parts (K0033).
pub fn FdmZabrVolatilityPart::volatility_values(
  self : FdmZabrVolatilityPart,
) -> @linear_algebra.QlArray {
  self.base.volatility_values_.copy()
}

///|
pub fn FdmZabrVolatilityPart::forward_values(
  self : FdmZabrVolatilityPart,
) -> @linear_algebra.QlArray {
  self.base.forward_values_.copy()
}

///|
pub fn FdmZabrVolatilityPart::new(
  mesher : &@grid.FdmMesher,
  _beta : Double,
  nu : Double,
  _rho : Double,
  gamma : Double,
) -> FdmZabrVolatilityPart raise @base.QlError {
  let volatility = mesher.locations(1)
  let forward = mesher.locations(0)
  let coefficient = volatility.pow(2.0 * gamma).mul_scalar(0.5 * nu * nu)
  let map = @grid.SecondDerivativeOp::new(1, mesher).mult(coefficient)
  {
    base: {
      volatility_values_: volatility,
      forward_values_: forward,
      map_t_: map,
    },
    mesher_: mesher,
  }
}

///|
pub fn FdmZabrVolatilityPart::set_time(
  _self : FdmZabrVolatilityPart,
  _t1 : Double,
  _t2 : Double,
) -> Unit {

}

///|
/// Returns a snapshot of the directional operator (K0033).
pub fn FdmZabrVolatilityPart::getMap(
  self : FdmZabrVolatilityPart,
) -> @grid.TripleBandLinearOp {
  self.base.map_t_.copy()
}

///|
pub struct FdmZabrOp {
  priv dxy_map_ : @grid.NinePointLinearOp
  priv dx_map_ : FdmZabrUnderlyingPart
  priv dy_map_ : FdmZabrVolatilityPart
}

///|
pub fn FdmZabrOp::new(
  mesher : &@grid.FdmMesher,
  beta : Double,
  nu : Double,
  rho : Double,
  gamma~ : Double = 1.0,
) -> FdmZabrOp raise @base.QlError {
  let volatility = mesher.locations(1)
  let forward = mesher.locations(0)
  let coefficient = volatility
    .abs()
    .pow(gamma + 1.0)
    .mul_scalar(nu * rho)
    .mul_checked(forward.pow(beta))
  let mixed_op = @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher)
  let dxy_map = mixed_op.mult(coefficient)
  let dx_map = FdmZabrUnderlyingPart::new(mesher, beta, nu, rho, gamma)
  let dy_map = FdmZabrVolatilityPart::new(mesher, beta, nu, rho, gamma)
  { dxy_map_: dxy_map, dx_map_: dx_map, dy_map_: dy_map, }
}

///|
pub fn FdmZabrOp::size(_self : FdmZabrOp) -> Int32 {
  2
}

///|
pub fn FdmZabrOp::set_time(self : FdmZabrOp, t1 : Double, t2 : Double) -> Unit {
  self.dx_map_.set_time(t1, t2)
  self.dy_map_.set_time(t1, t2)
}

///|
pub fn FdmZabrOp::apply(
  self : FdmZabrOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.dy_map_.base.map_t_
  .apply(values)
  .add_checked(self.dx_map_.base.map_t_.apply(values))
  .add_checked(self.dxy_map_.apply(values))
}

///|
pub fn FdmZabrOp::apply_direction(
  self : FdmZabrOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.dx_map_.base.map_t_.apply(values)
  } else if direction == 1 {
    self.dy_map_.base.map_t_.apply(values)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmZabrOp::apply_mixed(
  self : FdmZabrOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.dxy_map_.apply(values)
}

///|
pub fn FdmZabrOp::solve_splitting(
  self : FdmZabrOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.dx_map_.base.map_t_.solve_splitting(values, a)
  } else if direction == 1 {
    self.dy_map_.base.map_t_.solve_splitting(values, a)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmZabrOp::preconditioner(
  self : FdmZabrOp,
  values : @linear_algebra.QlArray,
  dt : Double,
  receiver~ : &@grid.FdmLinearOpComposite = self,
) -> @linear_algebra.QlArray raise @base.QlError {
  @grid.FdmLinearOpComposite::solve_splitting(receiver, 0, values, dt)
}

///|
pub fn FdmZabrOp::to_matrix_decomp(
  self : FdmZabrOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [
    self.dx_map_.base.map_t_.to_matrix(),
    self.dy_map_.base.map_t_.to_matrix(),
    self.dxy_map_.to_matrix(),
  ]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmZabrOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmZabrOp with fn set_time(self, t1, t2) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmZabrOp with fn apply_mixed(self, r) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmZabrOp with fn apply_direction(
  self,
  d,
  r,
) raise {
  self.apply_direction(d, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmZabrOp with fn solve_splitting(
  self,
  d,
  r,
  a,
) raise {
  self.solve_splitting(d, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmZabrOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmZabrOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmZabrOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
