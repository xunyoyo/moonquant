// Ported from QuantLib v1.44 ql/math/interpolations/flatextrapolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Junjie Guo

///|
/// Operations of the interpolation held by a flat extrapolator.
/// Kernels can raise their own errors through these operations.
pub(open) trait FlatExtrapolationSource {
  fn update(Self) -> Unit raise
  fn x_min(Self) -> Double raise @base.QlError
  fn x_max(Self) -> Double raise @base.QlError
  fn x_values(Self) -> Array[Double] raise @base.QlError
  fn y_values(Self) -> Array[Double] raise @base.QlError
  fn is_in_range(Self, Double) -> Bool raise @base.QlError
  fn value(Self, Double) -> Double raise
  fn primitive(Self, Double) -> Double raise
  fn derivative(Self, Double) -> Double raise
  fn second_derivative(Self, Double) -> Double raise
}

///|
pub struct FlatExtrapolator {
  priv source : &FlatExtrapolationSource
  priv extrapolator : Extrapolator
}

///|
pub fn FlatExtrapolator::new(
  source : &FlatExtrapolationSource,
) -> FlatExtrapolator raise {
  source.update()
  { source, extrapolator: Extrapolator::new(), }
}

///|
fn FlatExtrapolator::check_range(
  self : FlatExtrapolator,
  x : Double,
  allow_extrapolation : Bool,
) -> Unit raise @base.QlError {
  if !(allow_extrapolation || self.allows_extrapolation() || self.is_in_range(x)) {
    @base.ql_require(
      false,
      "interpolation range is [\{self.x_min()}, \{self.x_max()}]: extrapolation at \{x} not allowed",
    )
  }
}

///|
fn FlatExtrapolator::bind(
  self : FlatExtrapolator,
  x : Double,
) -> Double raise @base.QlError {
  let low = self.x_min()
  let high = self.x_max()
  if x < low {
    low
  } else if x > high {
    high
  } else {
    x
  }
}

///|
pub fn FlatExtrapolator::call(
  self : FlatExtrapolator,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.check_range(x, allow_extrapolation)
  self.source.value(self.bind(x))
}

///|
pub fn FlatExtrapolator::primitive(
  self : FlatExtrapolator,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.check_range(x, allow_extrapolation)
  let low = self.x_min()
  if x < low {
    return self.source.primitive(low) + self.source.value(low) * (x - low)
  }
  let high = self.x_max()
  if x > high {
    return self.source.primitive(high) + self.source.value(high) * (x - high)
  }
  self.source.primitive(x)
}

///|
pub fn FlatExtrapolator::derivative(
  self : FlatExtrapolator,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.check_range(x, allow_extrapolation)
  if x < self.x_min() || x > self.x_max() {
    0.0
  } else {
    self.source.derivative(x)
  }
}

///|
pub fn FlatExtrapolator::second_derivative(
  self : FlatExtrapolator,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.check_range(x, allow_extrapolation)
  if x < self.x_min() || x > self.x_max() {
    0.0
  } else {
    self.source.second_derivative(x)
  }
}

///|
pub fn FlatExtrapolator::x_min(
  self : FlatExtrapolator,
) -> Double raise @base.QlError {
  self.source.x_min()
}

///|
pub fn FlatExtrapolator::x_max(
  self : FlatExtrapolator,
) -> Double raise @base.QlError {
  self.source.x_max()
}

///|
pub fn FlatExtrapolator::x_values(
  self : FlatExtrapolator,
) -> Array[Double] raise @base.QlError {
  self.source.x_values()
}

///|
pub fn FlatExtrapolator::y_values(
  self : FlatExtrapolator,
) -> Array[Double] raise @base.QlError {
  self.source.y_values()
}

///|
pub fn FlatExtrapolator::is_in_range(
  self : FlatExtrapolator,
  x : Double,
) -> Bool raise @base.QlError {
  self.source.is_in_range(x)
}

///|
pub fn FlatExtrapolator::update(self : FlatExtrapolator) -> Unit raise {
  self.source.update()
}

///|
pub fn FlatExtrapolator::enable_extrapolation(
  self : FlatExtrapolator,
  enabled~ : Bool = true,
) -> Unit {
  self.extrapolator.enable_extrapolation(enabled~)
}

///|
pub fn FlatExtrapolator::disable_extrapolation(
  self : FlatExtrapolator,
  disabled~ : Bool = true,
) -> Unit {
  self.extrapolator.disable_extrapolation(disabled~)
}

///|
pub fn FlatExtrapolator::allows_extrapolation(self : FlatExtrapolator) -> Bool {
  self.extrapolator.allows_extrapolation()
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn x_min(self) {
  self.x_min()
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn x_max(self) {
  self.x_max()
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn x_values(self) {
  self.x_values()
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn y_values(self) {
  self.y_values()
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn is_in_range(self, x) {
  self.is_in_range(x)
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn update(self) {
  self.update()
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn value(self, x) {
  self.call(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn primitive(self, x) {
  self.primitive(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn derivative(self, x) {
  self.derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for Interpolation with fn second_derivative(
  self,
  x,
) {
  self.second_derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn x_min(self) {
  self.x_min()
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn x_max(self) {
  self.x_max()
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn x_values(self) {
  self.x_values()
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn y_values(self) {
  self.y_values()
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn is_in_range(
  self,
  x,
) {
  self.is_in_range(x)
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn update(self) {
  self.update()
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn value(self, x) {
  self.call(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn primitive(
  self,
  x,
) {
  self.primitive(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn derivative(
  self,
  x,
) {
  self.derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for KernelInterpolation with fn second_derivative(
  self,
  x,
) {
  self.second_derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn x_min(self) {
  self.x_min()
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn x_max(self) {
  self.x_max()
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn x_values(
  self,
) {
  self.x_values()
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn y_values(
  self,
) {
  self.y_values()
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn is_in_range(
  self,
  x,
) {
  self.is_in_range(x)
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn update(self) {
  self.update()
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn value(
  self,
  x,
) {
  self.call(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn primitive(
  self,
  x,
) {
  self.primitive(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn derivative(
  self,
  x,
) {
  self.derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for LagrangeInterpolation with fn second_derivative(
  self,
  x,
) {
  self.second_derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn x_min(self) {
  self.x_min()
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn x_max(self) {
  self.x_max()
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn x_values(self) {
  self.x_values()
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn y_values(self) {
  self.y_values()
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn is_in_range(
  self,
  x,
) {
  self.is_in_range(x)
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn update(self) {
  self.update()
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn value(self, x) {
  self.call(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn primitive(self, x) {
  self.primitive(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn derivative(
  self,
  x,
) {
  self.derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for FlatExtrapolator with fn second_derivative(
  self,
  x,
) {
  self.second_derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn x_min(
  self,
) {
  self.x_min()
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn x_max(
  self,
) {
  self.x_max()
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn x_values(
  self,
) {
  self.x_values()
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn y_values(
  self,
) {
  self.y_values()
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn is_in_range(
  self,
  x,
) {
  self.is_in_range(x)
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn update(
  self,
) {
  self.update()
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn value(
  self,
  x,
) {
  self.call(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn primitive(
  self,
  x,
) {
  self.primitive(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn derivative(
  self,
  x,
) {
  self.derivative(x, allow_extrapolation=true)
}

///|
pub impl FlatExtrapolationSource for ConvexMonotoneInterpolation with fn second_derivative(
  self,
  x,
) {
  self.second_derivative(x, allow_extrapolation=true)
}
