// Regression case from the T-distribution quantile precision review.

///|
test "student quantile retains resolution near the median at large degrees of freedom" {
  let inverse = @distributions.InverseCumulativeStudent::new(1_000_000)
  let first = inverse.evaluate(0.500001)
  let second = inverse.evaluate(0.500002)
  @testkit.assert_close_fraction(first, 2.50663e-6, 2.0e-6)
  @testkit.assert_close_fraction(second, 5.01326e-6, 2.0e-6)
  assert_true(first < second)
}
