///|
test "Double zero moment is validated before conversion or a second read" {
  let mut reads = 0
  let mut conversions = 0
  let polynomial = @integrals.MomentBasedGaussianPolynomial::with_precision(
    _ => {
      reads += 1
      2.0
    },
    _ => 1.0,
    x => {
      conversions += 1
      x / 2.0
    },
  )
  let result = Ok(@integrals.GaussianOrthogonalPolynomial::mu_0(polynomial)) catch {
    error => Err(error)
  }
  assert_true(
    result is Err(@base.QlError::Requirement("zero moment must by one.")),
  )
  assert_eq(reads, 1)
  assert_eq(conversions, 0)
}

///|
test "Double zero moment returns the second raw read" {
  let mut reads = 0
  let polynomial = @integrals.MomentBasedGaussianPolynomial::with_precision(
    _ => {
      reads += 1
      reads.to_double()
    },
    _ => 1.0,
    x => x / 2.0,
  )
  assert_eq(@integrals.GaussianOrthogonalPolynomial::mu_0(polynomial), 2.0)
  assert_eq(reads, 2)
}

///|
test "normalized uniform moments give the monic Legendre recurrence" {
  let polynomial : &@integrals.GaussianOrthogonalPolynomial = @integrals.MomentBasedGaussianPolynomial::new(
    i => if (i & 1) == 0 { 1.0 / (i + 1).to_double() } else { 0.0 },
    _ => 0.5,
  )
  assert_eq(polynomial.mu_0(), 1.0)
  assert_eq(polynomial.alpha(1), 0.0)
  assert_eq(polynomial.beta(0), 1.0)
  assert_eq(polynomial.beta(1), 1.0 / 3.0)
  assert_true((polynomial.beta(2) - 4.0 / 15.0).abs() < 1.0e-15)
}
