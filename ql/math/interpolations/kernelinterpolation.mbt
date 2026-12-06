// Ported from QuantLib v1.44 ql/math/interpolations/kernelinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dimitri Reiswich

///|
pub struct KernelInterpolation {
  priv base : TemplateImpl
  priv epsilon : Double
  priv kernel : (Double) -> Double raise
  priv mut alpha : @linear_algebra.QlArray
  priv extrapolator : Extrapolator
}

///|
pub fn KernelInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  kernel : (Double) -> Double raise,
  epsilon~ : Double = 1.0e-7,
) -> KernelInterpolation raise {
  let base = TemplateImpl::new(x, y)
  let self = {
    base,
    epsilon,
    kernel,
    alpha: @linear_algebra.QlArray::new(base.sample_count),
    extrapolator: Extrapolator::new(),
  }
  self.update()
  self
}

///|
fn KernelInterpolation::kernel_abs(
  self : KernelInterpolation,
  x : Double,
  y : Double,
) -> Double raise {
  (self.kernel)((x - y).abs())
}

///|
fn KernelInterpolation::gamma(
  self : KernelInterpolation,
  x : Double,
) -> Double raise {
  let mut sum = 0.0
  for i in 0..<self.base.sample_count {
    sum += self.kernel_abs(x, self.base.x[i])
  }
  sum
}

///|
pub fn KernelInterpolation::update(self : KernelInterpolation) -> Unit raise {
  let count = self.base.sample_count
  let matrix = @linear_algebra.Matrix::new(count, count)
  let ordinates = @linear_algebra.QlArray::new(count)
  for row in 0..<count {
    ordinates[row] = self.base.y[row]
    let x = self.base.x[row]
    let inverse_gamma = 1.0 / self.gamma(x)
    for column in 0..<count {
      matrix[(row, column)] = self.kernel_abs(x, self.base.x[column]) *
        inverse_gamma
    }
  }
  // QuantLib publishes the QR solution before checking the residual.
  self.alpha = @linear_algebra.qrSolve(matrix, ordinates)
  let fitted = matrix.mul_vector(self.alpha)
  for i in 0..<count {
    @base.ql_require(
      (fitted[i] - ordinates[i]).abs() < self.epsilon,
      "Inversion failed in 1d kernel interpolation",
    )
  }
}

///|
pub fn KernelInterpolation::x_min(self : KernelInterpolation) -> Double {
  self.base.x_min()
}

///|
pub fn KernelInterpolation::x_max(self : KernelInterpolation) -> Double {
  self.base.x_max()
}

///|
pub fn KernelInterpolation::x_values(
  self : KernelInterpolation,
) -> Array[Double] {
  self.base.x_values()
}

///|
pub fn KernelInterpolation::y_values(
  self : KernelInterpolation,
) -> Array[Double] {
  self.base.y_values()
}

///|
pub fn KernelInterpolation::is_in_range(
  self : KernelInterpolation,
  x : Double,
) -> Bool {
  self.base.is_in_range(x)
}

///|
fn KernelInterpolation::check_range(
  self : KernelInterpolation,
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
pub fn KernelInterpolation::value(
  self : KernelInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.check_range(x, allow_extrapolation)
  let mut sum = 0.0
  for i in 0..<self.base.sample_count {
    sum += self.alpha[i] * self.kernel_abs(x, self.base.x[i])
  }
  sum / self.gamma(x)
}

///|
pub fn KernelInterpolation::call(
  self : KernelInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.value(x, allow_extrapolation~)
}

///|
pub fn KernelInterpolation::primitive(
  self : KernelInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.check_range(x, allow_extrapolation)
  @base.ql_fail(
    "Primitive calculation not implemented for kernel interpolation",
  )
}

///|
pub fn KernelInterpolation::derivative(
  self : KernelInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.check_range(x, allow_extrapolation)
  @base.ql_fail(
    "First derivative calculation not implemented for kernel interpolation",
  )
}

///|
pub fn KernelInterpolation::second_derivative(
  self : KernelInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.check_range(x, allow_extrapolation)
  @base.ql_fail(
    "Second derivative calculation not implemented for kernel interpolation",
  )
}

///|
pub fn KernelInterpolation::enable_extrapolation(
  self : KernelInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.extrapolator.enable_extrapolation(enabled~)
}

///|
pub fn KernelInterpolation::disable_extrapolation(
  self : KernelInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.extrapolator.disable_extrapolation(disabled~)
}

///|
pub fn KernelInterpolation::allows_extrapolation(
  self : KernelInterpolation,
) -> Bool {
  self.extrapolator.allows_extrapolation()
}
