// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhestonfwdop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhestonfwdop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013, 2015 Klaus Spanderen
// Copyright (C) 2014, 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2012, 2013 Klaus Spanderen
// Copyright (C) 2014 Johannes Göttker-Schnetmann

///|
fn fdm_heston_fwd_min(left : Double, right : Double) -> Double {
  if right < left {
    right
  } else {
    left
  }
}

///|
fn fdm_heston_fwd_max(left : Double, right : Double) -> Double {
  if left < right {
    right
  } else {
    left
  }
}

///|
/// Heston Fokker-Planck forward operator.
pub struct FdmHestonFwdOp {
  priv type_ : TransformationType
  priv kappa_ : Double
  priv theta_ : Double
  priv rho_ : Double
  priv mixed_sigma_ : Double
  priv r_ts_ : &@yield.YieldTermStructure
  priv q_ts_ : &@yield.YieldTermStructure
  priv variance_values_ : @linear_algebra.QlArray
  priv dx_map_ : @grid.TripleBandLinearOp
  priv dxx_map_ : @grid.TripleBandLinearOp
  priv boundary_ : @grid.TripleBandLinearOp
  priv mut leverage_values_ : @linear_algebra.QlArray
  priv map_x_ : @grid.TripleBandLinearOp
  priv map_y_ : FdmSquareRootFwdOp
  priv correlation_ : @grid.NinePointLinearOp
  priv leverage_fct_ : &@equityfx.LocalVolTermStructure?
  priv mesher_ : &@grid.FdmMesher
}

///|
pub fn FdmHestonFwdOp::new(
  mesher : &@grid.FdmMesher,
  process : @heston.HestonProcess,
  type_~ : TransformationType = Plain,
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> FdmHestonFwdOp raise @base.QlError {
  let kappa = process.kappa()
  let theta = process.theta()
  let rho = process.rho()
  let mixed_sigma = mixing_factor * process.sigma()
  let r_ts = process.risk_free_rate().get()
  let q_ts = process.dividend_yield().get()
  let layout = mesher.layout()
  let dimensions = layout.dim()
  @base.ql_require(
    dimensions.length() >= 2,
    "derivative direction out of range",
  )
  let locations_y = mesher.locations(1)
  let variance_values = locations_y.mul_scalar(0.5)
  let dx_map = @grid.FirstDerivativeOp::new(0, mesher).mult(
    @linear_algebra.QlArray::new(layout.size(), fill=1.0),
  )
  let second_derivative = @grid.SecondDerivativeOp::new(0, mesher)
  let dxx_map = second_derivative.mult(
    match type_ {
      Log => locations_y.exp().mul_scalar(0.5)
      _ => variance_values
    },
  )
  let boundary = second_derivative.mult(
    @linear_algebra.QlArray::new(layout.size()),
  )
  let map_x = @grid.TripleBandLinearOp::new(0, mesher)
  let map_y = FdmSquareRootFwdOp::new(
    mesher,
    kappa,
    theta,
    mixed_sigma,
    1,
    transform=type_,
  )
  let correlation = @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher).mult(
    match type_ {
      Log => @linear_algebra.QlArray::new(layout.size(), fill=rho * mixed_sigma)
      _ => locations_y.mul_scalar(rho * mixed_sigma)
    },
  )
  // Zero flux at the variance boundaries.
  let n = dimensions[1]
  let lower_factor = map_y.lower_boundary_factor(transform=type_)
  let upper_factor = map_y.upper_boundary_factor(transform=type_)
  let log_factor_lower = if type_ == Log { @math.exp(map_y.v(0)) } else { 1.0 }
  let log_factor_upper = if type_ == Log {
    @math.exp(map_y.v(n + 1))
  } else {
    1.0
  }
  let alpha = -2.0 * rho / mixed_sigma * lower_factor * log_factor_lower
  let beta = -2.0 * rho / mixed_sigma * upper_factor * log_factor_upper
  let dx = dx_map.base()
  let dxx = dxx_map.base()
  let dx_upper = dx.upper()
  let dx_diagonal = dx.diag()
  let dx_lower = dx.lower()
  let dxx_upper = dxx.upper()
  let dxx_diagonal = dxx.diag()
  let dxx_lower = dxx.lower()
  let boundary_coefficients = boundary.base()
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let variance_index = iter.coordinates()[1]
    if variance_index == 0 || variance_index == n - 1 {
      let index = iter.index()
      let factor = if variance_index == 0 { alpha } else { beta }
      let upper = factor * dx_upper[index]
      let diagonal = factor * dx_diagonal[index]
      let lower = factor * dx_lower[index]
      if leverage_fct is None {
        dxx.set_upper(index, dxx_upper[index] + upper)
        dxx.set_diag(index, dxx_diagonal[index] + diagonal)
        dxx.set_lower(index, dxx_lower[index] + lower)
      }
      boundary_coefficients.set_upper(index, upper)
      boundary_coefficients.set_diag(index, diagonal)
      boundary_coefficients.set_lower(index, lower)
    }
    iter.next()
  }
  {
    type_,
    kappa_: kappa,
    theta_: theta,
    rho_: rho,
    mixed_sigma_: mixed_sigma,
    r_ts_: r_ts,
    q_ts_: q_ts,
    variance_values_: variance_values,
    dx_map_: dx_map,
    dxx_map_: dxx_map,
    boundary_: boundary,
    leverage_values_: @linear_algebra.QlArray::new(0),
    map_x_: map_x,
    map_y_: map_y,
    correlation_: correlation,
    leverage_fct_: leverage_fct,
    mesher_: mesher,
  }
}

///|
pub fn FdmHestonFwdOp::size(_self : FdmHestonFwdOp) -> Int32 {
  2
}

///|
pub fn FdmHestonFwdOp::set_time(
  self : FdmHestonFwdOp,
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
  let rate_drift = -r + q
  let variance = match self.type_ {
    Log => self.variance_values_.mul_scalar(2.0).exp().mul_scalar(0.5)
    _ => self.variance_values_
  }
  let correlation_drift = match self.type_ {
    Plain => Some(self.rho_ * self.mixed_sigma_)
    Power =>
      Some(self.rho_ * 2.0 * self.kappa_ * self.theta_ / self.mixed_sigma_)
    Log => None
  }
  let empty = @linear_algebra.QlArray::new(0)
  match self.leverage_fct_ {
    Some(_) => {
      let leverage = self.get_leverage_fct_slice(t1, t2)
      let leverage_squared = leverage.mul_checked(leverage)
      let diffusion = self.dxx_map_
        .multR(leverage_squared)
        .add(self.boundary_.multR(leverage))
      let diffusion_and_correlation = match correlation_drift {
        Some(scale) =>
          diffusion.add(self.dx_map_.multR(leverage.scalar_mul(scale)))
        None => diffusion
      }
      let second_and_drift = diffusion_and_correlation.add(
        self.dx_map_.mult(variance).multR(leverage_squared),
      )
      self.map_x_.axpyb(
        @linear_algebra.QlArray::new(1, fill=rate_drift),
        self.dx_map_,
        second_and_drift,
        empty,
      )
      self.leverage_values_ = leverage
    }
    None => {
      let drift = match correlation_drift {
        Some(scale) => variance.scalar_add(rate_drift + scale)
        None => variance.scalar_add(rate_drift)
      }
      self.map_x_.axpyb(drift, self.dx_map_, self.dxx_map_, empty)
    }
  }
}

///|
pub fn FdmHestonFwdOp::apply(
  self : FdmHestonFwdOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_x_
  .apply(r)
  .add_checked(self.map_y_.apply(r))
  .add_checked(self.apply_mixed(r))
}

///|
pub fn FdmHestonFwdOp::apply_mixed(
  self : FdmHestonFwdOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  match self.leverage_fct_ {
    Some(_) => self.correlation_.apply(self.leverage_values_.mul_checked(r))
    None => self.correlation_.apply(r)
  }
}

///|
pub fn FdmHestonFwdOp::apply_direction(
  self : FdmHestonFwdOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.map_x_.apply(r)
  } else if direction == 1 {
    self.map_y_.apply(r)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmHestonFwdOp::solve_splitting(
  self : FdmHestonFwdOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.map_x_.solve_splitting(r, s, b=1.0)
  } else if direction == 1 {
    self.map_y_.solve_splitting(1, r, s)
  } else {
    @base.ql_fail("direction too large")
  }
}

///|
pub fn FdmHestonFwdOp::preconditioner(
  self : FdmHestonFwdOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(1, r, dt)
}

///|
fn FdmHestonFwdOp::get_leverage_fct_slice(
  self : FdmHestonFwdOp,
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
      let time = fdm_heston_fwd_min(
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
          let spot = fdm_heston_fwd_min(
            @volatility.VolatilityTermStructure::max_strike(leverage_fct),
            fdm_heston_fwd_max(
              @volatility.VolatilityTermStructure::min_strike(leverage_fct),
              x,
            ),
          )
          values[nx] = fdm_heston_fwd_max(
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
pub fn FdmHestonFwdOp::to_matrix_decomp(
  self : FdmHestonFwdOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [
    self.map_x_.to_matrix(),
    self.map_y_.to_matrix_decomp()[0],
    self.correlation_.to_matrix(),
  ]
}

///|
pub impl @grid.FdmLinearOp for FdmHestonFwdOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmHestonFwdOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonFwdOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonFwdOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonFwdOp with fn apply_mixed(
  self,
  r,
) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonFwdOp with fn apply_direction(
  self,
  direction,
  r,
) raise {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonFwdOp with fn solve_splitting(
  self,
  direction,
  r,
  s,
) raise {
  self.solve_splitting(direction, r, s)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHestonFwdOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}
