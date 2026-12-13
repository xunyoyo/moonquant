// Supplemental regressions for the CEV terminal distribution.

///|
test "CEV uses the initial transformed price as noncentrality above beta one" {
  let calculator = @models.CEVRNDCalculator::new(1.0, 1.0, 2.0)
  assert_true((calculator.cdf(2.0, 1.0) - 0.98081739).abs() < 1.0e-8)
  assert_true((calculator.pdf(2.0, 1.0) - 0.02781847).abs() < 1.0e-8)
  let quantile = calculator.invcdf(0.9, 1.0)
  assert_true((quantile - 1.11160361).abs() < 1.0e-8)
  assert_true((calculator.cdf(quantile, 1.0) - 0.9).abs() < 1.0e-10)
}

///|
test "CEV short-term CDF resolves the Poisson mixture near its mode" {
  let calculator = @models.CEVRNDCalculator::new(1.0, 0.2, 0.99)
  let maturity = 1.0 / 252.0
  // At this point the chi-square has 100 degrees of freedom and x = ncp.
  // Independent reference: P(N - M < 50) for two Poisson(31.5e6) variables.
  let probability = calculator.cdf(1.0, maturity)
  assert_true((probability - 0.5024879530240549).abs() < 1.0e-7)
  assert_true((calculator.invcdf(probability, maturity) - 1.0).abs() < 1.0e-8)
}

///|
test "CEV one-day at-the-money CDF and quantiles on both sides of beta one" {
  let maturity = 1.0 / 252.0
  for (beta, expected_cdf) in [(0.995, 0.5012502653), (1.005, 0.5012628307)] {
    let calculator = @models.CEVRNDCalculator::new(1.0, 0.1, beta)
    assert_true((calculator.cdf(1.0, maturity) - expected_cdf).abs() < 1.0e-9)
    let atm = calculator.invcdf(expected_cdf, maturity)
    assert_true((atm - 1.0).abs() < 1.0e-8)
  }
  let calculator = @models.CEVRNDCalculator::new(1.0, 0.1, 1.005)
  let median = calculator.invcdf(0.5, maturity)
  assert_true(median > 0.99997 && median < 1.0)
  assert_true((calculator.cdf(median, maturity) - 0.5).abs() < 1.0e-9)
}

///|
priv struct CevDerivedCalculator {
  base : @models.CEVRNDCalculator
  mut first_price : Double?
  mut second_price : Double?
  fail_first_cdf : Bool
  use_model_cdf : Bool
}

///|
impl @densities.RiskNeutralDensityCalculator for CevDerivedCalculator with fn pdf(
  self,
  f,
  t,
) raise {
  self.base.pdf(f, t)
}

///|
impl @densities.RiskNeutralDensityCalculator for CevDerivedCalculator with fn cdf(
  self,
  f,
  t,
) raise {
  match self.first_price {
    None => {
      self.first_price = Some(f)
      if self.fail_first_cdf {
        return @base.ql_fail("first CDF call failed")
      }
    }
    Some(_) => if self.second_price is None { self.second_price = Some(f) }
  }
  if self.use_model_cdf {
    self.base.cdf(f, t)
  } else if f <= 0.0 {
    0.0
  } else {
    f / (1.0 + f)
  }
}

///|
impl @densities.RiskNeutralDensityCalculator for CevDerivedCalculator with fn invcdf(
  self,
  p,
  t,
) raise {
  self.base.invcdf(p, t, receiver=self)
}

///|
test "absorbing CEV dispatches the initial inverse and its retry to the derived CDF" {
  let base = @models.CEVRNDCalculator::new(1.0, 1.0, 0.5)
  assert_true(base.massAtZero(1.0) > 0.0)
  assert_eq(base.invcdf(0.1, 1.0), 0.0)
  for fail_first_cdf in [false, true] {
    let calculator = CevDerivedCalculator::{
      base,
      first_price: None,
      second_price: None,
      fail_first_cdf,
      use_model_cdf: false,
    }
    let result = @densities.RiskNeutralDensityCalculator::invcdf(
      calculator, 0.75, 1.0,
    )
    assert_true((result - 3.0).abs() < 1.0e-8)
    assert_true(calculator.first_price is Some(price) && price > 1.0)
    if fail_first_cdf {
      assert_eq(calculator.second_price, Some(1.0))
    }
  }
}

///|
test "absorbing CEV retries its one-day at-the-money inverse from the initial price" {
  let calculator = CevDerivedCalculator::{
    base: @models.CEVRNDCalculator::new(1.0, 0.1, 0.995),
    first_price: None,
    second_price: None,
    fail_first_cdf: true,
    use_model_cdf: true,
  }
  let result = @densities.RiskNeutralDensityCalculator::invcdf(
    calculator,
    0.5012502653,
    1.0 / 252.0,
  )
  assert_eq(calculator.second_price, Some(1.0))
  assert_true((result - 1.0).abs() < 1.0e-8)
}
