// Ported from QuantLib v1.44 ql/math/integrals/tanhsinhintegral.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Klaus Spanderen

///|
/// Double-exponential quadrature with a relative tolerance on the integral's
/// estimated L1 norm.
pub struct TanhSinhIntegral {
  priv state : IntegratorBase
  priv relative_tolerance : Double
  priv max_refinements : @base.Size
  priv min_complement : Double
}

///|
/// `min_complement` limits the approach to the endpoints of the transformed
/// interval. Infinite bounds can be specified with infinities or QuantLib's
/// finite extrema.
pub fn TanhSinhIntegral::new(
  relative_tolerance~ : Double = @base.QL_EPSILON.sqrt(),
  max_refinements~ : @base.Size = 15,
  min_complement~ : Double = @base.QL_MIN_POSITIVE_REAL * 4.0,
) -> TanhSinhIntegral raise @base.QlError {
  {
    state: IntegratorBase::new(@base.QL_MAX_REAL, @base.null()),
    relative_tolerance,
    max_refinements,
    min_complement,
  }
}

///|
pub impl Integrator for TanhSinhIntegral with fn base(self) {
  self.state
}

///|
pub impl Integrator for TanhSinhIntegral with fn integrate(self, f, a, b) {
  @base.ql_require(!a.is_nan() && !b.is_nan(), "invalid tanh-sinh bounds")
  if a == b {
    return 0.0
  }
  let (lower, upper, sign) = if a < b { (a, b, 1.0) } else { (b, a, -1.0) }
  let sample : (Double) -> Double raise = fn(x) raise {
    self.state.increase_number_of_evaluations(1)
    f(x)
  }
  let left_infinite = lower <= @base.QL_MIN_REAL
  let right_infinite = upper >= @base.QL_MAX_REAL
  let width = upper - lower
  let half_width = if width.is_finite() {
    width * 0.5
  } else {
    upper * 0.5 - lower * 0.5
  }
  let midpoint = lower + half_width
  let weighted : (Double, Double, Double) -> Double raise = fn(
    node,
    complement,
    weight,
  ) raise {
    if left_infinite && right_infinite {
      // x = y / (1 - y²), where complement = 1 - |y|.
      let one_plus_abs = 2.0 - complement
      let denominator = one_plus_abs * complement
      let x = node / denominator
      if x.is_finite() {
        sample(x) / denominator * (weight / denominator) * (1.0 + node * node)
      } else {
        0.0
      }
    } else if left_infinite || right_infinite {
      let y = if right_infinite { node } else { -node }
      let (numerator, denominator) = if y < 0.0 {
        (complement, 2.0 - complement)
      } else {
        (2.0 - complement, complement)
      }
      let distance = numerator / denominator
      let x = if right_infinite { lower + distance } else { upper - distance }
      let endpoint = if right_infinite { lower } else { upper }
      if x.is_finite() && x != endpoint {
        sample(x) / denominator * (weight / denominator) * 2.0
      } else {
        0.0
      }
    } else {
      let x = if node.abs() < 0.5 {
        midpoint + half_width * node
      } else if node < 0.0 {
        lower + half_width * complement
      } else {
        upper - half_width * complement
      }
      if lower < x && x < upper {
        sample(x) * weight
      } else {
        0.0
      }
    }
  }
  if !left_infinite &&
    !right_infinite &&
    !(lower < midpoint && midpoint < upper) {
    return @base.ql_fail("tanh-sinh interval has no representable midpoint")
  }
  let min_complement = self.min_complement.max(@base.QL_MIN_POSITIVE_REAL)
  let center = weighted(0.0, 1.0, @base.M_PI_2)
  let (initial_value, initial_norm) = tanh_sinh_sum(
    weighted, 1.0, 1.0, min_complement,
  )
  let mut value = center + initial_value
  let mut norm = center.abs() + initial_norm
  let mut error = 0.0
  let mut step = 1.0
  for refinement in 0..<self.max_refinements.max(1) {
    // On the finer mesh only the nodes between the previous ones are new.
    let half_step = step * 0.5
    let (added_value, added_norm) = tanh_sinh_sum(
      weighted, step, half_step, min_complement,
    )
    let refined = value * 0.5 + added_value
    norm = norm * 0.5 + added_norm
    error = (refined - value).abs()
    value = refined
    step = half_step
    if !norm.is_finite() {
      return @base.ql_fail("non-finite integral in tanh-sinh quadrature")
    }
    // Boost checks tolerance starting with the fourth refinement (step 1/16).
    if refinement >= 3 && error <= self.relative_tolerance * norm {
      break
    }
  }
  // For a finite interval Boost reports the error on [-1, 1] and scales
  // the returned integral by the half-width.
  self.state.set_absolute_error(error)
  let integral = if left_infinite || right_infinite {
    value
  } else {
    value * half_width
  }
  sign * integral
}

///|
fn tanh_sinh_sum(
  weighted : (Double, Double, Double) -> Double raise,
  spacing : Double,
  step : Double,
  min_complement : Double,
) -> (Double, Double) raise {
  let mut sum = 0.0
  let mut norm = 0.0
  for t = step; ; t = t + spacing {
    // y = tanh(u), u = (π/2) sinh(t). Evaluate 1 - y directly
    // so nodes near the endpoints retain their distance after y rounds to 1.
    let u = @base.M_PI_2 * @core_math.sinh(t)
    let decay = @core_math.exp(-2.0 * u)
    let denominator = 1.0 + decay
    let complement = 2.0 * decay / denominator
    if complement < min_complement {
      break
    }
    let node = -@core_math.expm1(-2.0 * u) / denominator
    let weight = decay *
      (4.0 * @base.M_PI_2 * @core_math.cosh(t) * step) /
      (denominator * denominator)
    let right = weighted(node, complement, weight)
    let left = weighted(-node, complement, weight)
    sum += right + left
    norm += right.abs() + left.abs()
  }
  (sum, norm)
}
