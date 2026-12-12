// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmg2op.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmg2op.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference operator for the G2 two-factor short-rate model.
pub struct FdmG2Op {
  priv direction1_ : Int32
  priv direction2_ : Int32
  priv x_ : @linear_algebra.QlArray
  priv y_ : @linear_algebra.QlArray
  priv dx_map_ : @grid.TripleBandLinearOp
  priv dy_map_ : @grid.TripleBandLinearOp
  priv corr_map_ : @grid.NinePointLinearOp
  priv map_x_ : @grid.TripleBandLinearOp
  priv map_y_ : @grid.TripleBandLinearOp
  priv model_ : @twofactormodels.G2
}

///|
pub fn FdmG2Op::new(
  mesher : &@grid.FdmMesher,
  model : @twofactormodels.G2,
  direction1 : Int32,
  direction2 : Int32,
) -> FdmG2Op raise @base.QlError {
  let dimensions = mesher.layout().dim().length()
  @base.ql_require(
    direction1 >= 0 &&
    direction1 < dimensions &&
    direction2 >= 0 &&
    direction2 < dimensions,
    "derivative direction out of range",
  )
  let x = mesher.locations(direction1).copy()
  let y = mesher.locations(direction2).copy()
  let size = mesher.layout().size()
  let a = @base.ql_wrap(() => model.a())
  let sigma = @base.ql_wrap(() => model.sigma())
  let b = @base.ql_wrap(() => model.b())
  let eta = @base.ql_wrap(() => model.eta())
  let rho = @base.ql_wrap(() => model.rho())
  let dx_map = @grid.FirstDerivativeOp::new(direction1, mesher)
    .mult(x.mul_scalar(-a))
    .add(
      @grid.SecondDerivativeOp::new(direction1, mesher).mult(
        @linear_algebra.QlArray::new(size, fill=0.5 * sigma * sigma),
      ),
    )
  let dy_map = @grid.FirstDerivativeOp::new(direction2, mesher)
    .mult(y.mul_scalar(-b))
    .add(
      @grid.SecondDerivativeOp::new(direction2, mesher).mult(
        @linear_algebra.QlArray::new(size, fill=0.5 * eta * eta),
      ),
    )
  let corr_map = @grid.SecondOrderMixedDerivativeOp::new(
    direction1, direction2, mesher,
  ).mult(@linear_algebra.QlArray::new(size, fill=rho * sigma * eta))
  {
    direction1_: direction1,
    direction2_: direction2,
    x_: x,
    y_: y,
    dx_map_: dx_map,
    dy_map_: dy_map,
    corr_map_: corr_map,
    map_x_: @grid.TripleBandLinearOp::new(direction1, mesher),
    map_y_: @grid.TripleBandLinearOp::new(direction2, mesher),
    model_: model,
  }
}

///|
pub fn FdmG2Op::size(_self : FdmG2Op) -> Int32 {
  2
}

///|
pub fn FdmG2Op::set_time(
  self : FdmG2Op,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let dynamics = @base.ql_wrap(() => {
    @shortrate.TwoFactorModel::dynamics(self.model_)
  })
  let phi = 0.5 *
    (
      @base.ql_wrap(() => dynamics.short_rate(t1, 0.0, 0.0)) +
      @base.ql_wrap(() => dynamics.short_rate(t2, 0.0, 0.0))
    )
  let hr = self.x_.add_checked(self.y_).add_scalar(phi).mul_scalar(-0.5)
  self.map_x_.axpyb(
    @linear_algebra.QlArray::new(0),
    self.dx_map_,
    self.dx_map_,
    hr,
  )
  self.map_y_.axpyb(
    @linear_algebra.QlArray::new(0),
    self.dy_map_,
    self.dy_map_,
    hr,
  )
}

///|
pub fn FdmG2Op::apply(
  self : FdmG2Op,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_x_.apply(r) + self.map_y_.apply(r) + self.apply_mixed(r)
}

///|
pub fn FdmG2Op::apply_mixed(
  self : FdmG2Op,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.corr_map_.apply(r)
}

///|
pub fn FdmG2Op::apply_direction(
  self : FdmG2Op,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction1_ {
    self.map_x_.apply(r)
  } else if direction == self.direction2_ {
    self.map_y_.apply(r)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmG2Op::solve_splitting(
  self : FdmG2Op,
  direction : Int32,
  r : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction1_ {
    self.map_x_.solve_splitting(r, a, b=1.0)
  } else if direction == self.direction2_ {
    self.map_y_.solve_splitting(r, a, b=1.0)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmG2Op::preconditioner(
  self : FdmG2Op,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(self.direction1_, r, dt)
}

///|
pub fn FdmG2Op::to_matrix_decomp(
  self : FdmG2Op,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_x_.to_matrix(), self.map_y_.to_matrix(), self.corr_map_.to_matrix()]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmG2Op with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmG2Op with fn set_time(self, t1, t2) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmG2Op with fn apply_mixed(self, r) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmG2Op with fn apply_direction(
  self,
  direction,
  r,
) raise {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmG2Op with fn solve_splitting(
  self,
  direction,
  r,
  a,
) raise {
  self.solve_splitting(direction, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmG2Op with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmG2Op with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmG2Op with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
