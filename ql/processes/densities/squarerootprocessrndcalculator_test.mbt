///|
test "square-root density has the central chi-square and stationary gamma scalings" {
  let calculator = @densities.SquareRootProcessRNDCalculator::new(
    0.0, 1.0, 0.5, 1.0,
  )
  let log_two = 0.6931471805599453
  let t = log_two
  let v = 0.25
  let exp_minus_one = 0.36787944117144233
  let exp_minus_half = 0.6065306597126334
  assert_true((calculator.pdf(v, t) - 4.0 * exp_minus_one).abs() <= 1.0e-12)
  assert_true((calculator.cdf(v, t) - (1.0 - exp_minus_one)).abs() <= 1.0e-12)
  assert_true((calculator.invcdf(0.5, t) - log_two / 4.0).abs() <= 1.0e-12)
  assert_true(
    (calculator.stationary_pdf(v) - 2.0 * exp_minus_half).abs() <= 1.0e-12,
  )
  assert_true(
    (calculator.stationary_cdf(v) - (1.0 - exp_minus_half)).abs() <= 1.0e-12,
  )
  assert_true(
    (calculator.stationary_invcdf(0.5) - log_two / 2.0).abs() <= 1.0e-12,
  )
  assert_eq(calculator.cdf(0.0, t), 0.0)
  assert_eq(calculator.invcdf(0.0, t), 0.0)
  assert_eq(calculator.stationary_cdf(0.0), 0.0)
  assert_eq(calculator.stationary_invcdf(0.0), 0.0)
}

///|
test "square-root density dispatches a noncentral transition through the trait" {
  // At t=ln(2), d=1 and k=2. The scaled variate, degrees of freedom
  // and noncentrality match the Boost.Math 1.92 reference row in D0356.
  let calculator : &@densities.RiskNeutralDensityCalculator = @densities.SquareRootProcessRNDCalculator::new(
    3998.0, 1.0, 4.0, 2.0,
  )
  let t = 0.6931471805599453
  let pdf = @densities.RiskNeutralDensityCalculator::pdf(calculator, 1999.0, t)
  let cdf = @densities.RiskNeutralDensityCalculator::cdf(calculator, 1999.0, t)
  let median = @densities.RiskNeutralDensityCalculator::invcdf(
    calculator, 0.5, t,
  )
  assert_true((pdf / (2.0 * 0.0031544085026164446) - 1.0).abs() <= 1.0e-10)
  assert_true((cdf / 0.49053637991981525 - 1.0).abs() <= 1.0e-10)
  assert_true((median / (4001.0001250343853 / 2.0) - 1.0).abs() <= 1.0e-10)
}

///|
test "large-shape transition probabilities remain finite near the mean" {
  let calculator = @densities.SquareRootProcessRNDCalculator::new(
    1.0, 1.0, 1.0, 0.01,
  )
  let t = 0.00005
  let cdf = calculator.cdf(1.0, t)
  let median = calculator.invcdf(0.5, t)
  assert_true(cdf.is_finite() && cdf > 0.49 && cdf < 0.51)
  assert_true(median.is_finite() && median > 0.99 && median < 1.01)

  let stationary = @densities.SquareRootProcessRNDCalculator::new(
    1.0, 1.0, 1.0, 0.0001,
  )
  let stationary_median = stationary.stationary_invcdf(0.5)
  assert_true(
    stationary_median.is_finite() &&
    stationary_median > 0.99 &&
    stationary_median < 1.01,
  )
}

///|
test "square-root transition and stationary quantiles preserve tail accuracy" {
  let process = @densities.SquareRootProcessRNDCalculator::new(
    1.0, 1.0, 1.0, 0.01,
  )
  // Transition reference from the Poisson mixture with converged gamma terms.
  let probability = 0.00049470749035
  assert_true((process.cdf(0.996, 0.015) / probability - 1.0).abs() < 1.0e-10)
  assert_true(
    (process.invcdf(probability, 0.015) / 0.996 - 1.0).abs() < 1.0e-12,
  )
  let stationary = @densities.SquareRootProcessRNDCalculator::new(
    0.0, 1.0, 0.5, 0.001,
  )
  let expected = 996912.6173198151 / 2.0e6
  assert_true(
    (stationary.stationary_invcdf(0.001) / expected - 1.0).abs() < 1.0e-12,
  )
}
