// Supplemental regressions for the Black-Scholes density calculators.

///|
priv struct GbsmDerivedCalculator {
  base : @models.GBSMRNDCalculator
  constant_cdf : Bool
}

///|
impl @densities.RiskNeutralDensityCalculator for GbsmDerivedCalculator with fn pdf(
  self,
  k,
  t,
) raise {
  self.base.pdf(k, t, receiver=self)
}

///|
impl @densities.RiskNeutralDensityCalculator for GbsmDerivedCalculator with fn cdf(
  self,
  k,
  _t,
) {
  if self.constant_cdf {
    0.25
  } else {
    k / (100.0 + k)
  }
}

///|
impl @densities.RiskNeutralDensityCalculator for GbsmDerivedCalculator with fn invcdf(
  self,
  p,
  t,
) raise {
  self.base.invcdf(p, t, receiver=self)
}

///|
test "Black-Scholes density constructors accept the five process types directly" {
  let date = @time.Date::new(2024, 1, 1)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot = @quotes.make_quote_handle(100.0)
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(y => {
      @observe.Observable::node(y)
    },
  )
  curve.link_to(Some(@yield.FlatForward::with_rate(date, 0.0, dc)))
  let vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  vol.link_to(
    Some(@equityfx.BlackConstantVol::new(date, @time.Calendar::new(), 0.2, dc)),
  )
  let generalized = @equity.GeneralizedBlackScholesProcess::new(
    spot, curve, curve, vol,
  )
  let merton = @equity.BlackScholesMertonProcess::new(spot, curve, curve, vol)
  let equity = @equity.BlackScholesProcess::new(spot, curve, vol)
  let black = @equity.BlackProcess::new(spot, curve, vol)
  let fx = @equity.GarmanKohlagenProcess::new(spot, curve, curve, vol)
  for
    calculator in [
      @models.BSMRNDCalculator::new(generalized),
      @models.BSMRNDCalculator::new(merton),
      @models.BSMRNDCalculator::new(equity),
      @models.BSMRNDCalculator::new(black),
      @models.BSMRNDCalculator::new(fx),
    ] {
    assert_true(
      (calculator.cdf(@math.ln(100.0) - 0.02, 1.0) - 0.5).abs() < 1.0e-12,
    )
  }
  let merton_calculator = @models.GBSMRNDCalculator::new(merton)
  for
    calculator in [
      @models.GBSMRNDCalculator::new(generalized),
      merton_calculator,
      @models.GBSMRNDCalculator::new(equity),
      @models.GBSMRNDCalculator::new(black),
      @models.GBSMRNDCalculator::new(fx),
    ] {
    assert_true(
      (calculator.cdf(100.0 * @math.exp(-0.02), 1.0) - 0.5).abs() < 1.0e-12,
    )
  }
  let derived = GbsmDerivedCalculator::{
    base: merton_calculator,
    constant_cdf: false,
  }
  let density = @densities.RiskNeutralDensityCalculator::pdf(
    derived, 100.0, 1.0,
  )
  assert_true((density - 0.002500000625).abs() < 1.0e-12)
  for q in [0.25, 0.75] {
    let quantile = @densities.RiskNeutralDensityCalculator::invcdf(
      derived, q, 1.0,
    )
    assert_true((quantile - 100.0 * q / (1.0 - q)).abs() < 1.0e-8)
  }
  let flat = GbsmDerivedCalculator::{
    base: merton_calculator,
    constant_cdf: true,
  }
  let failed = Ok(
    @densities.RiskNeutralDensityCalculator::invcdf(flat, 0.75, 1.0),
  ) catch {
    e => Err(e)
  }
  guard failed is Err(@base.QlError::Requirement(message)) else {
    fail("expected bracket error")
  }
  assert_true(message.contains("(0.25, 0.25)"))
}
