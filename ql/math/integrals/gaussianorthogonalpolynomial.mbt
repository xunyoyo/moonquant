// Ported from QuantLib v1.44 ql/math/integrals/gaussianorthogonalpolynomial.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/gaussianorthogonalpolynomial.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen
// Copyright (C) 2005 Klaus Spanderen

///|
/// A monic polynomial family specified by its three-term recurrence and weight.
pub(open) trait GaussianOrthogonalPolynomial {
  fn mu_0(Self) -> Double raise @base.QlError
  fn alpha(Self, @base.Size) -> Double raise @base.QlError
  fn beta(Self, @base.Size) -> Double raise @base.QlError
  fn w(Self, Double) -> Double
  fn log_w(Self, Double) -> Double = _
  fn value(Self, @base.Size, Double) -> Double raise @base.QlError = _
  fn weighted_value(Self, @base.Size, Double) -> Double raise @base.QlError = _
}

///|
impl GaussianOrthogonalPolynomial with fn log_w(self, x) {
  @core_math.ln(self.w(x))
}

///|
impl GaussianOrthogonalPolynomial with fn value(self, n, x) {
  if n > 1 {
    (x - self.alpha(n - 1)) * self.value(n - 1, x) -
    self.beta(n - 1) * self.value(n - 2, x)
  } else if n == 1 {
    x - self.alpha(0)
  } else {
    1.0
  }
}

///|
impl GaussianOrthogonalPolynomial with fn weighted_value(self, n, x) {
  self.w(x).sqrt() * self.value(n, x)
}

///|
/// Laguerre polynomials with weight x^s exp(-x).
pub struct GaussLaguerrePolynomial {
  priv s : Double
}

///|
pub fn GaussLaguerrePolynomial::new(
  s~ : Double = 0.0,
) -> GaussLaguerrePolynomial raise @base.QlError {
  @base.ql_require(s > -1.0, "s must be bigger than -1")
  { s, }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLaguerrePolynomial with fn mu_0(
  self,
) {
  @core_math.exp(@distributions.GammaFunction::new().log_value(self.s + 1.0))
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLaguerrePolynomial with fn alpha(
  self,
  i,
) {
  2.0 * i.to_double() + 1.0 + self.s
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLaguerrePolynomial with fn beta(
  self,
  i,
) {
  i.to_double() * (i.to_double() + self.s)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLaguerrePolynomial with fn w(
  self,
  x,
) {
  @core_math.pow(x, self.s) * @core_math.exp(-x)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLaguerrePolynomial with fn log_w(
  self,
  x,
) {
  self.s * @core_math.ln(x) - x
}

///|
/// Hermite polynomials with weight |x|^(2 mu) exp(-x^2).
pub struct GaussHermitePolynomial {
  priv mu : Double
}

///|
pub fn GaussHermitePolynomial::new(
  mu~ : Double = 0.0,
) -> GaussHermitePolynomial raise @base.QlError {
  @base.ql_require(mu > -0.5, "mu must be bigger than -0.5")
  { mu, }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHermitePolynomial with fn mu_0(
  self,
) {
  @core_math.exp(@distributions.GammaFunction::new().log_value(self.mu + 0.5))
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHermitePolynomial with fn alpha(
  _,
  _,
) {
  0.0
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHermitePolynomial with fn beta(
  self,
  i,
) {
  let half = i.to_double() / 2.0
  if i % 2 != 0 {
    half + self.mu
  } else {
    half
  }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHermitePolynomial with fn w(
  self,
  x,
) {
  @core_math.pow(x.abs(), 2.0 * self.mu) * @core_math.exp(-x * x)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHermitePolynomial with fn log_w(
  self,
  x,
) {
  2.0 * self.mu * @core_math.ln(x.abs()) - x * x
}

///|
/// Jacobi polynomials with weight (1 - x)^alpha (1 + x)^beta.
pub struct GaussJacobiPolynomial {
  priv alpha_parameter : Double
  priv beta_parameter : Double
}

///|
pub fn GaussJacobiPolynomial::new(
  alpha : Double,
  beta : Double,
) -> GaussJacobiPolynomial raise @base.QlError {
  @base.ql_require(alpha + beta > -2.0, "alpha+beta must be bigger than -2")
  @base.ql_require(alpha > -1.0, "alpha must be bigger than -1")
  @base.ql_require(beta > -1.0, "beta  must be bigger than -1")
  { alpha_parameter: alpha, beta_parameter: beta, }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussJacobiPolynomial with fn mu_0(
  self,
) {
  let alpha = self.alpha_parameter
  let beta = self.beta_parameter
  let gamma = @distributions.GammaFunction::new()
  @core_math.pow(2.0, alpha + beta + 1.0) *
  @core_math.exp(
    gamma.log_value(alpha + 1.0) +
    gamma.log_value(beta + 1.0) -
    gamma.log_value(alpha + beta + 2.0),
  )
}

///|
pub impl GaussianOrthogonalPolynomial for GaussJacobiPolynomial with fn alpha(
  self,
  i,
) {
  let alpha = self.alpha_parameter
  let beta = self.beta_parameter
  let shifted = 2.0 * i.to_double() + alpha + beta
  let numerator = beta * beta - alpha * alpha
  let denominator = shifted * (shifted + 2.0)
  if @math.close_enough(denominator, 0.0) {
    let message = "can't compute a_k for jacobi integration\n"
    if !@math.close_enough(numerator, 0.0) {
      return @base.ql_fail(message)
    }
    // l'Hôpital's rule for the vanishing numerator and denominator.
    let derivative = 2.0 * (shifted + 1.0)
    @base.ql_assert(!@math.close_enough(derivative, 0.0), message)
    2.0 * beta / derivative
  } else {
    numerator / denominator
  }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussJacobiPolynomial with fn beta(
  self,
  index,
) {
  let alpha = self.alpha_parameter
  let beta = self.beta_parameter
  let i = index.to_double()
  let shifted = 2.0 * i + alpha + beta
  let numerator = 4.0 * i * (i + alpha) * (i + beta) * (i + alpha + beta)
  let denominator = shifted * shifted * (shifted * shifted - 1.0)
  if @math.close_enough(denominator, 0.0) {
    let message = "can't compute b_k for jacobi integration\n"
    if !@math.close_enough(numerator, 0.0) {
      return @base.ql_fail(message)
    }
    // l'Hôpital's rule, retaining QuantLib's operation order.
    let twice_shifted = 2.0 * shifted
    let derivative = twice_shifted * (twice_shifted - 1.0)
    @base.ql_assert(!@math.close_enough(derivative, 0.0), message)
    4.0 * i * (i + beta) * (2.0 * i + 2.0 * alpha + beta) / derivative
  } else {
    numerator / denominator
  }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussJacobiPolynomial with fn w(
  self,
  x,
) {
  @core_math.pow(1.0 - x, self.alpha_parameter) *
  @core_math.pow(1.0 + x, self.beta_parameter)
}

///|
/// Legendre polynomials, with Jacobi parameters (0, 0).
pub struct GaussLegendrePolynomial {
  priv jacobi : GaussJacobiPolynomial
}

///|
pub fn GaussLegendrePolynomial::new() -> GaussLegendrePolynomial {
  { jacobi: { alpha_parameter: 0.0, beta_parameter: 0.0, }, }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLegendrePolynomial with fn mu_0(
  self,
) {
  GaussianOrthogonalPolynomial::mu_0(self.jacobi)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLegendrePolynomial with fn alpha(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::alpha(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLegendrePolynomial with fn beta(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::beta(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussLegendrePolynomial with fn w(
  self,
  x,
) {
  GaussianOrthogonalPolynomial::w(self.jacobi, x)
}

///|
/// Chebyshev polynomials of the first kind.
pub struct GaussChebyshevPolynomial {
  priv jacobi : GaussJacobiPolynomial
}

///|
pub fn GaussChebyshevPolynomial::new() -> GaussChebyshevPolynomial {
  { jacobi: { alpha_parameter: -0.5, beta_parameter: -0.5, }, }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshevPolynomial with fn mu_0(
  self,
) {
  GaussianOrthogonalPolynomial::mu_0(self.jacobi)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshevPolynomial with fn alpha(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::alpha(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshevPolynomial with fn beta(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::beta(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshevPolynomial with fn w(
  self,
  x,
) {
  GaussianOrthogonalPolynomial::w(self.jacobi, x)
}

///|
/// Chebyshev polynomials of the second kind.
pub struct GaussChebyshev2ndPolynomial {
  priv jacobi : GaussJacobiPolynomial
}

///|
pub fn GaussChebyshev2ndPolynomial::new() -> GaussChebyshev2ndPolynomial {
  { jacobi: { alpha_parameter: 0.5, beta_parameter: 0.5, }, }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshev2ndPolynomial with fn mu_0(
  self,
) {
  GaussianOrthogonalPolynomial::mu_0(self.jacobi)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshev2ndPolynomial with fn alpha(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::alpha(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshev2ndPolynomial with fn beta(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::beta(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussChebyshev2ndPolynomial with fn w(
  self,
  x,
) {
  GaussianOrthogonalPolynomial::w(self.jacobi, x)
}

///|
/// Gegenbauer polynomials, with both Jacobi parameters equal to lambda - 0.5.
pub struct GaussGegenbauerPolynomial {
  priv jacobi : GaussJacobiPolynomial
}

///|
pub fn GaussGegenbauerPolynomial::new(
  lambda : Double,
) -> GaussGegenbauerPolynomial raise @base.QlError {
  { jacobi: GaussJacobiPolynomial::new(lambda - 0.5, lambda - 0.5), }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussGegenbauerPolynomial with fn mu_0(
  self,
) {
  GaussianOrthogonalPolynomial::mu_0(self.jacobi)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussGegenbauerPolynomial with fn alpha(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::alpha(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussGegenbauerPolynomial with fn beta(
  self,
  i,
) {
  GaussianOrthogonalPolynomial::beta(self.jacobi, i)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussGegenbauerPolynomial with fn w(
  self,
  x,
) {
  GaussianOrthogonalPolynomial::w(self.jacobi, x)
}

///|
/// Hyperbolic polynomials with weight sech(x).
pub struct GaussHyperbolicPolynomial(Unit)

///|
pub fn GaussHyperbolicPolynomial::new() -> GaussHyperbolicPolynomial {
  GaussHyperbolicPolynomial(())
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHyperbolicPolynomial with fn mu_0(
  _,
) {
  @base.M_PI
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHyperbolicPolynomial with fn alpha(
  _,
  _,
) {
  0.0
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHyperbolicPolynomial with fn beta(
  _,
  i,
) {
  if i == 0 {
    @base.M_PI
  } else {
    @base.M_PI_2 * @base.M_PI_2 * i.to_double() * i.to_double()
  }
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHyperbolicPolynomial with fn w(
  _,
  x,
) {
  1.0 / @core_math.cosh(x)
}

///|
pub impl GaussianOrthogonalPolynomial for GaussHyperbolicPolynomial with fn log_w(
  _,
  x,
) {
  // Keep the result finite when cosh(x) would overflow.
  let ax = x.abs()
  -(ax - @base.M_LN2 + @core_math.ln_1p(@core_math.exp(-2.0 * ax)))
}
