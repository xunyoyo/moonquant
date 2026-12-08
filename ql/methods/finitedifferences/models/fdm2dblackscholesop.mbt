// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdm2dblackscholesop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdm2dblackscholesop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Two-asset Black-Scholes operator with a correlated mixed derivative.
pub struct Fdm2dBlackScholesOp {
  priv mesher_ : &@grid.FdmMesher
  priv process_x_ : @equity.GeneralizedBlackScholesProcess
  priv process_y_ : @equity.GeneralizedBlackScholesProcess
  priv local_vol_ : (
    &@equityfx.LocalVolTermStructure,
    &@equityfx.LocalVolTermStructure,
  )?
  priv x_ : @linear_algebra.QlArray
  priv y_ : @linear_algebra.QlArray
  priv mut op_x_ : FdmBlackScholesOp
  priv mut op_y_ : FdmBlackScholesOp
  priv mut corr_map_ : @grid.NinePointLinearOp
  priv corr_map_template_ : @grid.NinePointLinearOp
  priv mut current_forward_rate_ : Double
  priv illegal_local_vol_overwrite_ : Double
}

///|
pub fn Fdm2dBlackScholesOp::new(
  mesher : &@grid.FdmMesher,
  process_x : @equity.GeneralizedBlackScholesProcess,
  process_y : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
  _maturity : Double,
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -1.7976931348623157e308,
) -> Fdm2dBlackScholesOp raise @base.QlError {
  @base.ql_require(
    mesher.layout().dim().length() >= 2,
    "derivative direction out of range",
  )
  let local_vols = if local_vol {
    Some(
      (process_x.local_volatility().get(), process_y.local_volatility().get()),
    )
  } else {
    None
  }
  let x = if local_vol {
    mesher.locations(0).exp()
  } else {
    @linear_algebra.QlArray::new(0)
  }
  let y = if local_vol {
    mesher.locations(1).exp()
  } else {
    @linear_algebra.QlArray::new(0)
  }
  let op_x = FdmBlackScholesOp::new(
    mesher,
    process_x,
    @processes.StochasticProcess1D::x0(process_x),
    local_vol~,
    illegal_local_vol_overwrite~,
    direction=0,
  )
  let op_y = FdmBlackScholesOp::new(
    mesher,
    process_y,
    @processes.StochasticProcess1D::x0(process_y),
    local_vol~,
    illegal_local_vol_overwrite~,
    direction=1,
  )
  let corr_map = @grid.NinePointLinearOp::new(0, 1, mesher)
  let corr_map_template = @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher).mult(
    @linear_algebra.QlArray::new(mesher.layout().size(), fill=correlation),
  )
  {
    mesher_: mesher,
    process_x_: process_x,
    process_y_: process_y,
    local_vol_: local_vols,
    x_: x,
    y_: y,
    op_x_: op_x,
    op_y_: op_y,
    corr_map_: corr_map,
    corr_map_template_: corr_map_template,
    current_forward_rate_: 0.0,
    illegal_local_vol_overwrite_: illegal_local_vol_overwrite,
  }
}

///|
pub fn Fdm2dBlackScholesOp::size(_self : Fdm2dBlackScholesOp) -> Int32 {
  2
}

///|
fn Fdm2dBlackScholesOp::local_vol_at(
  self : Fdm2dBlackScholesOp,
  surface : &@equityfx.LocalVolTermStructure,
  t : Double,
  spot : Double,
) -> Double raise @base.QlError {
  surface.local_vol_time(t, spot, extrapolate=true) catch {
    error =>
      if self.illegal_local_vol_overwrite_ < 0.0 {
        raise error
      } else {
        self.illegal_local_vol_overwrite_
      }
  }
}

///|
/// Updates the directional stencils, mixed stencil, and discount correction.
pub fn Fdm2dBlackScholesOp::set_time(
  self : Fdm2dBlackScholesOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  // Stage the directional updates so a failing curve or volatility query
  // leaves every component on the previous time interval.
  let op_x = { ..self.op_x_, map_t_: self.op_x_.map_t_.copy(), }
  op_x.set_time(t1, t2)
  let op_y = { ..self.op_y_, map_t_: self.op_y_.map_t_.copy(), }
  op_y.set_time(t1, t2)
  let size = self.mesher_.layout().size()
  let vol_product = match self.local_vol_ {
    Some((local_x, local_y)) => {
      let t = 0.5 * (t1 + t2)
      let product = @linear_algebra.QlArray::new(size)
      for i in 0..<size {
        let vol_x = self.local_vol_at(local_x, t, self.x_[i])
        let vol_y = self.local_vol_at(local_y, t, self.y_[i])
        product[i] = vol_x * vol_y
      }
      product
    }
    None => {
      let vol_x = self.process_x_
        .black_volatility()
        .get()
        .black_forward_vol_time(
          t1,
          t2,
          @processes.StochasticProcess1D::x0(self.process_x_),
        )
      let vol_y = self.process_y_
        .black_volatility()
        .get()
        .black_forward_vol_time(
          t1,
          t2,
          @processes.StochasticProcess1D::x0(self.process_y_),
        )
      @linear_algebra.QlArray::new(size, fill=vol_x * vol_y)
    }
  }
  let corr_map = self.corr_map_template_.mult(vol_product)
  let rate = self.process_x_
    .risk_free_rate()
    .get()
    .forward_rate_times(t1, t2, @curvebase.Continuous)
    .rate()
  self.op_x_ = op_x
  self.op_y_ = op_y
  self.corr_map_ = corr_map
  self.current_forward_rate_ = rate
}

///|
pub fn Fdm2dBlackScholesOp::apply(
  self : Fdm2dBlackScholesOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.op_x_.apply(values) + self.op_y_.apply(values) + self.apply_mixed(values)
}

///|
pub fn Fdm2dBlackScholesOp::apply_mixed(
  self : Fdm2dBlackScholesOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.corr_map_.apply(values) + values.mul_scalar(self.current_forward_rate_)
}

///|
pub fn Fdm2dBlackScholesOp::apply_direction(
  self : Fdm2dBlackScholesOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  match direction {
    0 => self.op_x_.apply(values)
    1 => self.op_y_.apply(values)
    _ => @base.ql_fail("direction is too large")
  }
}

///|
pub fn Fdm2dBlackScholesOp::solve_splitting(
  self : Fdm2dBlackScholesOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  match direction {
    0 => self.op_x_.solve_splitting(direction, values, s)
    1 => self.op_y_.solve_splitting(direction, values, s)
    _ => @base.ql_fail("direction is too large")
  }
}

///|
pub fn Fdm2dBlackScholesOp::preconditioner(
  self : Fdm2dBlackScholesOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(0, r, dt)
}

///|
pub fn Fdm2dBlackScholesOp::to_matrix_decomp(
  self : Fdm2dBlackScholesOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  let x = @grid.FdmLinearOp::to_matrix(self.op_x_)
  let y = @grid.FdmLinearOp::to_matrix(self.op_y_)
  let mixed = self.corr_map_.to_matrix()
  for i in 0..<mixed.rows {
    let diagonal = mixed.values.get((i, i)).unwrap_or(0.0)
    mixed.set(i, i, diagonal + self.current_forward_rate_)
  }
  [x, y, mixed]
}

///|
pub impl @grid.FdmLinearOp for Fdm2dBlackScholesOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for Fdm2dBlackScholesOp with fn to_matrix_decomp(
  self,
) raise {
  self.to_matrix_decomp()
}

///|
pub impl @grid.FdmLinearOpComposite for Fdm2dBlackScholesOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for Fdm2dBlackScholesOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for Fdm2dBlackScholesOp with fn apply_mixed(
  self,
  r,
) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for Fdm2dBlackScholesOp with fn apply_direction(
  self,
  direction,
  r,
) raise {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for Fdm2dBlackScholesOp with fn solve_splitting(
  self,
  direction,
  r,
  s,
) raise {
  self.solve_splitting(direction, r, s)
}

///|
pub impl @grid.FdmLinearOpComposite for Fdm2dBlackScholesOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}
