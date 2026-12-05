// Ported from QuantLib v1.44 ql/math/interpolations/forwardflatinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2008 StatPro Italia srl

///|
/// Forward-flat interpolation between discrete points.
priv struct ForwardFlatInterpolationImpl {
  priv template : TemplateImpl
  priv primitive_constants : Array[Double]
}

///|
/// Creates a forward-flat interpolation implementation over caller-owned samples.
fn ForwardFlatInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> ForwardFlatInterpolationImpl raise @base.QlError {
  let template = TemplateImpl::new(x, y, required_points=2)
  let interpolation : ForwardFlatInterpolationImpl = {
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
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn update(
  self : ForwardFlatInterpolationImpl,
) -> Unit raise @base.QlError {
  let x = self.template.x_values()
  let y = self.template.y_values()
  self.primitive_constants[0] = 0.0
  for i in 1..<x.length() {
    let dx = x[i] - x[i - 1]
    self.primitive_constants[i] = self.primitive_constants[i - 1] +
      dx * y[i - 1]
  }
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn x_min(
  self : ForwardFlatInterpolationImpl,
) -> Double {
  self.template.x_min()
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn x_max(
  self : ForwardFlatInterpolationImpl,
) -> Double {
  self.template.x_max()
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn x_values(
  self : ForwardFlatInterpolationImpl,
) -> Array[Double] {
  self.template.x_values()
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn y_values(
  self : ForwardFlatInterpolationImpl,
) -> Array[Double] {
  self.template.y_values()
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn is_in_range(
  self : ForwardFlatInterpolationImpl,
  x : Double,
) -> Bool {
  self.template.is_in_range(x)
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn value(
  self : ForwardFlatInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let points = self.template.x_values()
  let values = self.template.y_values()
  if x >= points[points.length() - 1] {
    values[values.length() - 1]
  } else {
    values[self.template.locate(x)]
  }
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn primitive(
  self : ForwardFlatInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let i = self.template.locate(x)
  let points = self.template.x_values()
  let values = self.template.y_values()
  let dx = x - points[i]
  self.primitive_constants[i] + dx * values[i]
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn derivative(
  _self : ForwardFlatInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  0.0
}

///|
impl InterpolationImpl for ForwardFlatInterpolationImpl with fn second_derivative(
  _self : ForwardFlatInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  0.0
}

///|
/// A forward-flat interpolation with the range checks inherited from Interpolation.
pub struct ForwardFlatInterpolation(Unit)

///|
/// Creates a checked forward-flat interpolation over caller-owned samples.
pub fn ForwardFlatInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  let concrete = ForwardFlatInterpolationImpl::new(x, y, update~)
  let implementation : &InterpolationImpl = concrete
  Interpolation::new(implementation=Some(implementation))
}

///|
/// Forward-flat interpolation factory and traits.
pub struct ForwardFlat(Unit)

///|
pub const FORWARD_FLAT_GLOBAL : Bool = false

///|
pub const FORWARD_FLAT_REQUIRED_POINTS : Int32 = 2

///|
pub fn ForwardFlat::interpolate(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  ForwardFlatInterpolation::new(x, y, update~)
}
