// Ported from QuantLib v1.44 ql/math/integrals/gausslaguerrecosinepolynomial.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Klaus Spanderen

///|
test "Laguerre base copies isolate raw and Gaussian recurrence caches" {
  let sine = GaussLaguerreSinePolynomial::new(1.0)
  let alpha = GaussianOrthogonalPolynomial::alpha(sine, 1)
  let base = sine.base()
  assert_eq(GaussianOrthogonalPolynomial::alpha(base, 1), alpha)
  let moments = sine.base.recurrence.moments.length()
  let factorials = sine.base.recurrence.factorials.length()
  let alphas = sine.base.polynomial.alpha_cache.length()
  let row = sine.base.polynomial.z_cache[0].length()
  let _ = GaussianOrthogonalPolynomial::alpha(base, 3)
  assert_true(base.recurrence.moments.length() > moments)
  assert_true(base.recurrence.factorials.length() > factorials)
  assert_true(base.polynomial.alpha_cache.length() > alphas)
  assert_true(base.polynomial.z_cache[0].length() > row)
  assert_eq(sine.base.recurrence.moments.length(), moments)
  assert_eq(sine.base.recurrence.factorials.length(), factorials)
  assert_eq(sine.base.polynomial.alpha_cache.length(), alphas)
  assert_eq(sine.base.polynomial.z_cache[0].length(), row)
}
