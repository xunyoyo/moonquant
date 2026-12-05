///|
test "Gaussian polynomial moments and recurrence coefficients" {
  let laguerre : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussLaguerrePolynomial::new(
    s=1.0,
  )
  @testkit.assert_close_fraction(laguerre.mu_0(), 1.0, 1.0e-14)
  assert_eq(laguerre.alpha(0), 2.0)
  assert_eq(laguerre.beta(2), 6.0)
  assert_eq(laguerre.value(0, 1.0), 1.0)
  assert_eq(laguerre.value(2, 1.0), 1.0)
  @testkit.assert_close_fraction(
    laguerre.weighted_value(2, 1.0),
    @core_math.exp(-0.5),
    1.0e-14,
  )
  let hermite : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussHermitePolynomial::new()
  // Reference moment from the QuantLib v1.44 GammaFunction approximation.
  @testkit.assert_close_fraction(hermite.mu_0(), 1.7724538509055923, 1.0e-14)
  assert_eq(hermite.alpha(1), 0.0)
  assert_eq(hermite.beta(1), 0.5)
  let jacobi : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussJacobiPolynomial::new(
    1.0, 0.0,
  )
  @testkit.assert_close_fraction(jacobi.mu_0(), 2.0, 1.0e-14)
  assert_eq(jacobi.alpha(0), -1.0 / 3.0)
  @testkit.assert_close_fraction(jacobi.log_w(0.5), -@base.M_LN2, 1.0e-14)
}

///|
test "Jacobi specializations retain their weights and recurrence limits" {
  let legendre : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussLegendrePolynomial::new()
  let chebyshev : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussChebyshevPolynomial::new()
  let chebyshev2nd : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussChebyshev2ndPolynomial::new()
  let gegenbauer : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussGegenbauerPolynomial::new(
    1.0,
  )
  assert_eq(legendre.alpha(0), 0.0)
  assert_eq(legendre.beta(1), 1.0 / 3.0)
  assert_eq(chebyshev.beta(1), 0.5)
  assert_eq(chebyshev2nd.beta(1), 0.25)
  assert_eq(gegenbauer.beta(1), chebyshev2nd.beta(1))
  assert_eq(legendre.w(0.25), 1.0)
  // This moment uses the same approximation at 0.5 twice.
  @testkit.assert_close_fraction(chebyshev.mu_0(), 3.141592653590063, 1.0e-14)
  @testkit.assert_close_fraction(gegenbauer.mu_0(), @base.M_PI_2, 1.0e-14)
}

///|
test "Gaussian log weights stay finite when ordinary weights underflow" {
  let laguerre : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussLaguerrePolynomial::new()
  let hermite : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussHermitePolynomial::new()
  let hyperbolic : &@integrals.GaussianOrthogonalPolynomial = @integrals.GaussHyperbolicPolynomial::new()
  assert_eq(laguerre.w(1000.0), 0.0)
  assert_eq(laguerre.log_w(1000.0), -1000.0)
  assert_eq(hermite.w(100.0), 0.0)
  assert_eq(hermite.log_w(100.0), -10000.0)
  assert_eq(hyperbolic.w(1000.0), 0.0)
  assert_eq(hyperbolic.log_w(-1000.0), @base.M_LN2 - 1000.0)
  assert_eq(hyperbolic.beta(0), @base.M_PI)
}
