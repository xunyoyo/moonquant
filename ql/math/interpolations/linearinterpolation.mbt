// Ported from QuantLib v1.44 ql/math/interpolations/linearinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2008 StatPro Italia srl

///|
/// Linear interpolation between discrete points.
priv struct LinearInterpolationImpl {
  priv template : TemplateImpl
  priv primitive_constants : Array[Double]
  priv slopes : Array[Double]
}

///|
/// Creates a linear interpolation implementation over caller-owned samples.
fn LinearInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> LinearInterpolationImpl raise @base.QlError {
  let template = TemplateImpl::new(x, y, required_points=2)
  let interpolation : LinearInterpolationImpl = {
    template,
    primitive_constants: Array::make(x.length(), 0.0),
    slopes: Array::make(x.length(), 0.0),
  }
  if update {
    InterpolationImpl::update(interpolation)
  }
  interpolation
}

///|
/// Recomputes interval slopes and primitive constants from the shared samples.
impl InterpolationImpl for LinearInterpolationImpl with fn update(
  self : LinearInterpolationImpl,
) -> Unit raise @base.QlError {
  let x = self.template.x_values()
  let y = self.template.y_values()
  self.primitive_constants[0] = 0.0
  for i in 1..<x.length() {
    let dx = x[i] - x[i - 1]
    self.slopes[i - 1] = (y[i] - y[i - 1]) / dx
    self.primitive_constants[i] = self.primitive_constants[i - 1] +
      dx * (y[i - 1] + 0.5 * dx * self.slopes[i - 1])
  }
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn x_min(
  self : LinearInterpolationImpl,
) -> Double {
  self.template.x_min()
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn x_max(
  self : LinearInterpolationImpl,
) -> Double {
  self.template.x_max()
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn x_values(
  self : LinearInterpolationImpl,
) -> Array[Double] {
  self.template.x_values()
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn y_values(
  self : LinearInterpolationImpl,
) -> Array[Double] {
  self.template.y_values()
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn is_in_range(
  self : LinearInterpolationImpl,
  x : Double,
) -> Bool {
  self.template.is_in_range(x)
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn value(
  self : LinearInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let i = self.template.locate(x)
  let y = self.template.y_values()
  let points = self.template.x_values()
  y[i] + (x - points[i]) * self.slopes[i]
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn primitive(
  self : LinearInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let i = self.template.locate(x)
  let y = self.template.y_values()
  let points = self.template.x_values()
  let dx = x - points[i]
  self.primitive_constants[i] + dx * (y[i] + 0.5 * dx * self.slopes[i])
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn derivative(
  self : LinearInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  self.slopes[self.template.locate(x)]
}

///|
impl InterpolationImpl for LinearInterpolationImpl with fn second_derivative(
  _self : LinearInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  0.0
}

///|
/// A linear interpolation with the range checks inherited from Interpolation.
pub struct LinearInterpolation(Unit)

///|
/// Creates a checked linear interpolation over caller-owned samples.
pub fn LinearInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  let concrete = LinearInterpolationImpl::new(x, y, update~)
  let implementation : &InterpolationImpl = concrete
  Interpolation::new(implementation=Some(implementation))
}

///|
/// Linear interpolation factory and traits.
pub struct Linear(Unit)

///|
pub const LINEAR_GLOBAL : Bool = false

///|
pub const LINEAR_REQUIRED_POINTS : Int32 = 2

///|
pub fn Linear::interpolate(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  LinearInterpolation::new(x, y, update~)
}
