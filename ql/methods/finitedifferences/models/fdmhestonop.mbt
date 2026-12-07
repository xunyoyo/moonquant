// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhestonop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhestonop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2014, 2015 Klaus Spanderen
// Copyright (C) 2015 Johannes Göttker-Schnetmann

///|
/// Equity-direction component of the Heston finite-difference operator.
fn fdm_heston_operator_min(left : Double, right : Double) -> Double {
  if left < right {
    left
  } else {
    right
  }
}

///|
fn fdm_heston_operator_max(left : Double, right : Double) -> Double {
  if left < right {
    right
  } else {
    left
  }
}

///|
pub struct FdmHestonEquityPart {
  priv variance_values_ : @linear_algebra.QlArray
  priv volatility_values_ : @linear_algebra.QlArray
  priv mut leverage_values_ : @linear_algebra.QlArray
  priv dx_map_ : @grid.FirstDerivativeOp
  priv dxx_map_ : @grid.TripleBandLinearOp
  priv map_t_ : @grid.TripleBandLinearOp
  priv mesher_ : &@grid.FdmMesher
  priv r_ts_ : &@yield.YieldTermStructure
  priv q_ts_ : &@yield.YieldTermStructure
  priv quanto_helper_ : FdmQuantoHelper?
  priv leverage_fct_ : &@equityfx.LocalVolTermStructure?
}

///|
pub fn FdmHestonEquityPart::new(
  mesher : &@grid.FdmMesher,
  r_ts : &@yield.YieldTermStructure,
  q_ts : &@yield.YieldTermStructure,
  quanto_helper : FdmQuantoHelper?,
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
) -> FdmHestonEquityPart raise @base.QlError {
  let variance_values = mesher.locations(1).mul_scalar(0.5)
  let iter = mesher.layout().begin()
  let end = mesher.layout().end()
  let dimensions = mesher.layout().dim()
  while iter != end {
    let coordinates = iter.coordinates()
    if coordinates[0] == 0 || coordinates[0] == dimensions[0] - 1 {
      variance_values[iter.index()] = 0.0
    }
    iter.next()
  }
  {
    variance_values_: variance_values,
    volatility_values_: variance_values.mul_scalar(2.0).sqrt(),
    leverage_values_: @linear_algebra.QlArray::new(0),
    dx_map_: @grid.FirstDerivativeOp::new(0, mesher),
    dxx_map_: @grid.SecondDerivativeOp::new(0, mesher).mult(
      mesher.locations(1).mul_scalar(0.5),
    ),
    map_t_: @grid.TripleBandLinearOp::new(0, mesher),
    mesher_: mesher,
    r_ts_: r_ts,
    q_ts_: q_ts,
    quanto_helper_: quanto_helper,
    leverage_fct_: leverage_fct,
  }
}

///|
/// Updates the equity operator for the time interval [t1, t2].
pub fn FdmHestonEquityPart::set_time(
  self : FdmHestonEquityPart,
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
  let leverage = self.get_leverage_fct_slice(t1, t2)
  self.leverage_values_ = leverage
  let leverage_squared = leverage.mul_checked(leverage)
  let drift = @linear_algebra.QlArray::new(self.variance_values_.length())
    .add_scalar(r - q)
    .sub_checked(self.variance_values_.mul_checked(leverage_squared))
  let drift = match self.quanto_helper_ {
    Some(helper) =>
      drift.sub_checked(
        helper.quanto_adjustment_array(
          self.volatility_values_.mul_checked(leverage),
          t1,
          t2,
        ),
      )
    None => drift
  }
  self.map_t_.axpyb(
    drift,
    self.dx_map_.mult(
      @linear_algebra.QlArray::new(self.mesher_.layout().size(), fill=1.0),
    ),
    self.dxx_map_.mult(leverage_squared),
    @linear_algebra.QlArray::new(1, fill=-0.5 * r),
  )
}

///|
/// Returns the leverage slice sampled at the midpoint of the time interval.
/// This helper is protected in QuantLib.
pub fn FdmHestonEquityPart::get_leverage_fct_slice(
  self : FdmHestonEquityPart,
  t1 : Double,
  t2 : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  let values = @linear_algebra.QlArray::new(
    self.mesher_.layout().size(),
    fill=1.0,
  )
  match self.leverage_fct_ {
    None => values
    Some(leverage_fct) => {
      let time = fdm_heston_operator_min(
        @curvebase.TermStructure::max_time(leverage_fct),
        0.5 * (t1 + t2),
      )
      let iter = self.mesher_.layout().begin()
      let end = self.mesher_.layout().end()
      while iter != end {
        let coordinates = iter.coordinates()
        let nx = coordinates[0]
        if coordinates[1] == 0 {
          let x = @math.exp(self.mesher_.location(iter, 0))
          let spot = fdm_heston_operator_min(
            @volatility.VolatilityTermStructure::max_strike(leverage_fct),
            fdm_heston_operator_max(
              @volatility.VolatilityTermStructure::min_strike(leverage_fct),
              x,
            ),
          )
          values[nx] = fdm_heston_operator_max(
            0.01,
            @equityfx.LocalVolTermStructure::local_vol_time(
              leverage_fct,
              time,
              spot,
              extrapolate=true,
            ),
          )
        } else {
          values[iter.index()] = values[nx]
        }
        iter.next()
      }
      values
    }
  }
}

///|
pub fn FdmHestonEquityPart::get_map(
  self : FdmHestonEquityPart,
) -> @grid.TripleBandLinearOp {
  self.map_t_
}

///|
pub fn FdmHestonEquityPart::get_l(
  self : FdmHestonEquityPart,
) -> @linear_algebra.QlArray {
  self.leverage_values_
}

///|
/// Variance-direction component of the Heston finite-difference operator.
pub struct FdmHestonVariancePart {
  priv dy_map_ : @grid.TripleBandLinearOp
  priv map_t_ : @grid.TripleBandLinearOp
  priv r_ts_ : &@yield.YieldTermStructure
}

///|
pub fn FdmHestonVariancePart::new(
  mesher : &@grid.FdmMesher,
  r_ts : &@yield.YieldTermStructure,
  mixed_sigma : Double,
  kappa : Double,
  theta : Double,
) -> FdmHestonVariancePart raise @base.QlError {
  let variance = mesher.locations(1)
  let dy_map = @grid.SecondDerivativeOp::new(1, mesher)
    .mult(variance.mul_scalar(0.5 * mixed_sigma * mixed_sigma))
    .add(
      @grid.FirstDerivativeOp::new(1, mesher).mult(
        variance.mul_scalar(-kappa).add_scalar(kappa * theta),
      ),
    )
  {
    dy_map_: dy_map,
    map_t_: @grid.TripleBandLinearOp::new(1, mesher),
    r_ts_: r_ts,
  }
}

///|
pub fn FdmHestonVariancePart::set_time(
  self : FdmHestonVariancePart,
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
    self.dy_map_,
    self.dy_map_,
    @linear_algebra.QlArray::new(1, fill=-0.5 * r),
  )
}

///|
pub fn FdmHestonVariancePart::get_map(
  self : FdmHestonVariancePart,
) -> @grid.TripleBandLinearOp {
  self.map_t_
}

///|
/// Two-factor Heston finite-difference operator.
pub struct FdmHestonOp {
  priv correlation_map_ : @grid.NinePointLinearOp
  priv dy_map_ : FdmHestonVariancePart
  priv dx_map_ : FdmHestonEquityPart
}

///|
pub fn FdmHestonOp::new(
  mesher : &@grid.FdmMesher,
  heston_process : @heston.HestonProcess,
  quanto_helper~ : FdmQuantoHelper? = None,
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> FdmHestonOp raise @base.QlError {
  {
    correlation_map_: @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher).mult(
      mesher
      .locations(1)
      .mul_scalar(heston_process.rho() * heston_process.sigma() * mixing_factor),
    ),
    dy_map_: FdmHestonVariancePart::new(
      mesher,
      heston_process.risk_free_rate().get(),
      heston_process.sigma() * mixing_factor,
      heston_process.kappa(),
      heston_process.theta(),
    ),
    dx_map_: FdmHestonEquityPart::new(
      mesher,
      heston_process.risk_free_rate().get(),
      heston_process.dividend_yield().get(),
      quanto_helper,
      leverage_fct~,
    ),
  }
}

///|
pub fn FdmHestonOp::size(_self : FdmHestonOp) -> Int32 {
  2
}

///|
pub fn FdmHestonOp::set_time(
  self : FdmHestonOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  self.dx_map_.set_time(t1, t2)
  self.dy_map_.set_time(t1, t2)
}

///|
pub fn FdmHestonOp::apply(
  self : FdmHestonOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let sum = self.dy_map_.get_map().apply(values) +
    self.dx_map_.get_map().apply(values)
  sum + self.dx_map_.get_l().mul_checked(self.correlation_map_.apply(values))
}

///|
pub fn FdmHestonOp::apply_direction(
  self : FdmHestonOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.dx_map_.get_map().apply(values)
  } else if direction == 1 {
    self.dy_map_.get_map().apply(values)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmHestonOp::apply_mixed(
  self : FdmHestonOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.dx_map_.get_l().mul_checked(self.correlation_map_.apply(values))
}

///|
pub fn FdmHestonOp::solve_splitting(
  self : FdmHestonOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.dx_map_.get_map().solve_splitting(values, a, b=1.0)
  } else if direction == 1 {
    self.dy_map_.get_map().solve_splitting(values, a, b=1.0)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmHestonOp::preconditioner(
  self : FdmHestonOp,
  values : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(1, self.solve_splitting(0, values, dt), dt)
}

///|
pub fn FdmHestonOp::to_matrix_decomp(
  self : FdmHestonOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [
    self.dx_map_.get_map().to_matrix(),
    self.dy_map_.get_map().to_matrix(),
    self.correlation_map_.to_matrix(),
  ]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonOp with fn apply_mixed(
  self,
  values,
) raise {
  self.apply_mixed(values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonOp with fn apply_direction(
  self,
  direction,
  values,
) raise {
  self.apply_direction(direction, values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonOp with fn solve_splitting(
  self,
  direction,
  values,
  a,
) raise {
  self.solve_splitting(direction, values, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonOp with fn preconditioner(
  self,
  values,
  dt,
) raise {
  self.preconditioner(values, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmHestonOp with fn apply(self, values) raise {
  self.apply(values)
}

///|
pub impl @grid.FdmLinearOp for FdmHestonOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
