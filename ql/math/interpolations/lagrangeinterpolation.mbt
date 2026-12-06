// Ported from QuantLib v1.44 ql/math/interpolations/lagrangeinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
priv struct LagrangeInterpolationImpl {
  base : TemplateImpl
  weights : Array[Double]
}

///|
pub struct LagrangeInterpolation {
  priv interpolation : Interpolation
  priv implementation : LagrangeInterpolationImpl
}

///|
/// Evaluates the source polynomial with a replacement set of ordinates.
/// The source owns the grid and weights, so its updates apply here as well.
pub struct UpdatedYInterpolation {
  priv implementation : LagrangeInterpolationImpl
  priv y : ArrayView[Double]
}

///|
pub fn LagrangeInterpolation::new(
  x : Array[Double],
  y : Array[Double],
) -> LagrangeInterpolation raise @base.QlError {
  let base = TemplateImpl::new(x, y)
  let implementation = { base, weights: Array::make(base.sample_count, 0.0), }
  let impl_ref : &InterpolationImpl = implementation
  let interpolation = Interpolation::new(implementation=Some(impl_ref))
  interpolation.update()
  { interpolation, implementation, }
}

///|
pub fn UpdatedYInterpolation::new(
  source : LagrangeInterpolation,
  y : ArrayView[Double],
) -> UpdatedYInterpolation raise @base.QlError {
  let implementation = source.implementation
  @base.ql_require(
    y.length() >= implementation.base.sample_count,
    "not enough y values",
  )
  { implementation, y, }
}

///|
pub fn UpdatedYInterpolation::updated_value(
  self : UpdatedYInterpolation,
  x : Double,
) -> Double {
  self.implementation.evaluate(self.y, x)
}

///|
/// Evaluates the polynomial with replacement ordinates, with no range check.
pub fn LagrangeInterpolation::value(
  self : LagrangeInterpolation,
  y : ArrayView[Double],
  x : Double,
) -> Double raise @base.QlError {
  UpdatedYInterpolation::new(self, y).updated_value(x)
}

///|
pub fn LagrangeInterpolation::as_interpolation(
  self : LagrangeInterpolation,
) -> Interpolation {
  self.interpolation
}

///|
fn LagrangeInterpolationImpl::evaluate(
  self : LagrangeInterpolationImpl,
  y : ArrayView[Double],
  x : Double,
) -> Double {
  let axis = self.base.x
  let count = self.base.sample_count
  let epsilon = 10.0 * @base.QL_EPSILON * x.abs()
  let lower = x - epsilon
  let node = for low = 0, high = count; low < high; {
    let middle = low + (high - low) / 2
    if axis[middle] < lower {
      continue middle + 1, high
    }
    continue low, middle
  } nobreak {
    low
  }
  if node < count && axis[node] - x < epsilon {
    return y[node]
  }
  let mut numerator = 0.0
  let mut denominator = 0.0
  for i in 0..<count {
    let alpha = self.weights[i] / (x - axis[i])
    numerator += alpha * y[i]
    denominator += alpha
  }
  numerator / denominator
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn update(self) {
  let x = self.base.x
  let count = self.base.sample_count
  let scale = 4.0 / (x[count - 1] - x[0])
  for i in 0..<count {
    let mut product = 1.0
    for j in 0..<count {
      if i != j {
        product *= scale * (x[i] - x[j])
      }
    }
    self.weights[i] = 1.0 / product
  }
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn x_min(self) {
  self.base.x_min()
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn x_max(self) {
  self.base.x_max()
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn x_values(self) {
  self.base.x_values()
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn y_values(self) {
  self.base.y_values()
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn is_in_range(
  self,
  x,
) {
  self.base.is_in_range(x)
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn value(self, x) {
  self.evaluate(self.base.y, x)
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn derivative(self, x) {
  let axis = self.base.x
  let y = self.base.y
  let count = self.base.sample_count
  let mut numerator = 0.0
  let mut denominator = 0.0
  let mut numerator_derivative = 0.0
  let mut denominator_derivative = 0.0
  for i in 0..<count {
    if @math.close_enough(x, axis[i]) {
      let mut sum = 0.0
      for j in 0..<count {
        if i != j {
          sum += self.weights[j] / (x - axis[j]) * (y[j] - y[i])
        }
      }
      return sum / self.weights[i]
    }
    let alpha = self.weights[i] / (x - axis[i])
    let alpha_derivative = -alpha / (x - axis[i])
    numerator += alpha * y[i]
    denominator += alpha
    numerator_derivative += alpha_derivative * y[i]
    denominator_derivative += alpha_derivative
  }
  (numerator_derivative * denominator - numerator * denominator_derivative) /
  (denominator * denominator)
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn primitive(_, _) {
  @base.ql_fail("LagrangeInterpolation primitive is not implemented")
}

///|
impl InterpolationImpl for LagrangeInterpolationImpl with fn second_derivative(
  _,
  _,
) {
  @base.ql_fail("LagrangeInterpolation secondDerivative is not implemented")
}

///|
pub fn LagrangeInterpolation::call(
  self : LagrangeInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(x, allow_extrapolation~)
}

///|
pub fn LagrangeInterpolation::primitive(
  self : LagrangeInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(x, allow_extrapolation~)
}

///|
pub fn LagrangeInterpolation::derivative(
  self : LagrangeInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(x, allow_extrapolation~)
}

///|
pub fn LagrangeInterpolation::second_derivative(
  self : LagrangeInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(x, allow_extrapolation~)
}

///|
pub fn LagrangeInterpolation::x_min(
  self : LagrangeInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_min()
}

///|
pub fn LagrangeInterpolation::x_max(
  self : LagrangeInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_max()
}

///|
pub fn LagrangeInterpolation::x_values(
  self : LagrangeInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.x_values()
}

///|
pub fn LagrangeInterpolation::y_values(
  self : LagrangeInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.y_values()
}

///|
pub fn LagrangeInterpolation::is_in_range(
  self : LagrangeInterpolation,
  x : Double,
) -> Bool raise @base.QlError {
  self.interpolation.is_in_range(x)
}

///|
pub fn LagrangeInterpolation::update(
  self : LagrangeInterpolation,
) -> Unit raise @base.QlError {
  self.interpolation.update()
}

///|
pub fn LagrangeInterpolation::enable_extrapolation(
  self : LagrangeInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation.enable_extrapolation(enabled~)
}

///|
pub fn LagrangeInterpolation::disable_extrapolation(
  self : LagrangeInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation.disable_extrapolation(disabled~)
}

///|
pub fn LagrangeInterpolation::allows_extrapolation(
  self : LagrangeInterpolation,
) -> Bool {
  self.interpolation.allows_extrapolation()
}

///|
pub fn LagrangeInterpolation::empty(self : LagrangeInterpolation) -> Bool {
  self.interpolation.empty()
}
