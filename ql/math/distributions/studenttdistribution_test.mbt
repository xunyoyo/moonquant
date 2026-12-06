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

///|
test "Student inverse quantile is accurate in the tails and central region" {
  let cauchy = @distributions.InverseCumulativeStudent::new(1)
  @testkit.assert_close_fraction(
    cauchy.evaluate(1.0e-12),
    -318309886183.7907,
    1.0e-10,
  )

  let student_two = @distributions.InverseCumulativeStudent::new(2)
  let probability = 1.0e-9
  let expected = -(1.0 - 2.0 * probability) /
    (2.0 * probability * (1.0 - probability)).sqrt()
  @testkit.assert_close_fraction(
    student_two.evaluate(probability),
    expected,
    1.0e-10,
  )

  let student_five = @distributions.InverseCumulativeStudent::new(5)
  let cumulative_five = @distributions.CumulativeStudentDistribution::new(5)
  let lower = student_five.evaluate(0.3)
  let upper = student_five.evaluate(0.7)
  assert_true(lower < 0.0 && upper > 0.0)
  @testkit.assert_close_fraction(lower + upper, 0.0, 1.0e-12)
  @testkit.assert_close_fraction(cumulative_five.evaluate(lower), 0.3, 1.0e-12)
  @testkit.assert_close_fraction(cumulative_five.evaluate(upper), 0.7, 1.0e-12)
}
