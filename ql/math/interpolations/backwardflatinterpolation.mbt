// Ported from QuantLib v1.44 ql/math/interpolations/backwardflatinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2008 StatPro Italia srl

///|
/// Backward-flat interpolation between discrete points.
priv struct BackwardFlatInterpolationImpl {
  priv template : TemplateImpl
  priv primitive_constants : Array[Double]
}

///|
/// Creates a backward-flat interpolation implementation over caller-owned samples.
fn BackwardFlatInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> BackwardFlatInterpolationImpl raise @base.QlError {
  let template = TemplateImpl::new(x, y, required_points=1)
  let interpolation : BackwardFlatInterpolationImpl = {
    template,
    primitive_constants: Array::make(x.length(), 0.0),
  }
  if update {
    InterpolationImpl::update(interpolation)
  }
  interpolation
}

///|
/// Recomputes primitive constants from the shared samples.
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn update(
  self : BackwardFlatInterpolationImpl,
) -> Unit raise @base.QlError {
  let x = self.template.x_values()
  let y = self.template.y_values()
  self.primitive_constants[0] = 0.0
  for i in 1..<x.length() {
    let dx = x[i] - x[i - 1]
    self.primitive_constants[i] = self.primitive_constants[i - 1] + dx * y[i]
  }
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn x_min(
  self : BackwardFlatInterpolationImpl,
) -> Double {
  self.template.x_min()
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn x_max(
  self : BackwardFlatInterpolationImpl,
) -> Double {
  self.template.x_max()
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn x_values(
  self : BackwardFlatInterpolationImpl,
) -> Array[Double] {
  self.template.x_values()
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn y_values(
  self : BackwardFlatInterpolationImpl,
) -> Array[Double] {
  self.template.y_values()
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn is_in_range(
  self : BackwardFlatInterpolationImpl,
  x : Double,
) -> Bool {
  self.template.is_in_range(x)
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn value(
  self : BackwardFlatInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let points = self.template.x_values()
  let values = self.template.y_values()
  if x <= points[0] || points.length() == 1 {
    values[0]
  } else {
    let i = self.template.locate(x)
    if x == points[i] {
      values[i]
    } else {
      values[i + 1]
    }
  }
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn primitive(
  self : BackwardFlatInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let points = self.template.x_values()
  let values = self.template.y_values()
  if points.length() == 1 {
    (x - points[0]) * values[0]
  } else {
    let i = self.template.locate(x)
    let dx = x - points[i]
    self.primitive_constants[i] + dx * values[i + 1]
  }
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn derivative(
  _self : BackwardFlatInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  0.0
}

///|
impl InterpolationImpl for BackwardFlatInterpolationImpl with fn second_derivative(
  _self : BackwardFlatInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  0.0
}

///|
/// A backward-flat interpolation with the range checks inherited from Interpolation.
pub struct BackwardFlatInterpolation(Unit)

///|
/// Creates a checked backward-flat interpolation over caller-owned samples.
pub fn BackwardFlatInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  let concrete = BackwardFlatInterpolationImpl::new(x, y, update~)
  let implementation : &InterpolationImpl = concrete
  Interpolation::new(implementation=Some(implementation))
}

///|
/// Backward-flat interpolation factory and traits.
pub struct BackwardFlat(Unit)

///|
pub const BACKWARD_FLAT_GLOBAL : Bool = false

///|
pub const BACKWARD_FLAT_REQUIRED_POINTS : Int32 = 1

///|
pub fn BackwardFlat::interpolate(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  BackwardFlatInterpolation::new(x, y, update~)
}
