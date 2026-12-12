///|
test "perturbative Plackett integrand preserves the source normal-mode branches" {
  // With c, ra and rb all zero, bt is zero and ft = sqrt(1/2)/(3/4) + 1.
  let expected = 0.5 * @math.exp(-(0.5.sqrt() / 0.75 + 1.0) / 2.0)
  let value = perturbative_pntgnd(1.0, 1.0, 0.0, 0.0, 0.0, 0.5, 0.75)
  assert_true((value - expected).abs() <= 1.0e-15)
  // A negative square-root argument reaches the normal fallback with NaN.
  assert_true(perturbative_pntgnd(0.0, 1.0, 0.0, 0.0, 0.0, 0.5, 0.75).is_nan())
  // A large finite ft reaches the fallback with an infinite scale.
  assert_eq(perturbative_pntgnd(100.0, 10.0, 1.0, 0.0, 0.0, 0.5, 0.75), 0.5)
}
