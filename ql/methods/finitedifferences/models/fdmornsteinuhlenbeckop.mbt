// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmornsteinuhlenbeckop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmornsteinuhlenbeckop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
/// Ornstein-Uhlenbeck finite-difference operator.
pub struct FdmOrnsteinUhlenbeckOp {
  process_ : @process_core.OrnsteinUhlenbeckProcess
  r_ts_ : &@yield.YieldTermStructure
  direction_ : Int32
  m_ : @grid.TripleBandLinearOp
  map_x_ : @grid.TripleBandLinearOp
}

///|
pub fn FdmOrnsteinUhlenbeckOp::new(
  mesher : &@grid.FdmMesher,
  process : @process_core.OrnsteinUhlenbeckProcess,
  r_ts : &@yield.YieldTermStructure,
  direction~ : Int32 = 0,
) -> FdmOrnsteinUhlenbeckOp raise @base.QlError {
  let x = mesher.locations(direction)
  let drift = @linear_algebra.QlArray::new(mesher.layout().size())
  for i in 0..<drift.length() {
    drift[i] = @processes.StochasticProcess1D::drift(process, 0.0, x[i])
  }
  let second = @grid.SecondDerivativeOp::new(direction, mesher)
  let diffusion = second.mult(
    @linear_algebra.QlArray::new(
      mesher.layout().size(),
      fill=0.5 * process.volatility() * process.volatility(),
    ),
  )
  let m = @grid.TripleBandLinearOp::new(direction, mesher)
  m.axpyb(
    drift,
    @grid.FirstDerivativeOp::new(direction, mesher).mult(
      @linear_algebra.QlArray::new(mesher.layout().size(), fill=1.0),
    ),
    diffusion,
    @linear_algebra.QlArray::new(0),
  )
  {
    process_: process,
    r_ts_: r_ts,
    direction_: direction,
    m_: m,
    map_x_: @grid.TripleBandLinearOp::new(direction, mesher),
  }
}

///|
pub fn FdmOrnsteinUhlenbeckOp::size(self : FdmOrnsteinUhlenbeckOp) -> Int32 {
  self.m_.base().mesher().layout().dim().length()
}

///|
pub fn FdmOrnsteinUhlenbeckOp::set_time(
  self : FdmOrnsteinUhlenbeckOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let r = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  self.map_x_.axpyb(
    @linear_algebra.QlArray::new(0),
    self.m_,
    self.m_,
    @linear_algebra.QlArray::new(1, fill=-r),
  )
}

///|
pub fn FdmOrnsteinUhlenbeckOp::apply(
  self : FdmOrnsteinUhlenbeckOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_x_.apply(r)
}

///|
pub fn FdmOrnsteinUhlenbeckOp::apply_mixed(
  _self : FdmOrnsteinUhlenbeckOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(r.length())
}

///|
pub fn FdmOrnsteinUhlenbeckOp::apply_direction(
  self : FdmOrnsteinUhlenbeckOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction_ {
    self.map_x_.apply(r)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmOrnsteinUhlenbeckOp::solve_splitting(
  self : FdmOrnsteinUhlenbeckOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction_ {
    self.map_x_.solve_splitting(r, a)
  } else {
    r
  }
}

///|
pub fn FdmOrnsteinUhlenbeckOp::preconditioner(
  self : FdmOrnsteinUhlenbeckOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(self.direction_, r, dt)
}

///|
pub fn FdmOrnsteinUhlenbeckOp::to_matrix_decomp(
  self : FdmOrnsteinUhlenbeckOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_x_.to_matrix()]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmOrnsteinUhlenbeckOp with fn size(
  self,
) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmOrnsteinUhlenbeckOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmOrnsteinUhlenbeckOp with fn apply_mixed(
  self,
  r,
) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmOrnsteinUhlenbeckOp with fn apply_direction(
  self,
  d,
  r,
) raise {
  self.apply_direction(d, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmOrnsteinUhlenbeckOp with fn solve_splitting(
  self,
  d,
  r,
  a,
) raise {
  self.solve_splitting(d, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmOrnsteinUhlenbeckOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmOrnsteinUhlenbeckOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmOrnsteinUhlenbeckOp with fn to_matrix_decomp(
  self,
) raise {
  self.to_matrix_decomp()
}
