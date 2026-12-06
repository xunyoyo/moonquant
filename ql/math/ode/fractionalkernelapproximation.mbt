// Ported from QuantLib v1.44 ql/math/ode/fractionalkernelapproximation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Colin Alberts

///|
// (exp(y) - 1) / y, with its continuous value at zero.
fn expm1_over_x(y : Double) -> Double {
  if y.abs() < 1.0e-8 {
    1.0 + 0.5 * y
  } else {
    @math.expm1(y) / y
  }
}

///|
// Gamma reflection formula with b = 1 - alpha.
fn fractional_kernel_norm(b : Double) -> Double {
  let y = @base.M_PI * b
  if y.abs() < 1.0e-8 {
    1.0 - y * y / 6.0
  } else {
    @math.sin(y) / y
  }
}

///|
/// Sum-of-exponentials approximation of the fractional power-law kernel.
pub struct FractionalKernelApproximation {
  priv weights_ : @linear_algebra.QlArray
  priv rates_ : @linear_algebra.QlArray
}

///|
pub fn FractionalKernelApproximation::new(
  alpha : Double,
  n : Int32,
  t_max : Double,
) -> FractionalKernelApproximation raise @base.QlError {
  @base.ql_require(t_max > 0.0, "tMax (\{t_max}) must be positive")
  @base.ql_require(n > 0, "at least one factor required")
  let eta_lo = 1.0 / (n.to_double().sqrt() * t_max)
  let eta_hi = 4.0 * @math.pow(n.to_double(), 2.5) / t_max
  @base.ql_require(
    alpha > 0.0 && alpha <= 1.0,
    "fractional order alpha (\{alpha}) must be in (0, 1]",
  )
  @base.ql_require(
    eta_lo > 0.0 && eta_hi >= eta_lo,
    "partition endpoints (\{eta_lo}, \{eta_hi}) must satisfy 0 < etaLo <= etaHi",
  )
  let b = 1.0 - alpha
  let norm = fractional_kernel_norm(b)
  let weights_ = @linear_algebra.QlArray::new(n)
  let rates_ = @linear_algebra.QlArray::new(n)

  // The one-factor partition puts the entire mass on [0, eta_hi].
  let eta1 = if n == 1 { eta_hi } else { eta_lo }
  weights_[0] = @math.pow(eta1, b) * norm
  rates_[0] = b / (1.0 + b) * eta1
  if n == 1 {
    return { weights_, rates_, }
  }

  let dl = @math.ln(eta_hi / eta_lo) / (n - 1).to_double()
  let r = @math.exp(dl)
  // expm1 keeps the weights and barycentres stable as alpha approaches one.
  let weight_factor = @math.expm1(b * dl) * norm
  let rate_factor = expm1_over_x((1.0 + b) * dl) / expm1_over_x(b * dl)
  let mut eta = eta1
  for i in 1..<n {
    weights_[i] = @math.pow(eta, b) * weight_factor
    rates_[i] = eta * rate_factor
    eta *= r
  }
  { weights_, rates_, }
}

///|
/// Return a copy of the exponential weights (K0033).
pub fn FractionalKernelApproximation::weights(
  self : FractionalKernelApproximation,
) -> @linear_algebra.QlArray {
  self.weights_.copy()
}

///|
/// Return a copy of the mean-reversion rates (K0033).
pub fn FractionalKernelApproximation::rates(
  self : FractionalKernelApproximation,
) -> @linear_algebra.QlArray {
  self.rates_.copy()
}

///|
pub fn FractionalKernelApproximation::size(
  self : FractionalKernelApproximation,
) -> Int32 {
  self.weights_.length()
}

///|
/// Evaluate the weighted sum of decaying exponentials at `t`.
pub fn FractionalKernelApproximation::evaluate(
  self : FractionalKernelApproximation,
  t : Double,
) -> Double {
  let mut value = 0.0
  for i in 0..<self.size() {
    value += self.weights_[i] * @math.exp(-self.rates_[i] * t)
  }
  value
}
