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
fn inverse_student_beta_lower_tail(
  a : Double,
  b : Double,
  probability : Double,
) -> Double raise @base.QlError {
  let mut lower_log_x = -1.0
  while incomplete_beta_function(a, b, @core_math.exp(lower_log_x)) >
        probability {
    lower_log_x *= 2.0
  }
  let mut upper_log_x = 0.0
  for _ in 0..<200 {
    let midpoint = lower_log_x + (upper_log_x - lower_log_x) * 0.5
    if midpoint == lower_log_x || midpoint == upper_log_x {
      break
    }
    let beta_value = incomplete_beta_function(a, b, @core_math.exp(midpoint))
    if beta_value < probability {
      lower_log_x = midpoint
    } else {
      upper_log_x = midpoint
    }
  }
  @core_math.exp(lower_log_x + (upper_log_x - lower_log_x) * 0.5)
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
  let lower_tail_probability = if y < 0.5 { y } else { 1.0 - y }
  let sign = if y < 0.5 { -1.0 } else { 1.0 }
  let n = self.n.to_double()

  // In the extreme tails these closed forms are algebraically exact. They
  // avoid loss when forming the tiny incomplete-beta argument for n=1 or 2.
  if lower_tail_probability < 1.0e-6 {
    if self.n == 1 {
      return sign / @core_math.tan(@base.M_PI * lower_tail_probability)
    }
    if self.n == 2 {
      return sign *
        (1.0 - 2.0 * lower_tail_probability) /
        (2.0 * lower_tail_probability * (1.0 - lower_tail_probability)).sqrt()
    }
  }

  // Invert the smaller incomplete-beta tail. Near the median this solves for
  // 1-x directly, preserving quantiles whose squared size is below the ulp at 1.
  let beta_probability = 2.0 * lower_tail_probability
  let a = 0.5 * n
  if beta_probability <= 0.5 {
    let beta_argument = inverse_student_beta_lower_tail(
      a, 0.5, beta_probability,
    )
    sign * (n * (1.0 - beta_argument) / beta_argument).sqrt()
  } else {
    let beta_complement = inverse_student_beta_lower_tail(
      0.5,
      a,
      1.0 - beta_probability,
    )
    sign * (n * beta_complement / (1.0 - beta_complement)).sqrt()
  }
}
