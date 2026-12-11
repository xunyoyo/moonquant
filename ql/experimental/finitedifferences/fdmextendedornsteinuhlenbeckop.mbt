// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmextendedornsteinuhlenbeckop.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmextendedornsteinuhlenbeckop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference operator for an Ornstein-Uhlenbeck process with a time-dependent mean.
pub struct FdmExtendedOrnsteinUhlenbeckOp {
  priv mesher : &@grid.FdmMesher
  priv process : @experimental_processes.ExtendedOrnsteinUhlenbeckProcess
  priv r_ts : &@yield.YieldTermStructure
  // The boundary conditions are retained as in QuantLib and applied by the solver.
  priv _bc_set : @grid.FdmBoundaryConditionSet
  priv direction : Int32
  priv x : @linear_algebra.QlArray
  priv dx_map : @grid.TripleBandLinearOp
  priv dxx_map : @grid.TripleBandLinearOp
  priv map_x : @grid.TripleBandLinearOp
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::new(
  mesher : &@grid.FdmMesher,
  process : @experimental_processes.ExtendedOrnsteinUhlenbeckProcess,
  r_ts : &@yield.YieldTermStructure,
  bc_set : @grid.FdmBoundaryConditionSet,
  direction~ : Int32 = 0,
) -> FdmExtendedOrnsteinUhlenbeckOp raise @base.QlError {
  let layout = mesher.layout()
  @base.ql_require(
    direction >= 0 && direction < layout.dim().length(),
    "derivative direction out of range",
  )
  let x = mesher.locations(direction).copy()
  let dx_map = @grid.FirstDerivativeOp::new(direction, mesher).mult(
    @linear_algebra.QlArray::new(layout.size(), fill=1.0),
  )
  let variance = @math.squared(process.volatility())
  let dxx_map = @grid.SecondDerivativeOp::new(direction, mesher).mult(
    @linear_algebra.QlArray::new(layout.size(), fill=0.5 * variance),
  )
  {
    mesher,
    process,
    r_ts,
    _bc_set: bc_set.copy(),
    direction,
    x,
    dx_map,
    dxx_map,
    map_x: @grid.TripleBandLinearOp::new(direction, mesher),
  }
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::size(
  self : FdmExtendedOrnsteinUhlenbeckOp,
) -> Int32 {
  self.mesher.layout().dim().length()
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::set_time(
  self : FdmExtendedOrnsteinUhlenbeckOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let rate = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let drift = @linear_algebra.QlArray::new(self.mesher.layout().size())
  let midpoint = 0.5 * (t1 + t2)
  for i in 0..<drift.length() {
    drift[i] = @processes.StochasticProcess1D::drift(
      self.process,
      midpoint,
      self.x[i],
    )
  }
  self.map_x.axpyb(
    drift,
    self.dx_map,
    self.dxx_map,
    @linear_algebra.QlArray::new(1, fill=-rate),
  )
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::apply(
  self : FdmExtendedOrnsteinUhlenbeckOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_x.apply(r)
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::apply_mixed(
  _self : FdmExtendedOrnsteinUhlenbeckOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(r.length())
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::apply_direction(
  self : FdmExtendedOrnsteinUhlenbeckOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction {
    self.map_x.apply(r)
  } else {
    self.apply_mixed(r)
  }
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::solve_splitting(
  self : FdmExtendedOrnsteinUhlenbeckOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction {
    self.map_x.solve_splitting(r, a, b=1.0)
  } else {
    r.copy()
  }
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::preconditioner(
  self : FdmExtendedOrnsteinUhlenbeckOp,
  r : @linear_algebra.QlArray,
  dt : Double,
  receiver~ : &@grid.FdmLinearOpComposite = self,
) -> @linear_algebra.QlArray raise @base.QlError {
  @grid.FdmLinearOpComposite::solve_splitting(receiver, self.direction, r, dt)
}

///|
pub fn FdmExtendedOrnsteinUhlenbeckOp::to_matrix_decomp(
  self : FdmExtendedOrnsteinUhlenbeckOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_x.to_matrix()]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtendedOrnsteinUhlenbeckOp with fn size(
  self,
) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtendedOrnsteinUhlenbeckOp with fn set_time(
  self,
  t1,
  t2,
) {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtendedOrnsteinUhlenbeckOp with fn apply_mixed(
  self,
  r,
) {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtendedOrnsteinUhlenbeckOp with fn apply_direction(
  self,
  direction,
  r,
) {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtendedOrnsteinUhlenbeckOp with fn solve_splitting(
  self,
  direction,
  r,
  a,
) {
  self.solve_splitting(direction, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtendedOrnsteinUhlenbeckOp with fn preconditioner(
  self,
  r,
  dt,
) {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmExtendedOrnsteinUhlenbeckOp with fn apply(
  self,
  r,
) {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmExtendedOrnsteinUhlenbeckOp with fn to_matrix_decomp(
  self,
) {
  self.to_matrix_decomp()
}
