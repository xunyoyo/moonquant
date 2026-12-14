// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhestonhullwhiteop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhestonhullwhiteop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2011 Klaus Spanderen

///|
/// Equity-direction component of the Heston-Hull-White finite-difference operator.
pub struct FdmHestonHullWhiteEquityPart {
  priv x_ : @linear_algebra.QlArray
  priv variance_values_ : @linear_algebra.QlArray
  priv dx_map_ : @grid.TripleBandLinearOp
  priv dxx_map_ : @grid.TripleBandLinearOp
  priv map_t_ : @grid.TripleBandLinearOp
  priv hw_model_ : @onefactormodels.HullWhite
  priv q_ts_ : &@yield.YieldTermStructure
}

///|
pub fn FdmHestonHullWhiteEquityPart::new(
  mesher : &@grid.FdmMesher,
  hw_model : @onefactormodels.HullWhite,
  q_ts : &@yield.YieldTermStructure,
) -> FdmHestonHullWhiteEquityPart raise @base.QlError {
  let dimensions = mesher.layout().dim()
  @base.ql_require(
    dimensions.length() >= 3,
    "derivative direction out of range",
  )
  let x = mesher.locations(2).copy()
  let half_variance = mesher.locations(1).mul_scalar(0.5)
  let variance_values = half_variance.copy()
  let iter = mesher.layout().begin()
  let end = mesher.layout().end()
  while iter != end {
    let coordinates = iter.coordinates()
    if coordinates[0] == 0 || coordinates[0] == dimensions[0] - 1 {
      variance_values[iter.index()] = 0.0
    }
    iter.next()
  }
  {
    x_: x,
    variance_values_: variance_values,
    dx_map_: @grid.FirstDerivativeOp::new(0, mesher).mult(
      @linear_algebra.QlArray::new(mesher.layout().size(), fill=1.0),
    ),
    dxx_map_: @grid.SecondDerivativeOp::new(0, mesher).mult(half_variance),
    map_t_: @grid.TripleBandLinearOp::new(0, mesher),
    hw_model_: hw_model,
    q_ts_: q_ts,
  }
}

///|
pub fn FdmHestonHullWhiteEquityPart::set_time(
  self : FdmHestonHullWhiteEquityPart,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let dynamics = @base.ql_wrap(() => {
    @shortrate.OneFactorModel::dynamics(self.hw_model_)
  })
  let phi = 0.5 *
    (
      @base.ql_wrap(() => dynamics.short_rate(t1, 0.0)) +
      @base.ql_wrap(() => dynamics.short_rate(t2, 0.0))
    )
  let q = @yield.YieldTermStructure::forward_rate_times(
    self.q_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  self.map_t_.axpyb(
    self.x_.add_scalar(phi).sub_checked(self.variance_values_).sub_scalar(q),
    self.dx_map_,
    self.dxx_map_,
    @linear_algebra.QlArray::new(0),
  )
}

///|
/// Returns a snapshot of QuantLib's const map reference (K0033).
pub fn FdmHestonHullWhiteEquityPart::get_map(
  self : FdmHestonHullWhiteEquityPart,
) -> @grid.TripleBandLinearOp {
  self.map_t_.copy()
}

///|
pub struct FdmHestonHullWhiteOp {
  priv heston_corr_map_ : @grid.NinePointLinearOp
  priv equity_ir_corr_map_ : @grid.NinePointLinearOp
  priv dy_map_ : @grid.TripleBandLinearOp
  priv dx_map_ : FdmHestonHullWhiteEquityPart
  priv hull_white_op_ : FdmHullWhiteOp
}

///|
pub fn FdmHestonHullWhiteOp::new(
  mesher : &@grid.FdmMesher,
  heston_process : @heston.HestonProcess,
  hw_process : @rates.HullWhiteProcess,
  equity_short_rate_correlation : Double,
) -> FdmHestonHullWhiteOp raise @base.QlError {
  let kappa = heston_process.kappa()
  let theta = heston_process.theta()
  let sigma = heston_process.sigma()
  let rho = heston_process.rho()
  let model = @base.ql_wrap(() => {
    @onefactormodels.HullWhite::new(
      heston_process.risk_free_rate(),
      a=hw_process.a(),
      sigma=hw_process.sigma(),
    )
  })
  @base.ql_require(
    mesher.layout().dim().length() >= 3,
    "derivative direction out of range",
  )
  let variance = mesher.locations(1)
  let result = {
    heston_corr_map_: @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher).mult(
      variance.mul_scalar(rho * sigma),
    ),
    equity_ir_corr_map_: @grid.SecondOrderMixedDerivativeOp::new(0, 2, mesher).mult(
      variance
      .sqrt()
      .mul_scalar(hw_process.sigma())
      .mul_scalar(equity_short_rate_correlation),
    ),
    dy_map_: @grid.SecondDerivativeOp::new(1, mesher)
    .mult(variance.mul_scalar(0.5 * sigma * sigma))
    .add(
      @grid.FirstDerivativeOp::new(1, mesher).mult(
        variance.scalar_sub(theta).mul_scalar(kappa),
      ),
    ),
    dx_map_: FdmHestonHullWhiteEquityPart::new(
      mesher,
      model,
      heston_process.dividend_yield().get(),
    ),
    hull_white_op_: @base.ql_wrap(() => FdmHullWhiteOp::new(mesher, model, 2)),
  }
  @base.ql_require(
    equity_short_rate_correlation * equity_short_rate_correlation + rho * rho <=
    1.0,
    "correlation matrix has negative eigenvalues",
  )
  result
}

///|
pub fn FdmHestonHullWhiteOp::size(_self : FdmHestonHullWhiteOp) -> Int32 {
  3
}

///|
pub fn FdmHestonHullWhiteOp::set_time(
  self : FdmHestonHullWhiteOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  self.dx_map_.set_time(t1, t2)
  self.hull_white_op_.set_time(t1, t2)
}

///|
pub fn FdmHestonHullWhiteOp::apply(
  self : FdmHestonHullWhiteOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.dy_map_.apply(values) +
  self.dx_map_.map_t_.apply(values) +
  self.hull_white_op_.apply(values) +
  self.heston_corr_map_.apply(values) +
  self.equity_ir_corr_map_.apply(values)
}

///|
pub fn FdmHestonHullWhiteOp::apply_mixed(
  self : FdmHestonHullWhiteOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.heston_corr_map_.apply(values) + self.equity_ir_corr_map_.apply(values)
}

///|
pub fn FdmHestonHullWhiteOp::apply_direction(
  self : FdmHestonHullWhiteOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  match direction {
    0 => self.dx_map_.map_t_.apply(values)
    1 => self.dy_map_.apply(values)
    2 => self.hull_white_op_.apply(values)
    _ => @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmHestonHullWhiteOp::solve_splitting(
  self : FdmHestonHullWhiteOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  match direction {
    0 => self.dx_map_.map_t_.solve_splitting(values, s, b=1.0)
    1 => self.dy_map_.solve_splitting(values, s, b=1.0)
    2 => self.hull_white_op_.solve_splitting(2, values, s)
    _ => @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmHestonHullWhiteOp::preconditioner(
  self : FdmHestonHullWhiteOp,
  values : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(0, values, dt)
}

///|
pub fn FdmHestonHullWhiteOp::to_matrix_decomp(
  self : FdmHestonHullWhiteOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  let x = self.dx_map_.map_t_.to_matrix()
  let y = self.dy_map_.to_matrix()
  let rate = self.hull_white_op_.to_matrix_decomp()[0]
  let mixed = self.heston_corr_map_.to_matrix()
  let equity_ir_corr = self.equity_ir_corr_map_.to_matrix()
  for (row, column), value in equity_ir_corr.values {
    let previous = mixed.values.get((row, column)).unwrap_or(0.0)
    mixed.set(row, column, previous + value)
  }
  [x, y, rate, mixed]
}

///|
pub impl @grid.FdmLinearOp for FdmHestonHullWhiteOp with fn apply(self, values) raise {
  self.apply(values)
}

///|
pub impl @grid.FdmLinearOp for FdmHestonHullWhiteOp with fn to_matrix_decomp(
  self,
) raise {
  self.to_matrix_decomp()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonHullWhiteOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonHullWhiteOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonHullWhiteOp with fn apply_mixed(
  self,
  values,
) raise {
  self.apply_mixed(values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonHullWhiteOp with fn apply_direction(
  self,
  direction,
  values,
) raise {
  self.apply_direction(direction, values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonHullWhiteOp with fn solve_splitting(
  self,
  direction,
  values,
  s,
) raise {
  self.solve_splitting(direction, values, s)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonHullWhiteOp with fn preconditioner(
  self,
  values,
  dt,
) raise {
  self.preconditioner(values, dt)
}
