// Ported from QuantLib v1.44 ql/math/interpolations/bicubicsplineinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2006 Ferdinando Ametrano
// Copyright (C) 2004, 2005, 2006, 2007 StatPro Italia srl

///|
pub(open) trait BicubicSplineDerivatives {
  fn derivativeX(Self, Double, Double) -> Double raise
  fn derivativeY(Self, Double, Double) -> Double raise
  fn derivativeXY(Self, Double, Double) -> Double raise
  fn secondDerivativeX(Self, Double, Double) -> Double raise
  fn secondDerivativeY(Self, Double, Double) -> Double raise
}

///|
pub struct BicubicSplineImpl {
  priv grid : Template2DImpl
  priv mut splines : Array[Interpolation]
}

///|
pub fn BicubicSplineImpl::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> BicubicSplineImpl raise {
  let grid = Template2DImpl::new(x, y, z)
  @base.ql_require(
    z.columns() == x.length() && z.rows() == y.length(),
    "z matrix dimensions must match x and y",
  )
  let self = { grid, splines: [], }
  Interpolation2DImpl::calculate(self)
  self
}

///|
pub impl Interpolation2DImpl for BicubicSplineImpl with fn base(self) {
  self.grid
}

///|
pub impl Interpolation2DImpl for BicubicSplineImpl with fn calculate(self) raise {
  let z = self.grid.z_data()
  let x = self.grid.x_values()
  let y = self.grid.y_values()
  self.splines = Array::makei(y.length(), row => {
    let values = Array::makei(x.length(), column => z[(row, column)])
    bicubic_spline(x, values)
  })
}

///|
fn bicubic_spline(x : Array[Double], y : Array[Double]) -> Interpolation raise {
  CubicInterpolation::new(
    x,
    y,
    approximation=Spline,
    left_condition=SecondDerivative,
    left_condition_value=0.0,
    right_condition=SecondDerivative,
    right_condition_value=0.0,
  )
}

///|
fn BicubicSplineImpl::section(
  self : BicubicSplineImpl,
  x : Double,
) -> Array[Double] raise @base.QlError {
  self.splines.map(spline => spline.call(x, allow_extrapolation=true))
}

///|
pub impl Interpolation2DImpl for BicubicSplineImpl with fn value(self, x, y) raise {
  let values = self.section(x)
  bicubic_spline(self.grid.y_values(), values).call(y, allow_extrapolation=true)
}

///|
pub impl BicubicSplineDerivatives for BicubicSplineImpl with fn derivativeX(
  self,
  x,
  y,
) raise {
  let xs = self.grid.x_values()
  let values = xs.map(xi => Interpolation2DImpl::value(self, xi, y))
  bicubic_spline(xs, values).derivative(x)
}

///|
pub impl BicubicSplineDerivatives for BicubicSplineImpl with fn secondDerivativeX(
  self,
  x,
  y,
) raise {
  let xs = self.grid.x_values()
  let values = xs.map(xi => Interpolation2DImpl::value(self, xi, y))
  bicubic_spline(xs, values).second_derivative(x)
}

///|
pub impl BicubicSplineDerivatives for BicubicSplineImpl with fn derivativeY(
  self,
  x,
  y,
) raise {
  bicubic_spline(self.grid.y_values(), self.section(x)).derivative(y)
}

///|
pub impl BicubicSplineDerivatives for BicubicSplineImpl with fn secondDerivativeY(
  self,
  x,
  y,
) raise {
  bicubic_spline(self.grid.y_values(), self.section(x)).second_derivative(y)
}

///|
pub impl BicubicSplineDerivatives for BicubicSplineImpl with fn derivativeXY(
  self,
  x,
  y,
) raise {
  let xs = self.grid.x_values()
  let values = xs.map(xi => BicubicSplineDerivatives::derivativeY(self, xi, y))
  bicubic_spline(xs, values).derivative(x)
}

///|
pub struct BicubicSpline {
  priv interpolation : Interpolation2D
  priv implementation : BicubicSplineImpl
}

///|
pub fn BicubicSpline::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> BicubicSpline raise {
  let implementation = BicubicSplineImpl::new(x, y, z)
  let trait_impl : &Interpolation2DImpl = implementation
  {
    interpolation: Interpolation2D::new(implementation=Some(trait_impl)),
    implementation,
  }
}

///|
pub fn BicubicSpline::value(
  self : BicubicSpline,
  x : Double,
  y : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.interpolation.call(x, y, allow_extrapolation~)
}

///|
pub fn BicubicSpline::as_interpolation(self : BicubicSpline) -> Interpolation2D {
  self.interpolation
}

///|
pub fn BicubicSpline::update(self : BicubicSpline) -> Unit raise {
  Interpolation2DImpl::calculate(self.implementation)
}

///|
pub fn BicubicSpline::derivativeX(
  self : BicubicSpline,
  x : Double,
  y : Double,
) -> Double raise {
  BicubicSplineDerivatives::derivativeX(self.implementation, x, y)
}

///|
pub fn BicubicSpline::derivativeY(
  self : BicubicSpline,
  x : Double,
  y : Double,
) -> Double raise {
  BicubicSplineDerivatives::derivativeY(self.implementation, x, y)
}

///|
pub fn BicubicSpline::derivativeXY(
  self : BicubicSpline,
  x : Double,
  y : Double,
) -> Double raise {
  BicubicSplineDerivatives::derivativeXY(self.implementation, x, y)
}

///|
pub fn BicubicSpline::secondDerivativeX(
  self : BicubicSpline,
  x : Double,
  y : Double,
) -> Double raise {
  BicubicSplineDerivatives::secondDerivativeX(self.implementation, x, y)
}

///|
pub fn BicubicSpline::secondDerivativeY(
  self : BicubicSpline,
  x : Double,
  y : Double,
) -> Double raise {
  BicubicSplineDerivatives::secondDerivativeY(self.implementation, x, y)
}

///|
pub struct Bicubic(Unit)

///|
pub fn Bicubic::interpolate(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> Interpolation2D raise {
  let spline = BicubicSpline::new(x, y, z)
  spline.interpolation
}
