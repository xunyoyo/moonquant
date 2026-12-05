// Ported from QuantLib v1.44 ql/math/incompletegamma.hpp.
// Ported from QuantLib v1.44 ql/math/incompletegamma.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
pub fn incomplete_gamma_function(
  a : Double,
  x : Double,
  accuracy~ : Double = 1.0e-13,
  max_iteration~ : Int32 = 100,
) -> Double raise @base.QlError {
  @base.ql_require(a > 0.0, "non-positive a is not allowed")
  @base.ql_require(x >= 0.0, "negative x non allowed")
  if x < a + 1.0 {
    incomplete_gamma_function_series_repr(a, x, accuracy~, max_iteration~)
  } else {
    1.0 -
    incomplete_gamma_function_continued_fraction_repr(
      a,
      x,
      accuracy~,
      max_iteration~,
    )
  }
}

///|
pub fn incomplete_gamma_function_series_repr(
  a : Double,
  x : Double,
  accuracy~ : Double = 1.0e-13,
  max_iteration~ : Int32 = 100,
) -> Double raise @base.QlError {
  if x == 0.0 {
    return 0.0
  }
  let gln = GammaFunction::new().log_value(a)
  let mut ap = a
  let mut del = 1.0 / a
  let mut sum = del
  for _n = 1; _n <= max_iteration; _n = _n + 1 {
    ap += 1.0
    del *= x / ap
    sum += del
    if del.abs() < sum.abs() * accuracy {
      return sum * @core_math.exp(-x + a * @core_math.ln(x) - gln)
    }
  }
  @base.ql_fail("accuracy not reached")
}

///|
pub fn incomplete_gamma_function_continued_fraction_repr(
  a : Double,
  x : Double,
  accuracy~ : Double = 1.0e-13,
  max_iteration~ : Int32 = 100,
) -> Double raise @base.QlError {
  let gln = GammaFunction::new().log_value(a)
  let mut b = x + 1.0 - a
  let mut c = 1.0 / @base.QL_EPSILON
  let mut d = 1.0 / b
  let mut h = d
  for i = 1; i <= max_iteration; i = i + 1 {
    let i_real = i.to_double()
    let an = -i_real * (i_real - a)
    b += 2.0
    d = an * d + b
    if d.abs() < @base.QL_EPSILON {
      d = @base.QL_EPSILON
    }
    c = b + an / c
    if c.abs() < @base.QL_EPSILON {
      c = @base.QL_EPSILON
    }
    d = 1.0 / d
    let del = d * c
    h *= del
    if (del - 1.0).abs() < accuracy {
      return @core_math.exp(-x + a * @core_math.ln(x) - gln) * h
    }
  }
  @base.ql_fail("accuracy not reached")
}
