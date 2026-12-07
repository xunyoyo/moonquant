// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlocalvolfwdop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlocalvolfwdop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Local-volatility operator for the Fokker-Planck forward equation.
pub struct FdmLocalVolFwdOp {
  mesher_ : &@grid.FdmMesher
  r_ts_ : &@yield.YieldTermStructure
  q_ts_ : &@yield.YieldTermStructure
  local_vol_ : &@equityfx.LocalVolTermStructure
  x_ : @linear_algebra.QlArray
  dx_map_ : @grid.FirstDerivativeOp
  dxx_map_ : @grid.SecondDerivativeOp
  map_t_ : @grid.TripleBandLinearOp
  direction_ : Int32
}

///|
pub fn FdmLocalVolFwdOp::new(
  mesher : &@grid.FdmMesher,
  _spot : &@quotes.Quote,
  r_ts : &@yield.YieldTermStructure,
  q_ts : &@yield.YieldTermStructure,
  local_vol : &@equityfx.LocalVolTermStructure,
  direction~ : Int32 = 0,
) -> FdmLocalVolFwdOp raise @base.QlError {
  {
    mesher_: mesher,
    r_ts_: r_ts,
    q_ts_: q_ts,
    local_vol_: local_vol,
    x_: mesher.locations(direction).exp(),
    dx_map_: @grid.FirstDerivativeOp::new(direction, mesher),
    dxx_map_: @grid.SecondDerivativeOp::new(direction, mesher),
    map_t_: @grid.TripleBandLinearOp::new(direction, mesher),
    direction_: direction,
  }
}

///|
pub fn FdmLocalVolFwdOp::size(_self : FdmLocalVolFwdOp) -> Int32 {
  1
}

///|
pub fn FdmLocalVolFwdOp::set_time(
  self : FdmLocalVolFwdOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let r = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::forward_rate_times(
    self.q_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let v = @linear_algebra.QlArray::new(self.mesher_.layout().size())
  for i in 0..<v.length() {
    let vol = @equityfx.LocalVolTermStructure::local_vol_time(
      self.local_vol_,
      0.5 * (t1 + t2),
      self.x_[i],
      extrapolate=true,
    )
    v[i] = vol * vol
  }
  self.map_t_.axpyb(
    @linear_algebra.QlArray::new(1, fill=1.0),
    self.dx_map_.multR(v.mul_scalar(0.5).add_scalar(-r + q)),
    self.dxx_map_.multR(v.mul_scalar(0.5)),
    @linear_algebra.QlArray::new(1, fill=0.0),
  )
}

///|
pub fn FdmLocalVolFwdOp::apply(
  self : FdmLocalVolFwdOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_t_.apply(r)
}

///|
pub fn FdmLocalVolFwdOp::apply_direction(
  self : FdmLocalVolFwdOp,
  d : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if d == self.direction_ {
    self.map_t_.apply(r)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmLocalVolFwdOp::apply_mixed(
  _self : FdmLocalVolFwdOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(r.length())
}

///|
pub fn FdmLocalVolFwdOp::solve_splitting(
  self : FdmLocalVolFwdOp,
  d : Int32,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if d == self.direction_ {
    self.map_t_.solve_splitting(r, s)
  } else {
    r
  }
}

///|
pub fn FdmLocalVolFwdOp::preconditioner(
  self : FdmLocalVolFwdOp,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(self.direction_, r, s)
}

///|
pub fn FdmLocalVolFwdOp::to_matrix_decomp(
  self : FdmLocalVolFwdOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_t_.to_matrix()]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmLocalVolFwdOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmLocalVolFwdOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmLocalVolFwdOp with fn apply_mixed(
  self,
  r,
) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmLocalVolFwdOp with fn apply_direction(
  self,
  d,
  r,
) raise {
  self.apply_direction(d, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmLocalVolFwdOp with fn solve_splitting(
  self,
  d,
  r,
  s,
) raise {
  self.solve_splitting(d, r, s)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmLocalVolFwdOp with fn preconditioner(
  self,
  r,
  s,
) raise {
  self.preconditioner(r, s)
}

///|
pub impl @grid.FdmLinearOp for FdmLocalVolFwdOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmLocalVolFwdOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
