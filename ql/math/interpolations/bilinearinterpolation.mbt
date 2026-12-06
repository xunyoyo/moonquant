// Ported from QuantLib v1.44 ql/math/interpolations/bilinearinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti

///|
pub struct BilinearInterpolationImpl {
  priv grid : Template2DImpl
}

///|
pub fn BilinearInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> BilinearInterpolationImpl raise @base.QlError {
  let grid = Template2DImpl::new(x, y, z)
  @base.ql_require(
    z.columns() == x.length() && z.rows() == y.length(),
    "z matrix dimensions must match x and y",
  )
  { grid, }
}

///|
pub impl Interpolation2DImpl for BilinearInterpolationImpl with fn base(self) {
  self.grid
}

///|
pub impl Interpolation2DImpl for BilinearInterpolationImpl with fn calculate(_) {
  ()
}

///|
pub impl Interpolation2DImpl for BilinearInterpolationImpl with fn value(
  self,
  x,
  y,
) {
  let i = self.grid.locate_x(x)
  let j = self.grid.locate_y(y)
  let xs = self.grid.x_values()
  let ys = self.grid.y_values()
  let z = self.grid.z_data()
  let t = (x - xs[i]) / (xs[i + 1] - xs[i])
  let u = (y - ys[j]) / (ys[j + 1] - ys[j])
  let z1 = z[(j, i)]
  let z2 = z[(j, i + 1)]
  let z3 = z[(j + 1, i)]
  let z4 = z[(j + 1, i + 1)]
  (1.0 - t) * (1.0 - u) * z1 +
  t * (1.0 - u) * z2 +
  (1.0 - t) * u * z3 +
  t * u * z4
}

///|
pub struct BilinearInterpolation(Unit)

///|
pub fn BilinearInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> Interpolation2D raise @base.QlError {
  let concrete = BilinearInterpolationImpl::new(x, y, z)
  let implementation : &Interpolation2DImpl = concrete
  Interpolation2D::new(implementation=Some(implementation))
}

///|
pub struct Bilinear(Unit)

///|
pub fn Bilinear::interpolate(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> Interpolation2D raise @base.QlError {
  BilinearInterpolation::new(x, y, z)
}
