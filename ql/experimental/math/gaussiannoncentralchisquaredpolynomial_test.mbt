// Ported from QuantLib v1.44 ql/experimental/math/gaussiannoncentralchisquaredpolynomial.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/gaussiannoncentralchisquaredpolynomial.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
test "Noncentral chi-square density remains finite at large noncentrality" {
  let x = 1.0e20
  let polynomial = @math.GaussNonCentralChiSquaredPolynomial::new(1.0, x)
  // X is the square of a unit normal with mean sqrt(x).
  let normal = @distributions.NormalDistribution::new()
  let expected = (normal.evaluate(0.0) + normal.evaluate(2.0 * x.sqrt())) /
    (2.0 * x.sqrt())
  @testkit.assert_close_fraction(polynomial.w(x), expected, 1.0e-13)
}

///|
test "Noncentral chi-square quadrature keeps the expanded moment evaluation order" {
  let polynomial = @math.GaussNonCentralChiSquaredPolynomial::new(128.0, 1.0)
  assert_eq(polynomial.moment(13), 8.619532294746045e27)
  let alpha = @integrals.GaussianOrthogonalPolynomial::alpha(polynomial, 9)
  let beta = @integrals.GaussianOrthogonalPolynomial::beta(polynomial, 9)
  @testkit.assert_golden(alpha, 6195.050938200245, atol=1.0e-9, rtol=0.0)
  @testkit.assert_golden(beta, 152.15970173667694, atol=1.0e-9, rtol=0.0)
  let rule = @integrals.GaussianQuadrature::new(10, polynomial)
  for x in rule.x().iter() {
    assert_true(x.is_finite())
  }
}
