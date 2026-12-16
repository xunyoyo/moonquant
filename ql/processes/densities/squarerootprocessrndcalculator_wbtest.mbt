///|
test "Boost Lanczos log-gamma matches positive reference values" {
  // The near-root references use log(Gamma(1+x)) and the gamma recurrence.
  for
    (z, expected) in [
      (0.5, @math.ln(@base.M_SQRTPI)),
      (10.0, @math.ln(362880.0)),
      (1.0e-3, 6.907178885383854),
      (1.0000000000000002, -1.2816762426960008e-16),
      (2.0000000000000004, 1.8775396131086243e-16),
    ] {
    let actual = boost_lgamma(z)
    assert_true((actual / expected - 1.0).abs() <= 1.0e-14)
  }
  assert_eq(boost_lgamma(1.0), 0.0)
}

///|
test "Boost log-gamma evaluation ranges" {
  for
    (z, expected) in [
      (1.0e-18, 41.44653167389282),
      (1.0e-10, 23.025850929882736),
      (0.25, 1.2880225246980772),
      (1.75, -0.08440112102048564),
      (14.75, 24.52480131594137),
      (15.25, 25.86194990184852),
      (99.0, 354.53908551944085),
      (100.5, 361.4355404677776),
    ] {
    assert_true((boost_lgamma(z) / expected - 1.0).abs() <= 1.0e-14)
  }
}
