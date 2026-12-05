// Ported from QuantLib v1.44 ql/math/integrals/expsinhintegral.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Klaus Spanderen

///|
/// Double-exponential quadrature over a half-infinite interval.
pub struct ExpSinhIntegral {
  priv state : IntegratorBase
  priv relative_tolerance : Double
  priv max_refinements : @base.Size
}

///|
/// The relative tolerance is applied to an estimate of the integral's L1 norm.
pub fn ExpSinhIntegral::new(
  relative_tolerance~ : Double = @base.QL_EPSILON.sqrt(),
  max_refinements~ : @base.Size = 9,
) -> ExpSinhIntegral raise @base.QlError {
  {
    state: IntegratorBase::new(@base.QL_MAX_REAL, @base.null()),
    relative_tolerance,
    max_refinements,
  }
}

///|
/// Integrates over [0, +∞) and resets the evaluation count before sampling.
pub fn ExpSinhIntegral::integrate(
  self : ExpSinhIntegral,
  f : (Double) -> Double raise,
) -> Double raise {
  self.state.set_number_of_evaluations(0)
  self.integrate_half_line(f)
}

///|
pub impl Integrator for ExpSinhIntegral with fn base(self) {
  self.state
}

///|
pub impl Integrator for ExpSinhIntegral with fn integrate(self, f, a, b) {
  // Boost accepts the finite extrema as infinity sentinels.
  let left_infinite = a <= @base.QL_MIN_REAL && b < @base.QL_MAX_REAL
  let right_infinite = a > @base.QL_MIN_REAL && b >= @base.QL_MAX_REAL
  @base.ql_require(
    (left_infinite && b.is_finite()) || (right_infinite && a.is_finite()),
    "exp-sinh quadrature requires a half-infinite interval",
  )
  if left_infinite {
    self.integrate_half_line(t => f(b - t))
  } else if a == 0.0 {
    self.integrate_half_line(f)
  } else {
    self.integrate_half_line(t => f(a + t))
  }
}

///|
fn ExpSinhIntegral::integrate_half_line(
  self : ExpSinhIntegral,
  f : (Double) -> Double raise,
) -> Double raise {
  let sample : (Double) -> Double raise = fn(x) raise {
    self.state.increase_number_of_evaluations(1)
    f(x)
  }
  let (initial_value, initial_norm) = exp_sinh_sum(sample, 1.0, 0.0)
  let mut value = initial_value
  let mut norm = initial_norm
  let mut step = 1.0
  let mut error = 0.0
  // The first refinement supplies the error estimate. Later refinements
  // reuse the preceding rule and evaluate only the intervening nodes.
  for _ in 0..<self.max_refinements.max(1) {
    let midpoints = step * 0.5
    let (added_value, added_norm) = exp_sinh_sum(sample, step, midpoints)
    let refined_value = (value + added_value) * 0.5
    norm = (norm + added_norm) * 0.5
    error = (refined_value - value).abs()
    value = refined_value
    step = midpoints
    if !norm.is_finite() {
      return @base.ql_fail("non-finite integral in exp-sinh quadrature")
    }
    if error <= self.relative_tolerance * norm {
      break
    }
  }
  self.state.set_absolute_error(error)
  value
}

///|
let exp_sinh_min_t : Double = @core_math.asinh(
  @core_math.ln(@base.QL_MIN_POSITIVE_REAL) / @base.M_PI_2,
)

///|
let exp_sinh_max_t : Double = @core_math.asinh(
  @core_math.ln(@base.QL_MAX_REAL) / @base.M_PI_2,
)

///|
fn exp_sinh_sum(
  sample : (Double) -> Double raise,
  step : Double,
  offset : Double,
) -> (Double, Double) raise {
  let first = @double.ceil((exp_sinh_min_t - offset) / step) * step + offset
  let mut value = 0.0
  let mut norm = 0.0
  // x(t) = exp((π/2) sinh(t)) maps the real line to (0, +∞).
  for t = first; t < exp_sinh_max_t; t = t + step {
    let x = @core_math.exp(@base.M_PI_2 * @core_math.sinh(t))
    // Scale the Jacobian by the mesh spacing before summing the samples.
    let scaled_jacobian = step * @base.M_PI_2 * @core_math.cosh(t)
    let term = sample(x) * x * scaled_jacobian
    value += term
    norm += term.abs()
  }
  (value, norm)
}
