///|
impl MomentBasedGaussianPrecision for Float with fn zero() {
  0.0
}

///|
impl MomentBasedGaussianPrecision for Float with fn one() {
  1.0
}

///|
impl MomentBasedGaussianPrecision for Float with fn is_nan(value) {
  value.is_nan()
}

///|
test "generic zero moment converts one read without normalizing" {
  let mut reads = 0
  let mut conversions = 0
  let polynomial = MomentBasedGaussianPolynomial::with_precision(
    _ => {
      reads += 1
      (3.0 : Float)
    },
    _ => 1.0,
    x => {
      conversions += 1
      x.to_double()
    },
  )
  assert_eq(GaussianOrthogonalPolynomial::mu_0(polynomial), 3.0)
  assert_eq(reads, 1)
  assert_eq(conversions, 1)
}
