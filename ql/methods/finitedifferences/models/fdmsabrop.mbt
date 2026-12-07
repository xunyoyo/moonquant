// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmsabrop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmsabrop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// Two-factor SABR operator with an absorbing boundary at forward zero.
pub struct FdmSabrOp {
  r_ts_ : &@yield.YieldTermStructure
  dff_map_ : @grid.TripleBandLinearOp
  dx_map_ : @grid.TripleBandLinearOp
  dxx_map_ : @grid.TripleBandLinearOp
  correlation_map_ : @grid.NinePointLinearOp
  map_f_ : @grid.TripleBandLinearOp
  map_a_ : @grid.TripleBandLinearOp
}

///|
pub fn FdmSabrOp::new(
  mesher : &@grid.FdmMesher,
  r_ts : &@yield.YieldTermStructure,
  _f0 : Double,
  _alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
) -> FdmSabrOp raise @base.QlError {
  let forward = mesher.locations(0)
  let log_alpha = mesher.locations(1)
  let dff_scale = log_alpha
    .mul_scalar(2.0)
    .exp()
    .mul_checked(forward.pow(2.0 * beta))
  let dff_map = @grid.SecondDerivativeOp::new(0, mesher).mult(
    dff_scale.mul_scalar(0.5),
  )
  let dx_map = @grid.FirstDerivativeOp::new(1, mesher).mult(
    @linear_algebra.QlArray::new(mesher.layout().size(), fill=-0.5 * nu * nu),
  )
  let dxx_map = @grid.SecondDerivativeOp::new(1, mesher).mult(
    @linear_algebra.QlArray::new(mesher.layout().size(), fill=0.5 * nu * nu),
  )
  let correlation_scale = log_alpha
    .exp()
    .mul_checked(forward.pow(beta))
    .mul_scalar(rho * nu)
  let correlation_map = @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher).mult(
    correlation_scale,
  )
  {
    r_ts_: r_ts,
    dff_map_: dff_map,
    dx_map_: dx_map,
    dxx_map_: dxx_map,
    correlation_map_: correlation_map,
    map_f_: @grid.TripleBandLinearOp::new(0, mesher),
    map_a_: @grid.TripleBandLinearOp::new(1, mesher),
  }
}

///|
pub fn FdmSabrOp::size(_self : FdmSabrOp) -> Int32 {
  2
}

///|
pub fn FdmSabrOp::set_time(
  self : FdmSabrOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let r = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  self.map_f_.axpyb(
    @linear_algebra.QlArray::new(0),
    self.dff_map_,
    self.dff_map_,
    @linear_algebra.QlArray::new(1, fill=-0.5 * r),
  )
  self.map_a_.axpyb(
    @linear_algebra.QlArray::new(1, fill=1.0),
    self.dx_map_,
    self.dxx_map_,
    @linear_algebra.QlArray::new(1, fill=-0.5 * r),
  )
}

///|
pub fn FdmSabrOp::apply(
  self : FdmSabrOp,
  u : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_f_.apply(u) + self.map_a_.apply(u) + self.correlation_map_.apply(u)
}

///|
pub fn FdmSabrOp::apply_mixed(
  self : FdmSabrOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.correlation_map_.apply(r)
}

///|
pub fn FdmSabrOp::apply_direction(
  self : FdmSabrOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.map_f_.apply(r)
  } else if direction == 1 {
    self.map_a_.apply(r)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmSabrOp::solve_splitting(
  self : FdmSabrOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.map_f_.solve_splitting(r, a)
  } else if direction == 1 {
    self.map_a_.solve_splitting(r, a)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmSabrOp::preconditioner(
  self : FdmSabrOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(1, self.solve_splitting(0, r, dt), dt)
}

///|
pub fn FdmSabrOp::to_matrix_decomp(
  self : FdmSabrOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [
    self.map_a_.to_matrix(),
    self.map_f_.to_matrix(),
    self.correlation_map_.to_matrix(),
  ]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSabrOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSabrOp with fn set_time(self, t1, t2) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSabrOp with fn apply_mixed(self, r) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSabrOp with fn apply_direction(
  self,
  d,
  r,
) raise {
  self.apply_direction(d, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSabrOp with fn solve_splitting(
  self,
  d,
  r,
  a,
) raise {
  self.solve_splitting(d, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSabrOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmSabrOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmSabrOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
