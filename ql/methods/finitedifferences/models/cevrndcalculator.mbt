// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/cevrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/cevrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// Risk-neutral density for a CEV process with an absorbing boundary at zero.
pub struct CEVRNDCalculator {
  priv f0 : Double
  priv alpha : Double
  priv beta : Double
  priv delta : Double
  priv x0 : Double
}

///|
pub fn CEVRNDCalculator::new(
  f0 : Double,
  alpha : Double,
  beta : Double,
) -> Self raise @base.QlError {
  @base.ql_require(beta != 1.0, "beta can not be one")
  let delta = (1.0 - 2.0 * beta) / (1.0 - beta)
  let x0 = cev_rnd_x(f0, alpha, beta)
  { f0, alpha, beta, delta, x0, }
}

///|
fn cev_rnd_x(f : Double, alpha : Double, beta : Double) -> Double {
  let scale = alpha * (1.0 - beta)
  @math.pow(f, 2.0 * (1.0 - beta)) / (scale * scale)
}

///|
fn cev_rnd_inv_x(x : Double, alpha : Double, beta : Double) -> Double {
  let scale = alpha * (1.0 - beta)
  @math.pow(x * scale * scale, 1.0 / (2.0 * (1.0 - beta)))
}

///|
fn cev_rnd_gamma_seed(
  shape : Double,
  x : Double,
) -> (Double, Double) raise @base.QlError {
  let delta = (x - shape) / shape
  if shape >= 1.0e7 && delta.abs() <= 0.01 {
    // Temme's uniform expansion (DLMF 8.12) for P(a, x) near x = a.
    // At this shape the omitted 1/a correction is below 3e-14 here.
    // Expand 2 * (delta - log1p(delta)) / delta^2 as 1 + delta * series.
    let series = -2.0 / 3.0 +
      delta *
      (
        0.5 +
        delta *
        (
          -2.0 / 5.0 +
          delta *
          (
            1.0 / 3.0 +
            delta * (-2.0 / 7.0 + delta * (0.25 - delta * (2.0 / 9.0)))
          )
        )
      )
    let scale = (1.0 + delta * series).sqrt()
    let z = delta * scale * shape.sqrt()
    // This form of 1/delta - 1/eta also holds at delta = 0.
    let correction = series / (scale * (1.0 + scale))
    let prefactor = @math.exp(-0.5 * z * z) / (2.0 * @base.M_PI * shape).sqrt()
    let cdf = @distributions.CumulativeNormalDistribution::new().evaluate(z) -
      prefactor * correction
    // Stirling's correction for exp(-x) * x^a / Gamma(a + 1).
    let step = prefactor * @math.exp(-1.0 / (12.0 * shape))
    return (cdf, step)
  }
  let cdf = @distributions.incomplete_gamma_function(
    shape,
    x,
    max_iteration=100000,
  )
  let gamma = @distributions.GammaFunction::new()
  let step = @math.exp(-x + shape * @math.ln(x) - gamma.log_value(shape + 1.0))
  (cdf, step)
}

///|
fn cev_rnd_noncentral_cdf(
  df : Double,
  ncp : Double,
  x : Double,
) -> Double raise @base.QlError {
  if x <= 0.0 {
    return 0.0
  }
  @base.ql_require(
    df > 0.0 && ncp >= 0.0,
    "invalid noncentral chi-square parameters",
  )
  if x > @base.QL_MAX_REAL {
    return 1.0
  }
  let mean = ncp / 2.0
  let mode = mean.floor()
  @base.ql_require(
    mode + 1.0 > mode,
    "noncentral chi-square Poisson index is too large",
  )
  let half_x = 0.5 * x
  let shape = 0.5 * df + mode
  // P(a+1, x) = P(a, x) - exp(-x) * x^a / Gamma(a+1).
  let (mode_cdf, mode_step) = cev_rnd_gamma_seed(shape, half_x)
  // Scale Poisson weights by the weight at the mode to avoid underflow.
  // On either side, the next weight ratio bounds all later ratios.
  let mut lower_weight = 1.0
  let mut lower_cdf = mode_cdf
  let mut lower_step = mode_step
  let mut sum = mode_cdf
  let mut weight_sum = 1.0
  let mut k = mode
  while k > 0.0 {
    let ratio = k / mean
    lower_weight *= ratio
    if lower_weight <= @base.QL_EPSILON * weight_sum * (1.0 - ratio) {
      break
    }
    lower_step *= (0.5 * df + k) / half_x
    lower_cdf = (lower_cdf + lower_step).min(1.0)
    k -= 1.0
    weight_sum += lower_weight
    sum += lower_weight * lower_cdf
    @base.ql_require(
      mode - k < 1000000.0,
      "noncentral chi-square CDF did not converge",
    )
  }
  let mut upper_weight = 1.0
  let mut upper_cdf = mode_cdf
  let mut upper_step = mode_step
  k = mode
  while true {
    k += 1.0
    let ratio = mean / k
    upper_weight *= ratio
    if upper_weight <= @base.QL_EPSILON * weight_sum * (1.0 - ratio) {
      break
    }
    upper_cdf = (upper_cdf - upper_step).max(0.0)
    upper_step *= half_x / (0.5 * df + k)
    weight_sum += upper_weight
    sum += upper_weight * upper_cdf
    @base.ql_require(
      k - mode < 1000000.0,
      "noncentral chi-square CDF did not converge",
    )
  }
  sum / weight_sum
}

///|
fn cev_rnd_noncentral_pdf(
  df : Double,
  ncp : Double,
  x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(df > 0.0, "Degrees of freedom must be positive")
  if x <= 0.0 {
    return 0.0
  }
  if ncp == 0.0 {
    let gamma = @distributions.GammaFunction::new()
    return @math.exp(
      (0.5 * df - 1.0) * @math.ln(x / 2.0) -
      0.5 * x -
      gamma.log_value(0.5 * df) -
      @base.M_LN2,
    )
  }
  let order = 0.5 * df - 1.0
  let z = (ncp * x).sqrt()
  let scaled_bessel = @distributions.modified_bessel_function_i_exponentially_weighted(
    order, z,
  )
  let exponent = -0.5 * (x.sqrt() - ncp.sqrt()) * (x.sqrt() - ncp.sqrt())
  0.5 * @math.exp(exponent) * @math.pow(x / ncp, 0.5 * order) * scaled_bessel
}

///|
pub fn CEVRNDCalculator::massAtZero(
  self : CEVRNDCalculator,
  t : Double,
) -> Double raise @base.QlError {
  if self.delta < 2.0 {
    1.0 -
    @distributions.CumulativeGammaDistribution::new(1.0 - 0.5 * self.delta).evaluate(
      self.x0 / (2.0 * t),
    )
  } else {
    0.0
  }
}

///|
pub fn CEVRNDCalculator::pdf(
  self : CEVRNDCalculator,
  f : Double,
  t : Double,
) -> Double raise @base.QlError {
  let y = cev_rnd_x(f, self.alpha, self.beta)
  if self.delta < 2.0 {
    cev_rnd_noncentral_pdf(4.0 - self.delta, y / t, self.x0 / t) /
    t *
    2.0 *
    (1.0 - self.beta) *
    y /
    f
  } else {
    cev_rnd_noncentral_pdf(self.delta, self.x0 / t, y / t) /
    t *
    2.0 *
    (self.beta - 1.0) *
    y /
    f
  }
}

///|
pub fn CEVRNDCalculator::cdf(
  self : CEVRNDCalculator,
  f : Double,
  t : Double,
) -> Double raise @base.QlError {
  if f <= 0.0 {
    return if self.delta < 2.0 { self.massAtZero(t) } else { 0.0 }
  }
  let y = cev_rnd_x(f, self.alpha, self.beta)
  if self.delta < 2.0 {
    1.0 - cev_rnd_noncentral_cdf(2.0 - self.delta, y / t, self.x0 / t)
  } else {
    1.0 - cev_rnd_noncentral_cdf(self.delta, self.x0 / t, y / t)
  }
}

///|
pub fn CEVRNDCalculator::invcdf(
  self : CEVRNDCalculator,
  q : Double,
  t : Double,
  receiver~ : &@densities.RiskNeutralDensityCalculator = self,
) -> Double raise {
  if self.delta < 2.0 {
    if self.f0 < @base.QL_EPSILON || q < self.massAtZero(t) {
      return 0.0
    }
    let normal_quantile = @distributions.InverseCumulativeNormal::standard_value(
      1.0 - q,
    )
    let y0 = self.x0 / t
    let equation = CevSankaranEquation::{
      x: y0,
      df: 2.0 - self.delta,
      normal_quantile,
    }
    try {
      let solver = @solvers1d.Brent::new()
      solver.set_max_evaluations(20)
      let root = solver.solve_with_step(equation, 1.0e-8, y0, 0.02 * y0)
      let guess = cev_rnd_inv_x(root * t, self.alpha, self.beta)
      @densities.InvCDFHelper::new(receiver, guess, 1.0e-8, 100).inverse_cdf(
        q, t,
      )
    } catch {
      _ =>
        @densities.InvCDFHelper::new(receiver, self.f0, 1.0e-8, 100).inverse_cdf(
          q, t,
        )
    }
  } else {
    let quantile = cev_rnd_noncentral_quantile(self.delta, self.x0 / t, 1.0 - q)
    cev_rnd_inv_x(t * quantile, self.alpha, self.beta)
  }
}

///|
priv struct CevSankaranEquation {
  x : Double
  df : Double
  normal_quantile : Double
}

///|
impl @solvers1d.SolverFunction for CevSankaranEquation with fn value(self, ncp) {
  let b = self.df
  let c = ncp.max(-0.45 * b)
  let h = 1.0 -
    2.0 * (b + c) * (b + 3.0 * c) / (3.0 * (b + 2.0 * c) * (b + 2.0 * c))
  let p = (b + 2.0 * c) / ((b + c) * (b + c))
  let m = (h - 1.0) * (1.0 - 3.0 * h)
  let u = (
      @math.pow(self.x / (b + c), h) -
      (1.0 + h * p * (h - 1.0 - 0.5 * (2.0 - h) * m * p))
    ) /
    (h * (2.0 * p).sqrt() * (1.0 + 0.5 * m * p))
  u - self.normal_quantile
}

///|
impl @solvers1d.SolverFunction for CevSankaranEquation with fn derivative(_, _) {
  None
}

///|
fn cev_rnd_noncentral_quantile(
  df : Double,
  ncp : Double,
  p : Double,
) -> Double raise {
  @base.ql_require(
    p >= 0.0 && p < 1.0,
    "noncentral chi-square quantile requires 0 <= p < 1",
  )
  if p == 0.0 {
    return 0.0
  }
  let mean = df + ncp
  let variance = 2.0 * (df + 2.0 * ncp)
  // Cantelli's inequality puts the requested quantile below this bound.
  let upper = mean + (variance / (1.0 - p)).sqrt()
  let equation = CevNoncentralQuantileEquation::{ df, ncp, p, }
  @solvers1d.Brent::new().solve_with_bracket(
    equation,
    @base.QL_EPSILON,
    mean,
    0.0,
    upper,
  )
}

///|
priv struct CevNoncentralQuantileEquation {
  df : Double
  ncp : Double
  p : Double
}

///|
impl @solvers1d.SolverFunction for CevNoncentralQuantileEquation with fn value(
  self,
  x,
) raise {
  cev_rnd_noncentral_cdf(self.df, self.ncp, x) - self.p
}

///|
impl @solvers1d.SolverFunction for CevNoncentralQuantileEquation with fn derivative(
  _,
  _,
) {
  None
}

///|
pub impl @densities.RiskNeutralDensityCalculator for CEVRNDCalculator with fn pdf(
  self,
  f,
  t,
) raise {
  self.pdf(f, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for CEVRNDCalculator with fn cdf(
  self,
  f,
  t,
) raise {
  self.cdf(f, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for CEVRNDCalculator with fn invcdf(
  self,
  q,
  t,
) raise {
  self.invcdf(q, t)
}
