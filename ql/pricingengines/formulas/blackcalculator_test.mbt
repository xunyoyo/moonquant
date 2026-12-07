// Ported from QuantLib v1.44 test-suite/blackcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "blackcalculator.cpp::testBlackCalculatorBasicValues" {
  let cases = [
    (@valuation.Call, 100.0, 100.0, 0.20, 1.0, 1.0e-8, 7.9655674554058038),
    (@valuation.Put, 100.0, 100.0, 0.20, 1.0, 1.0e-8, 7.9655674554058038),
    (@valuation.Call, 90.0, 100.0, 0.20, 1.0, 1.0e-8, 13.589108116054803),
    (@valuation.Put, 110.0, 100.0, 0.20, 1.0, 1.0e-8, 14.292010941409899),
    (@valuation.Call, 110.0, 100.0, 0.20, 1.0, 1.0e-8, 4.2920109414098846),
    (@valuation.Put, 90.0, 100.0, 0.20, 1.0, 1.0e-8, 3.5891081160548062),
    (@valuation.Call, 100.0, 100.0, 0.0, 1.0, 1.0e-8, 0.0),
    (@valuation.Put, 100.0, 100.0, 0.0, 1.0, 1.0e-8, 0.0),
  ]
  for
    (option_type, strike, forward, std_dev, discount, tolerance, expected) in cases {
    let calculator = @formulas.BlackCalculator::new(
      option_type,
      strike,
      forward,
      std_dev,
      discount~,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
    let payoff_calculator = @formulas.BlackCalculator::from_payoff(
      payoff,
      forward,
      std_dev,
      discount~,
    )
    @testkit.assert_golden(
      calculator.value(),
      payoff_calculator.value(),
      atol=tolerance,
      rtol=0.0,
    )
    @testkit.assert_golden(
      calculator.value(),
      expected,
      atol=tolerance,
      rtol=0.0,
    )
    if std_dev == 0.0 {
      let intrinsic = discount *
        (if option_type == @valuation.Call {
          (forward - strike).max(0.0)
        } else {
          (strike - forward).max(0.0)
        })
      @testkit.assert_golden(
        calculator.value(),
        intrinsic,
        atol=tolerance,
        rtol=0.0,
      )
    }
    assert_true(calculator.value() >= -tolerance)
  }
}

///|
test "blackcalculator.cpp::testBlackCalculatorGreeks" {
  let calculator = @formulas.BlackCalculator::new(
    @valuation.Call,
    105.0,
    100.0,
    0.20,
    discount=0.95,
  )
  let spot = 98.0
  let maturity = 1.0
  let tolerance = 1.0e-6
  let values = [
    (calculator.delta(spot), 0.42921547913932068),
    (calculator.delta_forward(), 0.42063116955653351),
    (calculator.gamma(spot), 0.019527733248736884),
    (calculator.gamma_forward(), 0.018754435012086908),
    (calculator.theta(spot, maturity), -4.31290436588883),
    (calculator.vega(maturity), 37.508870024173795),
    (calculator.rho(maturity), 36.452803157675653),
    (calculator.elasticity(spot), 7.4974624362037323),
    (calculator.elasticity_forward(), 7.4974624362037199),
    (calculator.itm_cash_probability(), 0.36544163566592136),
    (calculator.itm_asset_probability(), 0.44276965216477238),
    (calculator.dividend_rho(maturity), -42.063116955653371),
    (calculator.strike_sensitivity(), -0.34716955388262527),
    (calculator.strike_gamma(), 0.017010825407788574),
    (calculator.vanna(spot, maturity), 0.65822482825836837),
    (calculator.volga(maturity), 9.2856964243177753),
  ]
  for (actual, expected) in values {
    @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
  }
}

///|
test "blackcalculator.cpp::testBlackCalculatorPutCallParity" {
  let forward = 100.0
  let strike = 105.0
  let std_dev = 0.25
  let discount = 0.95
  let call = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev,
    discount~,
  )
  let put = @formulas.BlackCalculator::new(
    @valuation.Put,
    strike,
    forward,
    std_dev,
    discount~,
  )
  let parity_lhs = call.value() - put.value()
  let parity_rhs = discount * (forward - strike)
  @testkit.assert_golden(parity_lhs, parity_rhs, atol=1.0e-10, rtol=0.0)
}

///|
test "blackcalculator.cpp::testBlackCalculatorEdgeCases" {
  let zero = @formulas.BlackCalculator::new(@valuation.Call, 100.0, 100.0, 0.0)
  @testkit.assert_golden(zero.value(), 0.0, atol=1.0e-10, rtol=0.0)
  let high_vol = @formulas.BlackCalculator::new(
    @valuation.Call,
    100.0,
    100.0,
    2.0,
  )
  @testkit.assert_golden(
    high_vol.value(),
    68.268949213708595,
    atol=1.0e-10,
    rtol=0.0,
  )
  let deep_itm = @formulas.BlackCalculator::new(
    @valuation.Call,
    50.0,
    100.0,
    0.20,
  )
  assert_true(deep_itm.value() >= 50.0 - 1.0e-10)
  let deep_otm = @formulas.BlackCalculator::new(
    @valuation.Call,
    150.0,
    100.0,
    0.20,
  )
  assert_true(deep_otm.value() >= 0.0 && deep_otm.value() <= 10.0)
}

///|
test "BlackCalculator cash payoff at a large strike and zero volatility" {
  let strike = 1.0e20
  let cash_payoff = 7.0
  for option_type in [@valuation.Call, @valuation.Put] {
    let payoff = @instruments.CashOrNothingPayoff::new(
      option_type, strike, cash_payoff,
    )
    let calculator = @formulas.BlackCalculator::from_payoff(payoff, strike, 0.0)
    assert_eq(calculator.value(), cash_payoff * 0.5)
    assert_eq(calculator.delta_forward(), 0.5)
    assert_eq(calculator.delta(strike), 0.5)
    assert_eq(calculator.strike_sensitivity(), -0.5)
  }
}

///|
test "BlackCalculator preserves the second strike of a gap put" {
  let second_strike = 1.00000000001
  let strike = second_strike * 1.0e6
  let forward = 0.5
  let discount = 0.95
  let maturity = 2.0
  let payoff = @instruments.GapPayoff::new(
    @valuation.Put,
    strike,
    second_strike,
  )
  let calculator = @formulas.BlackCalculator::from_payoff(
    payoff,
    forward,
    0.0,
    discount~,
  )
  // At zero volatility this put pays the second strike minus the forward.
  @testkit.assert_golden(
    calculator.value(),
    discount * (second_strike - forward),
    atol=1.0e-13,
    rtol=0.0,
  )
  @testkit.assert_golden(
    calculator.rho(maturity),
    -maturity * discount * second_strike,
    atol=1.0e-13,
    rtol=0.0,
  )
  assert_eq(calculator.delta_forward(), -discount)
}

///|
test "striked payoff objects expose an optional second strike" {
  let vanilla : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
    @valuation.Call,
    100.0,
  )
  let super_fund : &@instruments.StrikedTypePayoff = @instruments.SuperFundPayoff::new(
    100.0, 110.0,
  )
  assert_eq(@instruments.StrikedTypePayoff::second_strike(vanilla), None)
  assert_eq(
    @instruments.StrikedTypePayoff::second_strike(super_fund),
    Some(110.0),
  )
}

///|
test "blackcalculator.cpp::testBlackCalculatorNumericalDerivatives" {
  let forward = 100.0
  let strike = 100.0
  let std_dev = 0.20
  let discount = 0.95
  let maturity = 1.0
  let bump = 1.0e-4
  let tolerance = 1.0e-3
  let calculator = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev,
    discount~,
  )
  let up = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward + bump,
    std_dev,
    discount~,
  )
  let down = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward - bump,
    std_dev,
    discount~,
  )
  let numerical_delta = (up.value() - down.value()) / (2.0 * bump)
  @testkit.assert_golden(
    calculator.delta_forward(),
    numerical_delta,
    atol=tolerance,
    rtol=0.0,
  )
  let numerical_gamma = (up.delta_forward() - down.delta_forward()) /
    (2.0 * bump)
  @testkit.assert_golden(
    calculator.gamma_forward(),
    numerical_gamma,
    atol=tolerance,
    rtol=0.0,
  )
  let numerical_vanna = (up.vega(maturity) - down.vega(maturity)) / (2.0 * bump)
  @testkit.assert_golden(
    calculator.vanna(forward, maturity),
    numerical_vanna,
    atol=tolerance,
    rtol=0.0,
  )
  let vol_up = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev + bump,
    discount~,
  )
  let vol_down = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev - bump,
    discount~,
  )
  let numerical_volga = (vol_up.vega(maturity) - vol_down.vega(maturity)) /
    (2.0 * bump)
  @testkit.assert_golden(
    calculator.volga(maturity),
    numerical_volga,
    atol=tolerance,
    rtol=0.0,
  )
}

///|
test "blackcalculator.cpp::testBlackCalculatorZeroVolatilityGreeks" {
  let forward = 100.0
  let discount = 1.0
  let spot = 98.0
  let maturity = 1.0
  let tolerance = 1.0e-10
  let cases = [
    (@valuation.Call, 90.0, 1.0),
    (@valuation.Put, 110.0, -1.0),
    (@valuation.Call, 100.0, 0.5),
    (@valuation.Put, 100.0, -0.5),
    (@valuation.Call, 110.0, 0.0),
    (@valuation.Put, 90.0, 0.0),
  ]
  for (option_type, strike, _) in cases {
    let calculator = @formulas.BlackCalculator::new(
      option_type,
      strike,
      forward,
      0.0,
      discount~,
    )
    let delta_forward = calculator.delta_forward()
    let delta = calculator.delta(spot)
    let gamma_forward = calculator.gamma_forward()
    let gamma = calculator.gamma(spot)
    let vega = calculator.vega(maturity)
    let theta = calculator.theta(spot, maturity)
    let rho = calculator.rho(maturity)
    let dividend_rho = calculator.dividend_rho(maturity)
    assert_true(
      delta_forward.is_finite() &&
      delta.is_finite() &&
      gamma_forward.is_finite() &&
      gamma.is_finite() &&
      vega.is_finite() &&
      theta.is_finite() &&
      rho.is_finite() &&
      dividend_rho.is_finite(),
    )
    @testkit.assert_golden(gamma_forward, 0.0, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(gamma, 0.0, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(vega, 0.0, atol=tolerance, rtol=0.0)
    if option_type == @valuation.Call && strike < forward * 0.95 {
      assert_true(delta_forward >= 0.99 && delta_forward <= 1.01)
    }
    if option_type == @valuation.Call && strike > forward * 1.05 {
      @testkit.assert_golden(delta_forward, 0.0, atol=tolerance, rtol=0.0)
    }
    assert_true(
      calculator.strike_sensitivity().is_finite() &&
      calculator.strike_gamma().is_finite(),
    )
    @testkit.assert_golden(
      calculator.vanna(spot, maturity),
      0.0,
      atol=tolerance,
      rtol=0.0,
    )
    @testkit.assert_golden(
      calculator.volga(maturity),
      0.0,
      atol=tolerance,
      rtol=0.0,
    )
  }
  let small_vol = @formulas.BlackCalculator::new(
    @valuation.Call,
    100.0,
    forward,
    1.0e-12,
    discount~,
  )
  assert_true(
    small_vol.delta_forward().is_finite() &&
    small_vol.gamma_forward().is_finite() &&
    small_vol.vega(maturity).is_finite(),
  )
  @testkit.assert_golden(
    small_vol.delta_forward(),
    discount * 0.5,
    atol=0.1,
    rtol=0.0,
  )
}
