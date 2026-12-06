// Ported from QuantLib v1.44 ql/math/ode/fractionaladams.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Colin Alberts

///|
/// Fractional Adams–Bashforth–Moulton solver for Caputo initial-value problems.
pub struct FractionalAdams {
  priv alpha : Double
}

///|
pub fn FractionalAdams::new(
  alpha : Double,
) -> FractionalAdams raise @base.QlError {
  @base.ql_require(
    alpha > 0.0 && alpha <= 1.0,
    "fractional order alpha (\{alpha}) must be in (0, 1]",
  )
  { alpha, }
}

///|
/// Return solution values at all points of the uniform grid, including `y0`.
pub fn[T : OdeValue] FractionalAdams::solve(
  self : FractionalAdams,
  ode : OdeFct1d[T],
  y0 : T,
  t_max : Double,
  steps : Int32,
) -> Array[T] raise {
  @base.ql_require(t_max > 0.0, "tMax (\{t_max}) must be positive")
  @base.ql_require(steps > 0, "at least one step required")

  let alpha = self.alpha
  let dt = t_max / steps.to_double()
  let dt_alpha = @math.pow(dt, alpha)
  let gamma1 = @distributions.GammaFunction::new().value(alpha + 1.0)
  let gamma2 = @distributions.GammaFunction::new().value(alpha + 2.0)

  let alpha_powers = FixedArray::makei(steps + 2, k => {
    @math.pow(k.to_double(), alpha)
  })
  let alpha_plus_one_powers = FixedArray::makei(steps + 2, k => {
    alpha_powers[k] * k.to_double()
  })
  let predictor_weights = FixedArray::makei(steps, k => {
    alpha_powers[k + 1] - alpha_powers[k]
  })
  let corrector_weights = FixedArray::makei(steps, k => {
    alpha_plus_one_powers[k + 2] +
    alpha_plus_one_powers[k] -
    2.0 * alpha_plus_one_powers[k + 1]
  })

  let y = Array(capacity=steps + 1)
  let f = Array(capacity=steps + 1)
  y.push(y0)
  // The callback may reuse a mutable output buffer. Keep each grid derivative
  // independent, as std::vector<T> does at each assignment in the C++ scheme.
  f.push(OdeValue::copy(ode(0.0, y0)))

  for n in 0..<steps {
    let t_next = (n + 1).to_double() * dt
    let a0 = alpha_plus_one_powers[n] -
      (n.to_double() - alpha) * alpha_powers[n + 1]
    let mut predictor_sum = T::scale(f[0], predictor_weights[n])
    let mut corrector_sum = T::scale(f[0], a0)
    for j in 1..<=n {
      let fj = f[j]
      predictor_sum = predictor_sum + T::scale(fj, predictor_weights[n - j])
      corrector_sum = corrector_sum + T::scale(fj, corrector_weights[n - j])
    }
    let predicted = y0 + T::scale(predictor_sum, dt_alpha / gamma1)
    corrector_sum = corrector_sum + ode(t_next, predicted)
    let corrected = y0 + T::scale(corrector_sum, dt_alpha / gamma2)
    y.push(corrected)
    f.push(OdeValue::copy(ode(t_next, corrected)))
  }
  y
}

///|
/// Reusable product-trapezoidal weights for a fixed order and grid size.
pub struct RiemannLiouvilleWeights {
  priv alpha_ : Double
  priv gamma : Double
  priv weights : FixedArray[Double]
}

///|
pub fn RiemannLiouvilleWeights::new(
  alpha : Double,
  steps : Int32,
) -> RiemannLiouvilleWeights raise @base.QlError {
  @base.ql_require(
    alpha >= 0.0,
    "integration order alpha (\{alpha}) must be non-negative",
  )
  @base.ql_require(steps > 0, "at least one grid step required")
  let gamma = @distributions.GammaFunction::new().value(alpha + 2.0)
  let powers = FixedArray::makei(steps + 2, m => {
    @math.pow(m.to_double(), alpha + 1.0)
  })
  let weights = FixedArray::make(steps, 0.0)
  weights[0] = powers[steps - 1] -
    ((steps - 1).to_double() - alpha) * @math.pow(steps.to_double(), alpha)
  for j in 1..<steps {
    let k = steps - j
    weights[j] = powers[k + 1] + powers[k - 1] - 2.0 * powers[k]
  }
  { alpha_: alpha, gamma, weights, }
}

///|
pub fn RiemannLiouvilleWeights::alpha(self : RiemannLiouvilleWeights) -> Double {
  self.alpha_
}

///|
/// Integrate uniform grid values with spacing `dt` up to the last grid point.
pub fn[T : OdeValue] RiemannLiouvilleWeights::integrate(
  self : RiemannLiouvilleWeights,
  y : ArrayView[T],
  dt : Double,
) -> T raise @base.QlError {
  let steps = self.weights.length()
  let expected = steps + 1
  @base.ql_require(
    y.length() == expected,
    "grid size (\{y.length()}) does not match the weights (\{expected} values expected)",
  )
  @base.ql_require(dt > 0.0, "grid spacing dt (\{dt}) must be positive")
  let mut sum = T::zero()
  for j in 0..<steps {
    sum = sum + T::scale(y[j], self.weights[j])
  }
  // The last grid value has weight exactly one.
  sum = sum + y[steps]
  T::scale(sum, @math.pow(dt, self.alpha_) / self.gamma)
}

///|
/// Integrate the piecewise linear interpolant of `y` against the fractional kernel.
pub fn[T : OdeValue] riemann_liouville_integral(
  y : ArrayView[T],
  alpha : Double,
  dt : Double,
) -> T raise @base.QlError {
  @base.ql_require(
    alpha >= 0.0,
    "integration order alpha (\{alpha}) must be non-negative",
  )
  @base.ql_require(y.length() >= 2, "at least two grid values required")
  @base.ql_require(dt > 0.0, "grid spacing dt (\{dt}) must be positive")
  RiemannLiouvilleWeights::new(alpha, y.length() - 1).integrate(y, dt)
}
