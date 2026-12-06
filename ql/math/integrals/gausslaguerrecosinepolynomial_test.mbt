// Ported from QuantLib v1.44 ql/math/integrals/gausslaguerrecosinepolynomial.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Klaus Spanderen

///|
fn second_laguerre_moment(
  polynomial : @integrals.GaussLaguerreTrigonometricBase[Double],
) -> Double raise @base.QlError {
  polynomial.moment(2)
}

///|
test "cosine and sine polynomials expose their trigonometric base" {
  let cosine = @integrals.GaussLaguerreCosinePolynomial::new(1.0)
  let sine = @integrals.GaussLaguerreSinePolynomial::new(1.0)
  @testkit.assert_close_fraction(
    second_laguerre_moment(cosine.base()),
    1.0,
    1.0e-15,
  )
  @testkit.assert_close_fraction(
    second_laguerre_moment(sine.base()),
    5.0 / 3.0,
    1.0e-15,
  )
}

///|
struct ExactLaguerreInteger(Int64)

///|
impl Add for ExactLaguerreInteger with fn add(a, b) {
  ExactLaguerreInteger(a.0 + b.0)
}

///|
impl Sub for ExactLaguerreInteger with fn sub(a, b) {
  ExactLaguerreInteger(a.0 - b.0)
}

///|
impl Mul for ExactLaguerreInteger with fn mul(a, b) {
  ExactLaguerreInteger(a.0 * b.0)
}

///|
impl Div for ExactLaguerreInteger with fn div(a, b) {
  ExactLaguerreInteger(a.0 / b.0)
}

///|
impl Neg for ExactLaguerreInteger with fn neg(value) {
  ExactLaguerreInteger(-value.0)
}

///|
impl @integrals.MomentBasedGaussianPrecision for ExactLaguerreInteger with fn zero() {
  ExactLaguerreInteger(0L)
}

///|
impl @integrals.MomentBasedGaussianPrecision for ExactLaguerreInteger with fn one() {
  ExactLaguerreInteger(1L)
}

///|
impl @integrals.MomentBasedGaussianPrecision for ExactLaguerreInteger with fn is_nan(
  _,
) {
  false
}

///|
test "trigonometric Laguerre moments retain precision and reuse factorials" {
  let mut conversions = 0
  let base = @integrals.GaussLaguerreTrigonometricBase::new(
    0.0,
    () => ExactLaguerreInteger(1L),
    () => ExactLaguerreInteger(1L),
    (n, _, fact) => fact(n) + ExactLaguerreInteger(1L),
    _ => 1.0,
    value => {
      conversions += 1
      ExactLaguerreInteger(value.to_int64())
    },
    value => value.0.to_double(),
  )
  assert_eq(base.moment(19).0, 121645100408832001L)
  let first_conversions = conversions
  assert_true(first_conversions > 1)
  assert_eq(base.moment(19).0, 121645100408832001L)
  assert_eq(conversions, first_conversions)
}
