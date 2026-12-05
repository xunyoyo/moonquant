// Ported from QuantLib v1.44 ql/math/integrals/filonintegral.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/filonintegral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Klaus Spanderen

///|
/// Oscillatory factor for Filon's method. Corresponds to FilonIntegral::Type.
pub(all) enum FilonIntegralType {
  Sine
  Cosine
}

///|
/// Filon integration of a function times sin(t*x) or cos(t*x).
pub struct FilonIntegral {
  priv state : IntegratorBase
  priv kind : FilonIntegralType
  priv frequency : Double
  priv half_intervals : @base.Size
}

///|
pub fn FilonIntegral::new(
  kind : FilonIntegralType,
  frequency : Double,
  intervals : @base.Size,
) -> FilonIntegral raise @base.QlError {
  let state = IntegratorBase::new(@base.null(), intervals + 1)
  @base.ql_require((intervals & 1) == 0, "number of intervals must be even")
  { state, kind, frequency, half_intervals: intervals / 2, }
}

///|
pub impl Integrator for FilonIntegral with fn base(self) {
  self.state
}

///|
pub impl Integrator for FilonIntegral with fn integrate(self, f, a, b) {
  let n = self.half_intervals
  let last = 2 * n
  let h = (b - a) / last.to_double()
  let x = @linear_algebra.QlArray::new(last + 1, fill=a, increment=h)
  let t = self.frequency
  let theta = t * h
  let theta2 = theta * theta
  let theta3 = theta2 * theta
  let sin_theta = @core_math.sin(theta)
  let cos_theta = @core_math.cos(theta)
  let sin_twice_theta = @core_math.sin(2.0 * theta)
  let alpha = 1.0 / theta +
    sin_twice_theta / (2.0 * theta2) -
    2.0 * (sin_theta * sin_theta) / theta3
  let beta = 2.0 *
    ((1.0 + cos_theta * cos_theta) / theta2 - sin_twice_theta / theta3)
  let gamma = 4.0 * (sin_theta / theta3 - cos_theta / theta2)

  let v = @linear_algebra.QlArray::new(x.length())
  for i in 0..<x.length() {
    v[i] = f(x[i])
  }

  let (f1, f2, sign) = match self.kind {
    Cosine => (@core_math.sin, @core_math.cos, 1.0)
    Sine => (@core_math.cos, @core_math.sin, -1.0)
  }
  let mut odd = 0.0
  let mut even = v[0] * f2(t * a) -
    0.5 * (v[last] * f2(t * b) + v[0] * f2(t * a))
  for i in 1..<=n {
    even += v[2 * i] * f2(t * x[2 * i])
    odd += v[2 * i - 1] * f2(t * x[2 * i - 1])
  }
  h *
  (
    alpha * (v[last] * f1(t * x[last]) - v[0] * f1(t * x[0])) * sign +
    beta * even +
    gamma * odd
  )
}
