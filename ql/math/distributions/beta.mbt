// Ported from QuantLib v1.44 ql/math/beta.hpp.
// Ported from QuantLib v1.44 ql/math/beta.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
pub fn beta_function(z : Double, w : Double) -> Double raise @base.QlError {
  @core_math.exp(
    GammaFunction::new().log_value(z) +
    GammaFunction::new().log_value(w) -
    GammaFunction::new().log_value(z + w),
  )
}

///|
pub fn beta_continued_fraction(
  a : Double,
  b : Double,
  x : Double,
  accuracy~ : Double = 1.0e-16,
  max_iteration~ : Int32 = 100,
) -> Double raise @base.QlError {
  let qab = a + b
  let qap = a + 1.0
  let qam = a - 1.0
  let mut c = 1.0
  let mut d = 1.0 - qab * x / qap
  if d.abs() < @base.QL_EPSILON {
    d = @base.QL_EPSILON
  }
  d = 1.0 / d
  let mut result = d
  for m = 1; m <= max_iteration; m = m + 1 {
    let m2 = 2 * m
    let m_real = m.to_double()
    let m2_real = m2.to_double()
    let mut aa = m_real * (b - m_real) * x / ((qam + m2_real) * (a + m2_real))
    d = 1.0 + aa * d
    if d.abs() < @base.QL_EPSILON {
      d = @base.QL_EPSILON
    }
    c = 1.0 + aa / c
    if c.abs() < @base.QL_EPSILON {
      c = @base.QL_EPSILON
    }
    d = 1.0 / d
    result *= d * c
    aa = -(a + m_real) * (qab + m_real) * x / ((a + m2_real) * (qap + m2_real))
    d = 1.0 + aa * d
    if d.abs() < @base.QL_EPSILON {
      d = @base.QL_EPSILON
    }
    c = 1.0 + aa / c
    if c.abs() < @base.QL_EPSILON {
      c = @base.QL_EPSILON
    }
    d = 1.0 / d
    let del = d * c
    result *= del
    if (del - 1.0).abs() < accuracy {
      return result
    }
  }
  @base.ql_fail("a or b too big, or maxIteration too small in betacf")
}

///|
pub fn incomplete_beta_function(
  a : Double,
  b : Double,
  x : Double,
  accuracy~ : Double = 1.0e-16,
  max_iteration~ : Int32 = 100,
) -> Double raise @base.QlError {
  @base.ql_require(a > 0.0, "a must be greater than zero")
  @base.ql_require(b > 0.0, "b must be greater than zero")
  if x == 0.0 {
    return 0.0
  }
  if x == 1.0 {
    return 1.0
  }
  @base.ql_require(x > 0.0 && x < 1.0, "x must be in [0,1]")
  let gamma = GammaFunction::new()
  let result = @core_math.exp(
    gamma.log_value(a + b) -
    gamma.log_value(a) -
    gamma.log_value(b) +
    a * @core_math.ln(x) +
    b * @core_math.ln(1.0 - x),
  )
  if x < (a + 1.0) / (a + b + 2.0) {
    result * beta_continued_fraction(a, b, x, accuracy~, max_iteration~) / a
  } else {
    1.0 -
    result *
    beta_continued_fraction(b, a, 1.0 - x, accuracy~, max_iteration~) /
    b
  }
}
