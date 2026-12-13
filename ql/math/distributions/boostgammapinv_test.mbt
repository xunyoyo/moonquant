// Reference values computed with Boost.Math 1.92 (D0356).

///|
test "inverse regularized gamma against Boost 1.92" {
  for
    (a, p, expected) in [
      (2.0, 0.5, 1.6783469900166605),
      (0.5, 0.1, 0.0078953870467156056),
      (10.0, 0.99, 18.783117393312523),
      (100.0, 0.5, 99.666864919315486),
      (2.0, 1.0e-10, 1.414220229082974e-05),
    ] {
    @testkit.assert_close_fraction(
      @distributions.gamma_p_inv(a, p),
      expected,
      1.0e-10,
    )
  }
  let underflow = @distributions.gamma_p_inv(0.001, 0.3)
  let expected = 2.2250738585072009e-308
  assert_true((underflow / expected - 1.0).abs() <= 1.0e-10)
}

///|
test "inverse regularized gamma checks its parameters and endpoints" {
  assert_eq(@distributions.gamma_p_inv(2.0, 0.0), 0.0)
  assert_true(
    (Ok(@distributions.gamma_p_inv(2.0, 1.0)) catch { error => Err(error) })
    is Err(@base.QlError::Failure(_)),
  )
  assert_true(
    (Ok(@distributions.gamma_p_inv(0.0, 0.5)) catch { error => Err(error) })
    is Err(@base.QlError::Requirement(_)),
  )
}

///|
test "large-shape gamma quantiles retain both tails" {
  // Independent lower-series and upper-continued-fraction inversions.
  for
    (p, expected) in [
      (0.001, 996912.6173198151),
      (1.0 - 8.881784197001252e-16, 1007976.8167330474),
    ] {
    @testkit.assert_close_fraction(
      @distributions.gamma_p_inv(1.0e6, p),
      expected,
      1.0e-12,
    )
  }
}
