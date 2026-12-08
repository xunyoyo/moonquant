// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhullwhiteop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmhullwhiteop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference operator for the Hull-White short-rate model.
pub struct FdmHullWhiteOp {
  priv direction_ : Int32
  priv x_ : @linear_algebra.QlArray
  priv dz_map_ : @grid.TripleBandLinearOp
  priv map_t_ : @grid.TripleBandLinearOp
  priv model_ : @onefactormodels.HullWhite
}

///|
pub fn FdmHullWhiteOp::new(
  mesher : &@grid.FdmMesher,
  model : @onefactormodels.HullWhite,
  direction : Int32,
) -> FdmHullWhiteOp raise {
  @base.ql_require(
    direction >= 0 && direction < mesher.layout().dim().length(),
    "derivative direction out of range",
  )
  let x = mesher.locations(direction).copy()
  let drift = @grid.FirstDerivativeOp::new(direction, mesher).mult(
    (-x).mul_scalar(model.a()),
  )
  let diffusion = @grid.SecondDerivativeOp::new(direction, mesher).mult(
    @linear_algebra.QlArray::new(
      mesher.layout().size(),
      fill=0.5 * model.sigma() * model.sigma(),
    ),
  )
  {
    direction_: direction,
    x_: x,
    dz_map_: drift.add(diffusion),
    map_t_: @grid.TripleBandLinearOp::new(direction, mesher),
    model_: model,
  }
}

///|
pub fn FdmHullWhiteOp::size(_self : FdmHullWhiteOp) -> Int32 {
  1
}

///|
/// Updates the short-rate discount term over an interval with `t1 <= t2`.
pub fn FdmHullWhiteOp::set_time(
  self : FdmHullWhiteOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  // Narrow the model's general errors at the FdmLinearOpComposite boundary.
  let phi = try {
    let dynamics = @shortrate.OneFactorModel::dynamics(self.model_)
    0.5 * (dynamics.short_rate(t1, 0.0) + dynamics.short_rate(t2, 0.0))
  } catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  self.map_t_.axpyb(
    @linear_algebra.QlArray::new(0),
    self.dz_map_,
    self.dz_map_,
    -self.x_.add_scalar(phi),
  )
}

///|
pub fn FdmHullWhiteOp::apply(
  self : FdmHullWhiteOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_t_.apply(r)
}

///|
pub fn FdmHullWhiteOp::apply_mixed(
  _self : FdmHullWhiteOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(r.length())
}

///|
pub fn FdmHullWhiteOp::apply_direction(
  self : FdmHullWhiteOp,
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
pub fn FdmHullWhiteOp::solve_splitting(
  self : FdmHullWhiteOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction_ {
    self.map_t_.solve_splitting(r, s)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmHullWhiteOp::preconditioner(
  self : FdmHullWhiteOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(self.direction_, r, dt)
}

///|
pub fn FdmHullWhiteOp::to_matrix_decomp(
  self : FdmHullWhiteOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_t_.to_matrix()]
}

///|
pub impl @grid.FdmLinearOp for FdmHullWhiteOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmHullWhiteOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHullWhiteOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHullWhiteOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHullWhiteOp with fn apply_mixed(
  self,
  r,
) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHullWhiteOp with fn apply_direction(
  self,
  direction,
  r,
) raise {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHullWhiteOp with fn solve_splitting(
  self,
  direction,
  r,
  s,
) raise {
  self.solve_splitting(direction, r, s)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmHullWhiteOp with fn preconditioner(
  self,
  r,
  dt,
) raise {
  self.preconditioner(r, dt)
}
