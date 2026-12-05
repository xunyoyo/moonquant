// Ported from QuantLib v1.44 ql/math/distributions/normaldistribution.hpp.
// Ported from QuantLib v1.44 ql/math/distributions/normaldistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2010 Kakhkhor Abdijalilov

///|
fn require_positive_sigma(sigma : Double) -> Unit raise @base.QlError {
  @base.ql_require(
    sigma > 0.0,
    "sigma must be greater than 0.0 (\{sigma} not allowed)",
  )
}

///|
/// Gaussian probability density with a strictly positive standard deviation.
pub struct NormalDistribution {
  priv average : Double
  priv normalization : Double
  priv variance : Double
  priv denominator : Double
}

///|
fn normal_distribution(average : Double, sigma : Double) -> NormalDistribution {
  let normalization = @base.M_SQRT_2 * @base.M_1_SQRTPI / sigma
  let variance = sigma * sigma
  { average, normalization, variance, denominator: 2.0 * variance, }
}

///|
pub fn NormalDistribution::new(
  average~ : Double = 0.0,
  sigma~ : Double = 1.0,
) -> NormalDistribution raise @base.QlError {
  require_positive_sigma(sigma)
  normal_distribution(average, sigma)
}

///|
pub type GaussianDistribution = NormalDistribution

///|
pub fn NormalDistribution::evaluate(
  self : NormalDistribution,
  x : Double,
) -> Double {
  let delta = x - self.average
  let exponent = -(delta * delta) / self.denominator
  if exponent <= -690.0 {
    0.0
  } else {
    self.normalization * @core_math.exp(exponent)
  }
}

///|
pub fn NormalDistribution::derivative(
  self : NormalDistribution,
  x : Double,
) -> Double {
  let density = self.evaluate(x)
  if density == 0.0 {
    0.0
  } else {
    density * (self.average - x) / self.variance
  }
}

///|
let standard_normal : NormalDistribution = normal_distribution(0.0, 1.0)

///|
let normal_error_function : @ql_math.ErrorFunction = @ql_math.ErrorFunction::new()

///|
/// Gaussian cumulative probability with an asymptotic expansion in the lower tail.
pub struct CumulativeNormalDistribution {
  priv average : Double
  priv sigma : Double
}

///|
pub fn CumulativeNormalDistribution::new(
  average~ : Double = 0.0,
  sigma~ : Double = 1.0,
) -> CumulativeNormalDistribution raise @base.QlError {
  require_positive_sigma(sigma)
  { average, sigma, }
}

///|
// Abramowitz and Stegun 26.2.12, grouping consecutive terms in pairs.
fn normal_tail_sum(z : Double) -> Double {
  let squared = z * z
  for sum = 1.0, i = 1.0, product = 1.0, previous = @base.QL_MAX_REAL {
    let x = (4.0 * i - 3.0) / squared
    let y = x * ((4.0 * i - 1.0) / squared)
    let term = product * (x - y)
    let next_sum = sum - term
    let magnitude = term.abs()
    if previous > magnitude && magnitude >= (next_sum * @base.QL_EPSILON).abs() {
      continue next_sum, i + 1.0, product * y, magnitude
    }
    break next_sum
  }
}

///|
pub fn CumulativeNormalDistribution::evaluate(
  self : CumulativeNormalDistribution,
  x : Double,
) -> Double {
  let z = (x - self.average) / self.sigma
  let result = 0.5 * (1.0 + normal_error_function.evaluate(z * @base.M_SQRT_2))
  if result <= 1.0e-8 {
    -standard_normal.evaluate(z) / z * normal_tail_sum(z)
  } else {
    result
  }
}

///|
pub fn CumulativeNormalDistribution::derivative(
  self : CumulativeNormalDistribution,
  x : Double,
) -> Double {
  let z = (x - self.average) / self.sigma
  standard_normal.evaluate(z) / self.sigma
}

///|
fn normal_polynomial(
  coefficients : ReadOnlyArray[Double],
  x : Double,
) -> Double {
  for index = 1, value = coefficients[0]; index < coefficients.length(); {
    continue index + 1, value * x + coefficients[index]
  } nobreak {
    value
  }
}

///|
let acklam_center_numerator : ReadOnlyArray[Double] = [
  -3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02, 1.383577518672690e+02,
  -3.066479806614716e+01, 2.506628277459239e+00,
]

///|
let acklam_center_denominator : ReadOnlyArray[Double] = [
  -5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02, 6.680131188771972e+01,
  -1.328068155288572e+01, 1.0,
]

///|
let acklam_tail_numerator : ReadOnlyArray[Double] = [
  -7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00, -2.549732539343734e+00,
  4.374664141464968e+00, 2.938163982698783e+00,
]

///|
let acklam_tail_denominator : ReadOnlyArray[Double] = [
  7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00,
  1.0,
]

///|
const ACKLAM_LOW : Double = 0.02425

///|
let acklam_high : Double = 1.0 - ACKLAM_LOW

///|
fn acklam_center(p : Double) -> Double {
  let z = p - 0.5
  let r = z * z
  normal_polynomial(acklam_center_numerator, r) *
  z /
  normal_polynomial(acklam_center_denominator, r)
}

///|
fn acklam_lower_tail(p : Double) -> Double {
  let z = (-2.0 * @core_math.ln(p)).sqrt()
  normal_polynomial(acklam_tail_numerator, z) /
  normal_polynomial(acklam_tail_denominator, z)
}

///|
/// Inverse Gaussian cumulative probability using Acklam's approximation.
pub struct InverseCumulativeNormal {
  priv average : Double
  priv sigma : Double
}

///|
pub fn InverseCumulativeNormal::new(
  average~ : Double = 0.0,
  sigma~ : Double = 1.0,
) -> InverseCumulativeNormal raise @base.QlError {
  require_positive_sigma(sigma)
  { average, sigma, }
}

///|
pub type InvCumulativeNormalDistribution = InverseCumulativeNormal

///|
pub fn InverseCumulativeNormal::evaluate(
  self : InverseCumulativeNormal,
  p : Double,
) -> Double raise @base.QlError {
  self.average + self.sigma * InverseCumulativeNormal::standard_value(p)
}

///|
/// Computes Acklam's approximation for the standard normal distribution.
pub fn InverseCumulativeNormal::standard_value(
  p : Double,
) -> Double raise @base.QlError {
  if p < ACKLAM_LOW || acklam_high < p {
    InverseCumulativeNormal::tail_value(p)
  } else {
    acklam_center(p)
  }
}

///|
fn InverseCumulativeNormal::tail_value(
  p : Double,
) -> Double raise @base.QlError {
  if p <= 0.0 || p >= 1.0 {
    if @ql_math.close_enough(p, 1.0) {
      return @base.QL_MAX_REAL
    }
    if p.abs() < @base.QL_EPSILON {
      return @base.QL_MIN_REAL
    }
    return @base.ql_fail(
      "InverseCumulativeNormal(\{p}) undefined: must be 0 < x < 1",
    )
  }
  if p < ACKLAM_LOW {
    acklam_lower_tail(p)
  } else {
    -acklam_lower_tail(1.0 - p)
  }
}

///|
let moro_center_numerator : ReadOnlyArray[Double] = [
  -25.44106049637, 41.39119773534, -18.61500062529, 2.50662823884,
]

///|
let moro_center_denominator : ReadOnlyArray[Double] = [
  3.13082909833, -21.06224101826, 23.08336743743, -8.47351093090, 1.0,
]

///|
let moro_tail : ReadOnlyArray[Double] = [
  0.0000003960315187, 0.0000002888167364, 0.0000321767881768, 0.0003951896511919,
  0.0038405729373609, 0.0276438810333863, 0.1607979714918209, 0.9761690190917186,
  0.3374754822726147,
]

///|
/// Inverse Gaussian cumulative probability using the Beasley-Springer-Moro approximation.
pub struct MoroInverseCumulativeNormal {
  priv average : Double
  priv sigma : Double
}

///|
pub fn MoroInverseCumulativeNormal::new(
  average~ : Double = 0.0,
  sigma~ : Double = 1.0,
) -> MoroInverseCumulativeNormal raise @base.QlError {
  require_positive_sigma(sigma)
  { average, sigma, }
}

///|
pub fn MoroInverseCumulativeNormal::evaluate(
  self : MoroInverseCumulativeNormal,
  p : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    p > 0.0 && p < 1.0,
    "MoroInverseCumulativeNormal(\{p}) undefined: must be 0<x<1",
  )
  let centered = p - 0.5
  let z = if centered.abs() < 0.42 {
    let squared = centered * centered
    centered *
    normal_polynomial(moro_center_numerator, squared) /
    normal_polynomial(moro_center_denominator, squared)
  } else {
    let lower = p < 0.5
    let q = if lower { p } else { 1.0 - p }
    let tail = normal_polynomial(moro_tail, @core_math.ln(-@core_math.ln(q)))
    if lower {
      -tail
    } else {
      tail
    }
  }
  self.average + z * self.sigma
}

///|
fn check_maddock_parameters(
  average : Double,
  sigma : Double,
) -> Unit raise @base.QlError {
  // The QuantLib wrappers construct the Boost distribution at evaluation.
  @base.ql_require(
    sigma.is_finite(),
    "sigma must be finite (\{sigma} not allowed)",
  )
  @base.ql_require(
    average.is_finite(),
    "average must be finite (\{average} not allowed)",
  )
}

///|
/// Gaussian cumulative probability evaluated using the complementary error function.
pub struct MaddockCumulativeNormal {
  priv average : Double
  priv sigma : Double
}

///|
pub fn MaddockCumulativeNormal::new(
  average~ : Double = 0.0,
  sigma~ : Double = 1.0,
) -> MaddockCumulativeNormal raise @base.QlError {
  require_positive_sigma(sigma)
  { average, sigma, }
}

///|
pub fn MaddockCumulativeNormal::evaluate(
  self : MaddockCumulativeNormal,
  x : Double,
) -> Double raise @base.QlError {
  check_maddock_parameters(self.average, self.sigma)
  @base.ql_require(
    !x.is_nan(),
    "normal cumulative probability is undefined for NaN",
  )
  let z = (x - self.average) / self.sigma
  0.5 * @ql_math.erfc(-z * @base.M_SQRT_2)
}

///|
/// Inverse Gaussian cumulative probability with double-precision refinement.
pub struct MaddockInverseCumulativeNormal {
  priv average : Double
  priv sigma : Double
}

///|
pub fn MaddockInverseCumulativeNormal::new(
  average~ : Double = 0.0,
  sigma~ : Double = 1.0,
) -> MaddockInverseCumulativeNormal raise @base.QlError {
  require_positive_sigma(sigma)
  { average, sigma, }
}

///|
// The QuantLib wrapper uses Boost's inverse erfc. Refine an Acklam seed
// with Halley's method using the existing error functions.
fn maddock_lower_quantile(p : Double) -> Double {
  let z = if p < ACKLAM_LOW { acklam_lower_tail(p) } else { acklam_center(p) }
  let exponent = -0.5 * z * z
  let residual_over_density = if p >= 0.25 {
    // Subtract the centered probabilities before either is rounded near 0.5.
    let residual = 0.5 * @ql_math.erf(z * @base.M_SQRT_2) - (p - 0.5)
    residual / (standard_normal.normalization * @core_math.exp(exponent))
  } else if z > -10.0 {
    let residual = 0.5 * @ql_math.erfc(-z * @base.M_SQRT_2) - p
    residual / (standard_normal.normalization * @core_math.exp(exponent))
  } else {
    // Form (CDF - p) / density in log space for subnormal probabilities.
    let cdf_over_density = normal_tail_sum(z) / -z
    let log_cdf = exponent +
      @core_math.ln(standard_normal.normalization * cdf_over_density)
    -cdf_over_density * @core_math.expm1(@core_math.ln(p) - log_cdf)
  }
  z - residual_over_density / (1.0 + 0.5 * z * residual_over_density)
}

///|
pub fn MaddockInverseCumulativeNormal::evaluate(
  self : MaddockInverseCumulativeNormal,
  p : Double,
) -> Double raise @base.QlError {
  check_maddock_parameters(self.average, self.sigma)
  @base.ql_require(
    p >= 0.0 && p <= 1.0,
    "MaddockInverseCumulativeNormal(\{p}) undefined: must be 0 <= p <= 1",
  )
  if p == 0.0 || p == 1.0 {
    return @base.ql_fail(
      "MaddockInverseCumulativeNormal(\{p}) overflows at the endpoint",
    )
  }
  let z = if p <= 0.5 {
    maddock_lower_quantile(p)
  } else {
    -maddock_lower_quantile(1.0 - p)
  }
  z * self.sigma + self.average
}
