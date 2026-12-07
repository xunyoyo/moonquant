///|
test "premium-adjusted call strike selects the root above the delta maximum" {
  let calculator = @formulas.BlackDeltaCalculator::new(
    @valuation.Call,
    @quotes.PaFwd,
    100.0,
    1.0,
    1.0,
    0.2,
  )
  // At the forward strike d2 = -0.1 and the premium adjustment factor is 1.
  let delta = 0.460172162722971
  assert_true((calculator.delta_from_strike(100.0) - delta).abs() < 1.0e-14)
  assert_true((calculator.strike_from_delta(delta) - 100.0).abs() < 1.0e-9)
}

///|
test "premium-adjusted delta callbacks evaluate at the forward strike" {
  let calculator = @formulas.BlackDeltaCalculator::new(
    @valuation.Call,
    @quotes.PaFwd,
    100.0,
    1.0,
    1.0,
    0.2,
  )
  let residual = @formulas.BlackDeltaPremiumAdjustedSolverClass::new(
    calculator, 0.25,
  )
  let maximum = @formulas.BlackDeltaPremiumAdjustedMaxStrikeClass::new(
    calculator,
  )
  let residual_from_market_parameters = @formulas.BlackDeltaPremiumAdjustedSolverClass::from_market_parameters(
    @valuation.Call,
    @quotes.PaFwd,
    100.0,
    1.0,
    1.0,
    0.2,
    0.25,
  )
  let maximum_from_market_parameters = @formulas.BlackDeltaPremiumAdjustedMaxStrikeClass::from_market_parameters(
    @valuation.Call,
    @quotes.PaFwd,
    100.0,
    1.0,
    1.0,
    0.2,
  )
  @testkit.assert_golden(
    residual.call(100.0),
    0.210172162722971,
    atol=1.0e-14,
    rtol=0.0,
  )
  @testkit.assert_golden(
    residual_from_market_parameters.call(100.0),
    residual.call(100.0),
    atol=1.0e-14,
    rtol=0.0,
  )
  @testkit.assert_golden(
    maximum.call(100.0),
    -0.3049181149324176,
    atol=1.0e-14,
    rtol=0.0,
  )
  @testkit.assert_golden(
    maximum_from_market_parameters.call(100.0),
    maximum.call(100.0),
    atol=1.0e-14,
    rtol=0.0,
  )
}
