// Ported from QuantLib v1.44 ql/math/distributions/gammadistribution.hpp.
// Ported from QuantLib v1.44 ql/math/distributions/gammadistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Sadruddin Rejeb

///|
/// Regularized lower incomplete gamma distribution.
pub struct CumulativeGammaDistribution {
  priv a : Double
}

///|
pub fn CumulativeGammaDistribution::new(
  a : Double,
) -> CumulativeGammaDistribution raise @base.QlError {
  @base.ql_require(a > 0.0, "invalid parameter for gamma distribution")
  { a, }
}

///|
pub fn CumulativeGammaDistribution::evaluate(
  self : CumulativeGammaDistribution,
  x : Double,
) -> Double raise @base.QlError {
  if x <= 0.0 {
    return 0.0
  }
  let gln = GammaFunction::new().log_value(self.a)
  if x < self.a + 1.0 {
    let mut ap = self.a
    let mut del = 1.0 / self.a
    let mut sum = del
    for n = 1; n <= 100; n = n + 1 {
      ap += 1.0
      del *= x / ap
      sum += del
      if del.abs() < sum.abs() * 3.0e-7 {
        return sum * @core_math.exp(-x + self.a * @core_math.ln(x) - gln)
      }
    }
  } else {
    let mut b = x + 1.0 - self.a
    let mut c = @base.QL_MAX_REAL
    let mut d = 1.0 / b
    let mut h = d
    for n = 1; n <= 100; n = n + 1 {
      let an = -1.0 * n.to_double() * (n.to_double() - self.a)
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
      if (del - 1.0).abs() < @base.QL_EPSILON {
        return 1.0 - h * @core_math.exp(-x + self.a * @core_math.ln(x) - gln)
      }
    }
  }
  @base.ql_fail("too few iterations")
}

///|
/// Gamma function and its logarithm.
pub struct GammaFunction(Unit)

///|
pub fn GammaFunction::new() -> GammaFunction {
  GammaFunction(())
}

///|
pub fn GammaFunction::log_value(
  _self : GammaFunction,
  x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(x > 0.0, "positive argument required")
  let mut temp = x + 5.5
  temp -= (x + 0.5) * @core_math.ln(temp)
  let mut ser = 1.000000000190015
  ser += 76.18009172947146 / (x + 1.0)
  ser += -86.50532032941677 / (x + 2.0)
  ser += 24.01409824083091 / (x + 3.0)
  ser += -1.231739572450155 / (x + 4.0)
  ser += 0.1208650973866179e-2 / (x + 5.0)
  ser += -0.5395239384953e-5 / (x + 6.0)
  -temp + @core_math.ln(2.5066282746310005 * ser / x)
}

///|
pub fn GammaFunction::value(
  self : GammaFunction,
  x : Double,
) -> Double raise @base.QlError {
  if x >= 1.0 {
    @core_math.exp(self.log_value(x))
  } else if x > -20.0 {
    self.value(x + 1.0) / x
  } else {
    -@base.M_PI / (self.value(-x) * x * @core_math.sin(@base.M_PI * x))
  }
}
