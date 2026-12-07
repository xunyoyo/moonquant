// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmcevop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmcevop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// CEV finite-difference operator with an absorbing boundary at zero.
pub struct FdmCEVOp {
  r_ts_ : &@yield.YieldTermStructure
  direction_ : Int32
  dxx_map_ : @grid.TripleBandLinearOp
  map_t_ : @grid.TripleBandLinearOp
}

///|
pub fn FdmCEVOp::new(
  mesher : &@grid.FdmMesher,
  r_ts : &@yield.YieldTermStructure,
  _f0 : Double,
  alpha : Double,
  beta : Double,
  direction : Int32,
) -> FdmCEVOp raise @base.QlError {
  let diffusion = mesher
    .locations(direction)
    .pow(2.0 * beta)
    .mul_scalar(0.5 * alpha * alpha)
  let dxx_map = @grid.SecondDerivativeOp::new(direction, mesher).mult(diffusion)
  {
    r_ts_: r_ts,
    direction_: direction,
    dxx_map_: dxx_map,
    map_t_: @grid.TripleBandLinearOp::new(direction, mesher),
  }
}

///|
pub fn FdmCEVOp::size(_self : FdmCEVOp) -> Int32 {
  1
}

///|
pub fn FdmCEVOp::set_time(
  self : FdmCEVOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let r = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  self.map_t_.axpyb(
    @linear_algebra.QlArray::new(0),
    self.dxx_map_,
    self.dxx_map_,
    @linear_algebra.QlArray::new(1, fill=-r),
  )
}

///|
pub fn FdmCEVOp::apply(
  self : FdmCEVOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_t_.apply(r)
}

///|
pub fn FdmCEVOp::apply_mixed(
  _self : FdmCEVOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(r.length())
}

///|
pub fn FdmCEVOp::apply_direction(
  self : FdmCEVOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction_ {
    self.map_t_.apply(r)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmCEVOp::solve_splitting(
  self : FdmCEVOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction_ {
    self.map_t_.solve_splitting(r, a)
  } else {
    r
  }
}

///|
pub fn FdmCEVOp::preconditioner(
  self : FdmCEVOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(self.direction_, r, dt)
}

///|
pub fn FdmCEVOp::to_matrix_decomp(
  self : FdmCEVOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_t_.to_matrix()]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCEVOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCEVOp with fn set_time(self, t1, t2) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCEVOp with fn apply_mixed(self, r) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCEVOp with fn apply_direction(
  self,
  direction,
  r,
) raise {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCEVOp with fn solve_splitting(
  self,
  direction,
  r,
  a,
) raise {
  self.solve_splitting(direction, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCEVOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmCEVOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmCEVOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
