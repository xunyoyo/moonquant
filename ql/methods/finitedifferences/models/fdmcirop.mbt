// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmcirop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmcirop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
/// Equity-direction component of the CIR finite-difference operator.
pub struct FdmCIREquityPart {
  priv dx_map_ : @grid.TripleBandLinearOp
  priv dxx_map_ : @grid.SecondDerivativeOp
  priv map_t_ : @grid.TripleBandLinearOp
  priv mesher_ : &@grid.FdmMesher
  priv q_ts_ : &@yield.YieldTermStructure
  priv strike_ : Double
  priv sigma1_ : &@equityfx.BlackVolTermStructure
}

///|
pub fn FdmCIREquityPart::new(
  mesher : &@grid.FdmMesher,
  bs_process : &FdmBlackScholesProcess,
  strike : Double,
) -> FdmCIREquityPart raise @base.QlError {
  {
    dx_map_: @grid.FirstDerivativeOp::new(0, mesher).mult(
      @linear_algebra.QlArray::new(mesher.layout().size(), fill=1.0),
    ),
    dxx_map_: @grid.SecondDerivativeOp::new(0, mesher),
    map_t_: @grid.TripleBandLinearOp::new(0, mesher),
    mesher_: mesher,
    q_ts_: bs_process.dividend_yield().get(),
    strike_: strike,
    sigma1_: bs_process.black_volatility().get(),
  }
}

///|
pub fn FdmCIREquityPart::set_time(
  self : FdmCIREquityPart,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let q = @yield.YieldTermStructure::forward_rate_times(
    self.q_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let variance = self.sigma1_.black_forward_variance_time(t1, t2, self.strike_) /
    (t2 - t1)
  let locations = self.mesher_.locations(1)
  let drift = locations.sub_scalar(q).sub_scalar(0.5 * variance)
  let diffusion = self.dxx_map_.mult(
    @linear_algebra.QlArray::new(
      self.mesher_.layout().size(),
      fill=variance / 2.0,
    ),
  )
  self.map_t_.axpyb(drift, self.dx_map_, diffusion, locations.mul_scalar(-0.5))
}

///|
/// Returns a copy of the map exposed by const reference in QuantLib (K0033).
pub fn FdmCIREquityPart::get_map(
  self : FdmCIREquityPart,
) -> @grid.TripleBandLinearOp {
  self.map_t_.copy()
}

///|
/// CIR short-rate component of the operator.
pub struct FdmCIRRatesPart {
  priv dy_map_ : @grid.TripleBandLinearOp
  priv map_t_ : @grid.TripleBandLinearOp
  priv mesher_ : &@grid.FdmMesher
}

///|
pub fn FdmCIRRatesPart::new(
  mesher : &@grid.FdmMesher,
  sigma : Double,
  kappa : Double,
  theta : Double,
) -> FdmCIRRatesPart raise @base.QlError {
  let diffusion = @grid.SecondDerivativeOp::new(1, mesher).mult(
    mesher.locations(1).scalar_mul(sigma * sigma),
  )
  let drift = @grid.FirstDerivativeOp::new(1, mesher).mult(
    mesher.locations(1).scalar_sub(theta).scalar_mul(kappa),
  )
  {
    dy_map_: diffusion.add(drift),
    map_t_: @grid.TripleBandLinearOp::new(1, mesher),
    mesher_: mesher,
  }
}

///|
pub fn FdmCIRRatesPart::set_time(
  self : FdmCIRRatesPart,
  _t1 : Double,
  _t2 : Double,
) -> Unit {
  self.map_t_.axpyb(
    @linear_algebra.QlArray::from_buffer([]),
    self.dy_map_,
    self.dy_map_,
    self.mesher_.locations(1).mul_scalar(-0.5),
  )
}

///|
/// Returns a copy of the map exposed by const reference in QuantLib (K0033).
pub fn FdmCIRRatesPart::get_map(
  self : FdmCIRRatesPart,
) -> @grid.TripleBandLinearOp {
  self.map_t_.copy()
}

///|
/// Mixed equity and short-rate component of the operator.
pub struct FdmCIRMixedPart {
  priv dy_map_ : @grid.NinePointLinearOp
  priv map_t_ : @grid.NinePointLinearOp
  priv mesher_ : &@grid.FdmMesher
  priv sigma1_ : &@equityfx.BlackVolTermStructure
  priv strike_ : Double
}

///|
pub fn FdmCIRMixedPart::new(
  mesher : &@grid.FdmMesher,
  cir_process : @process_core.CoxIngersollRossProcess,
  bs_process : &FdmBlackScholesProcess,
  rho : Double,
  strike : Double,
) -> FdmCIRMixedPart raise @base.QlError {
  {
    dy_map_: @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher).mult(
      @linear_algebra.QlArray::new(
        mesher.layout().size(),
        fill=2.0 * rho * cir_process.volatility(),
      ),
    ),
    map_t_: @grid.NinePointLinearOp::new(0, 1, mesher),
    mesher_: mesher,
    sigma1_: bs_process.black_volatility().get(),
    strike_: strike,
  }
}

///|
pub fn FdmCIRMixedPart::set_time(
  self : FdmCIRMixedPart,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let variance = self.sigma1_.black_forward_variance_time(t1, t2, self.strike_) /
    (t2 - t1)
  let volatility = variance.sqrt()
  let scaled_map = self.dy_map_.mult(
    @linear_algebra.QlArray::new(self.mesher_.layout().size(), fill=volatility),
  )
  self.map_t_.swap(scaled_map)
}

///|
/// Returns a copy of the map exposed by const reference in QuantLib (K0033).
pub fn FdmCIRMixedPart::get_map(
  self : FdmCIRMixedPart,
) -> @grid.NinePointLinearOp {
  self.map_t_.copy()
}

///|
/// Two-factor CIR finite-difference operator.
pub struct FdmCIROp {
  priv dx_map_ : FdmCIREquityPart
  priv dy_map_ : FdmCIRRatesPart
  priv dz_map_ : FdmCIRMixedPart
}

///|
pub fn FdmCIROp::new(
  mesher : &@grid.FdmMesher,
  cir_process : @process_core.CoxIngersollRossProcess,
  bs_process : &FdmBlackScholesProcess,
  rho : Double,
  strike : Double,
) -> FdmCIROp raise @base.QlError {
  {
    dx_map_: FdmCIREquityPart::new(mesher, bs_process, strike),
    dy_map_: FdmCIRRatesPart::new(
      mesher,
      cir_process.volatility(),
      cir_process.speed(),
      cir_process.level(),
    ),
    dz_map_: FdmCIRMixedPart::new(mesher, cir_process, bs_process, rho, strike),
  }
}

///|
pub fn FdmCIROp::size(_self : FdmCIROp) -> Int32 {
  2
}

///|
pub fn FdmCIROp::set_time(
  self : FdmCIROp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  self.dx_map_.set_time(t1, t2)
  self.dy_map_.set_time(t1, t2)
  self.dz_map_.set_time(t1, t2)
}

///|
pub fn FdmCIROp::apply(
  self : FdmCIROp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let dx = self.dx_map_.map_t_.apply(values)
  let dy = self.dy_map_.map_t_.apply(values)
  let dz = self.dz_map_.map_t_.apply(values)
  dy + dx + dz
}

///|
pub fn FdmCIROp::apply_direction(
  self : FdmCIROp,
  direction : Int32,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.dx_map_.map_t_.apply(values)
  } else if direction == 1 {
    self.dy_map_.map_t_.apply(values)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmCIROp::apply_mixed(
  self : FdmCIROp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.dz_map_.map_t_.apply(values)
}

///|
pub fn FdmCIROp::solve_splitting(
  self : FdmCIROp,
  direction : Int32,
  values : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.dx_map_.map_t_.solve_splitting(values, a, b=1.0)
  } else if direction == 1 {
    self.dy_map_.map_t_.solve_splitting(values, a, b=1.0)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmCIROp::preconditioner(
  self : FdmCIROp,
  values : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(1, self.solve_splitting(0, values, dt), dt)
}

///|
pub fn FdmCIROp::to_matrix_decomp(
  self : FdmCIROp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [
    self.dx_map_.map_t_.to_matrix(),
    self.dy_map_.map_t_.to_matrix(),
    self.dz_map_.map_t_.to_matrix(),
  ]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCIROp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCIROp with fn set_time(self, t1, t2) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCIROp with fn apply_mixed(
  self,
  values,
) raise {
  self.apply_mixed(values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCIROp with fn apply_direction(
  self,
  direction,
  values,
) raise {
  self.apply_direction(direction, values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCIROp with fn solve_splitting(
  self,
  direction,
  values,
  a,
) raise {
  self.solve_splitting(direction, values, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmCIROp with fn preconditioner(
  self,
  values,
  dt,
) raise {
  self.preconditioner(values, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmCIROp with fn apply(self, values) raise {
  self.apply(values)
}

///|
pub impl @grid.FdmLinearOp for FdmCIROp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
