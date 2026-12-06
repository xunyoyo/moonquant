// Ported from QuantLib v1.44 ql/math/interpolations/backwardflatlinearinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub struct BackwardflatLinearInterpolationImpl {
  priv grid : Template2DImpl
}

///|
pub fn BackwardflatLinearInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> BackwardflatLinearInterpolationImpl raise @base.QlError {
  let grid = Template2DImpl::new(x, y, z)
  @base.ql_require(
    z.columns() == x.length() && z.rows() == y.length(),
    "z matrix dimensions must match x and y",
  )
  { grid, }
}

///|
pub impl Interpolation2DImpl for BackwardflatLinearInterpolationImpl with fn base(
  self,
) {
  self.grid
}

///|
pub impl Interpolation2DImpl for BackwardflatLinearInterpolationImpl with fn calculate(
  _,
) {
  ()
}

///|
pub impl Interpolation2DImpl for BackwardflatLinearInterpolationImpl with fn value(
  self,
  x,
  y,
) {
  let i = self.grid.locate_x(x)
  let j = self.grid.locate_y(y)
  let xs = self.grid.x_values()
  let ys = self.grid.y_values()
  let z = self.grid.z_data()
  let column = if x <= xs[0] { 0 } else if x == xs[i] { i } else { i + 1 }
  let u = (y - ys[j]) / (ys[j + 1] - ys[j])
  (1.0 - u) * z[(j, column)] + u * z[(j + 1, column)]
}

///|
pub struct BackwardflatLinearInterpolation(Unit)

///|
pub fn BackwardflatLinearInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> Interpolation2D raise @base.QlError {
  let concrete = BackwardflatLinearInterpolationImpl::new(x, y, z)
  let implementation : &Interpolation2DImpl = concrete
  Interpolation2D::new(implementation=Some(implementation))
}

///|
pub struct BackwardflatLinear(Unit)

///|
pub fn BackwardflatLinear::interpolate(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> Interpolation2D raise @base.QlError {
  BackwardflatLinearInterpolation::new(x, y, z)
}
