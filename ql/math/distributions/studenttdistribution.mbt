// Ported from QuantLib v1.44 ql/math/distributions/studenttdistribution.hpp.
// Ported from QuantLib v1.44 ql/math/distributions/studenttdistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// Student t-distribution probability density function.
pub struct StudentDistribution {
  priv n : Int32
}

///|
pub fn StudentDistribution::new(
  n : Int32,
) -> StudentDistribution raise @base.QlError {
  @base.ql_require(n > 0, "invalid parameter for t-distribution")
  { n, }
}

///|
pub fn StudentDistribution::evaluate(
  self : StudentDistribution,
  x : Double,
) -> Double raise @base.QlError {
  let gamma = GammaFunction::new()
  let n = self.n.to_double()
  let g1 = @core_math.exp(gamma.log_value(0.5 * (n + 1.0)))
  let g2 = @core_math.exp(gamma.log_value(0.5 * n))
  let power = @core_math.pow(1.0 + x * x / n, 0.5 * (n + 1.0))
  g1 / (g2 * power * (@base.M_PI * n).sqrt())
}

///|
/// Cumulative Student t-distribution.
pub struct CumulativeStudentDistribution {
  priv n : Int32
}

///|
pub fn CumulativeStudentDistribution::new(
  n : Int32,
) -> CumulativeStudentDistribution raise @base.QlError {
  @base.ql_require(n > 0, "invalid parameter for t-distribution")
  { n, }
}

///|
pub fn CumulativeStudentDistribution::evaluate(
  self : CumulativeStudentDistribution,
  x : Double,
) -> Double raise @base.QlError {
  if x == 0.0 {
    return 0.5
  }
  let n = self.n.to_double()
  let squared_x = x * x
  let beta_argument = 1.0 / (1.0 + n / squared_x)
  let sig = if x > 0.0 { 1.0 } else { -1.0 }
  0.5 + 0.5 * sig * incomplete_beta_function(0.5, 0.5 * n, beta_argument)
}

///|
/// Inverse cumulative Student t-distribution.
pub struct InverseCumulativeStudent {
  priv n : Int32
}

///|
pub fn InverseCumulativeStudent::new(
  n : Int32,
  solver_accuracy? : Double,
  max_evaluations? : Int32,
) -> InverseCumulativeStudent raise @base.QlError {
  let _ = solver_accuracy
  let _ = max_evaluations
  @base.ql_require(n > 0, "invalid parameter for t-distribution")
  { n, }
}

///|
pub fn InverseCumulativeStudent::evaluate(
  self : InverseCumulativeStudent,
  y : Double,
) -> Double raise @base.QlError {
  if y <= 0.0 || y >= 1.0 {
    if @ql_math.close_enough(y, 1.0) {
      return @base.QL_MAX_REAL
    } else if y.abs() < @base.QL_EPSILON {
      return @base.QL_MIN_REAL
    } else {
      @base.ql_fail("InverseCumulativeStudent undefined: must be 0 < x < 1")
    }
  }
  if y == 0.5 {
    return 0.0
  }
  let distribution = CumulativeStudentDistribution::new(self.n)
  let mut lower = -1.0
  let mut upper = 1.0
  while distribution.evaluate(lower) > y {
    lower *= 2.0
  }
  while distribution.evaluate(upper) < y {
    upper *= 2.0
  }
  for _i in 0..<200 {
    let midpoint = lower + (upper - lower) * 0.5
    if midpoint == lower || midpoint == upper {
      return midpoint
    }
    if distribution.evaluate(midpoint) < y {
      lower = midpoint
    } else {
      upper = midpoint
    }
  }
  lower + (upper - lower) * 0.5
}
