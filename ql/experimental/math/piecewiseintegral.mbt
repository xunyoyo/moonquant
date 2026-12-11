// Ported from QuantLib v1.44 ql/experimental/math/piecewiseintegral.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/piecewiseintegral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Peter Caspers

///|
pub struct PiecewiseIntegral {
  priv base_ : @integrals.IntegratorBase
  priv integrator : &@integrals.Integrator
  priv critical_points : Array[Double]
  priv eps : Double
}

///|
pub fn PiecewiseIntegral::new(
  integrator : &@integrals.Integrator,
  critical_points : ArrayView[Double],
  avoid_critical_points? : Bool,
) -> PiecewiseIntegral raise @base.QlError {
  let sorted = critical_points.to_owned()
  sorted.sort()
  let points : Array[Double] = []
  for point in sorted {
    if points.is_empty() ||
      !@ql_math.close_enough(points[points.length() - 1], point) {
      points.push(point)
    }
  }
  let avoid = match avoid_critical_points {
    Some(v) => v
    None => true
  }
  {
    base_: @integrals.IntegratorBase::new(1.0, 1),
    integrator,
    critical_points: points,
    eps: if avoid {
      1.0 + @base.QL_EPSILON
    } else {
      1.0
    },
  }
}

///|
pub impl @integrals.Integrator for PiecewiseIntegral with fn base(self) {
  self.base_
}

///|
fn PiecewiseIntegral::piece_integrate(
  self : PiecewiseIntegral,
  f : (Double) -> Double raise,
  a : Double,
  b : Double,
) -> Double raise {
  if @ql_math.close_enough(a, b) {
    return 0.0
  }
  self.integrator.call(f, a, b)
}

///|
pub impl @integrals.Integrator for PiecewiseIntegral with fn integrate(
  self,
  f,
  a,
  b,
) {
  let n = self.critical_points.length()
  let mut a0 = 0
  while a0 < n && self.critical_points[a0] < a {
    a0 += 1
  }
  let mut b0 = 0
  while b0 < n && self.critical_points[b0] < b {
    b0 += 1
  }
  if a0 == n {
    let mut scale = 1.0
    if n > 0 && @ql_math.close_enough(a, self.critical_points[n - 1]) {
      scale = self.eps
    }
    return self.piece_integrate(f, a * scale, b)
  }
  let mut result = 0.0
  if !@ql_math.close_enough(a, self.critical_points[a0]) {
    result += self.piece_integrate(
      f,
      a,
      (self.critical_points[a0] / self.eps).min(b),
    )
  }
  if b0 == n {
    b0 -= 1
    if !@ql_math.close_enough(self.critical_points[b0], b) {
      result += self.piece_integrate(f, self.critical_points[b0] * self.eps, b)
    }
  }
  let mut index = a0
  while index < b0 {
    result += self.piece_integrate(
      f,
      self.critical_points[index] * self.eps,
      (self.critical_points[index + 1] / self.eps).min(b),
    )
    index += 1
  }
  result
}
