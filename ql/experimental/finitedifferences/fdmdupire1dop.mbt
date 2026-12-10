// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmdupire1dop.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmdupire1dop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub struct FdmDupire1dOp {
  priv map_t_ : @grid.TripleBandLinearOp
}

///|
pub fn FdmDupire1dOp::new(
  mesher : &@grid.FdmMesher,
  local_volatility : @linear_algebra.QlArray,
) -> FdmDupire1dOp raise @base.QlError {
  let scaled_variance = local_volatility
    .mul_scalar(0.5)
    .mul_checked(local_volatility)
  let map = @grid.SecondDerivativeOp::new(0, mesher).mult(scaled_variance)
  { map_t_: map, }
}

///|
pub fn FdmDupire1dOp::size(_self : FdmDupire1dOp) -> Int32 {
  1
}

///|
pub fn FdmDupire1dOp::set_time(
  _self : FdmDupire1dOp,
  _t1 : Double,
  _t2 : Double,
) -> Unit {

}

///|
pub fn FdmDupire1dOp::apply(
  self : FdmDupire1dOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_t_.apply(values)
}

///|
pub fn FdmDupire1dOp::apply_direction(
  self : FdmDupire1dOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.map_t_.apply(values)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmDupire1dOp::apply_mixed(
  _self : FdmDupire1dOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray {
  values.copy()
}

///|
pub fn FdmDupire1dOp::solve_splitting(
  self : FdmDupire1dOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.map_t_.solve_splitting(values, a, b=1.0)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmDupire1dOp::preconditioner(
  self : FdmDupire1dOp,
  values : @linear_algebra.QlArray,
  dt : Double,
  receiver~ : &@grid.FdmLinearOpComposite = self,
) -> @linear_algebra.QlArray raise @base.QlError {
  @grid.FdmLinearOpComposite::solve_splitting(receiver, 0, values, dt)
}

///|
pub fn FdmDupire1dOp::to_matrix_decomp(
  self : FdmDupire1dOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_t_.to_matrix()]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmDupire1dOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmDupire1dOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmDupire1dOp with fn apply_mixed(
  self,
  r,
) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmDupire1dOp with fn apply_direction(
  self,
  d,
  r,
) raise {
  self.apply_direction(d, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmDupire1dOp with fn solve_splitting(
  self,
  d,
  r,
  a,
) raise {
  self.solve_splitting(d, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmDupire1dOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmDupire1dOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmDupire1dOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
