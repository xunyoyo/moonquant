// Ported from QuantLib v1.44 test-suite/bacheliercalculator.cpp.
// Ported from QuantLib v1.44 test-suite/blackcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "bacheliercalculator.cpp::testBachelierCalculatorBasicValues" {
  let cases = [
    (@valuation.Call, 100.0, 100.0, 20.0, 1.0, 1.0e-8, 7.9788456080286538),
    (@valuation.Put, 100.0, 100.0, 20.0, 1.0, 1.0e-8, 7.9788456080286538),
    (@valuation.Call, 90.0, 100.0, 20.0, 1.0, 1.0e-8, 13.955931148026121),
    (@valuation.Put, 110.0, 100.0, 20.0, 1.0, 1.0e-8, 13.955931148026121),
    (@valuation.Call, 110.0, 100.0, 20.0, 1.0, 1.0e-8, 3.9559311480261217),
    (@valuation.Put, 90.0, 100.0, 20.0, 1.0, 1.0e-8, 3.9559311480261217),
    (@valuation.Call, 100.0, 100.0, 0.0, 1.0, 1.0e-8, 0.0),
    (@valuation.Put, 100.0, 100.0, 0.0, 1.0, 1.0e-8, 0.0),
    (@valuation.Call, 0.0, 100.0, 20.0, 1.0, 1.0e-8, 100.00000106923312),
  ]
  for
    (option_type, strike, forward, std_dev, discount, tolerance, expected) in cases {
    let calculator = @formulas.BachelierCalculator::new(
      option_type,
      strike,
      forward,
      std_dev,
      discount~,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
    let payoff_calculator = @formulas.BachelierCalculator::from_payoff(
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
test "bacheliercalculator.cpp::testBachelierCalculatorGreeks" {
  let calculator = @formulas.BachelierCalculator::new(
    @valuation.Call,
    105.0,
    100.0,
    20.0,
    discount=0.95,
  )
  let spot = 98.0
  let maturity = 1.0
  let tolerance = 1.0e-6
  let values = [
    (calculator.delta(spot), 0.38900917408288),
    (calculator.delta_forward(), 0.38122899060122245),
    (calculator.gamma(spot), 0.019124047842706517),
    (calculator.gamma_forward(), 0.018366735548135338),
    (calculator.theta(spot, maturity), -4.3159316452046594),
    (calculator.vega(maturity), 0.36733471096270676),
    (calculator.rho(maturity), 32.682349793874224),
    (calculator.elasticity(spot), 7.0071783554334042),
    (calculator.elasticity_forward(), 7.0071783554334051),
    (calculator.itm_cash_probability(), 0.4012936743170763),
    (calculator.itm_asset_probability(), 0.4012936743170763),
    (calculator.dividend_rho(maturity), -38.122899060122243),
    (calculator.strike_sensitivity(), -0.38122899060122245),
    (calculator.strike_gamma(), 0.018366735548135338),
    (calculator.vanna(maturity), 0.0048333514600356151),
    (calculator.volga(maturity), 0.0011479209717584586),
  ]
  for (actual, expected) in values {
    @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
  }
}

///|
test "bacheliercalculator.cpp::testBachelierCalculatorPutCallParity" {
  let forward = 100.0
  let strike = 105.0
  let std_dev = 25.0
  let discount = 0.95
  let call = @formulas.BachelierCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev,
    discount~,
  )
  let put = @formulas.BachelierCalculator::new(
    @valuation.Put,
    strike,
    forward,
    std_dev,
    discount~,
  )
  @testkit.assert_golden(
    call.value() - put.value(),
    discount * (forward - strike),
    atol=1.0e-10,
    rtol=0.0,
  )
}

///|
test "bacheliercalculator.cpp::testBachelierCalculatorEdgeCases" {
  let zero = @formulas.BachelierCalculator::new(
    @valuation.Call,
    100.0,
    100.0,
    0.0,
  )
  @testkit.assert_golden(zero.value(), 0.0, atol=1.0e-8, rtol=0.0)
  let high_vol = @formulas.BachelierCalculator::new(
    @valuation.Call,
    100.0,
    100.0,
    200.0,
  )
  @testkit.assert_golden(
    high_vol.value(),
    79.788456080286537,
    atol=1.0e-8,
    rtol=0.0,
  )
  let negative_strike = @formulas.BachelierCalculator::new(
    @valuation.Call,
    -50.0,
    100.0,
    20.0,
  )
  assert_true(negative_strike.value() >= 150.0 - 10.0)
  let negative_forward = @formulas.BachelierCalculator::new(
    @valuation.Call,
    50.0,
    -100.0,
    20.0,
  )
  assert_true(negative_forward.value() >= -150.0 + 10.0)
  let deep_itm = @formulas.BachelierCalculator::new(
    @valuation.Call,
    50.0,
    100.0,
    20.0,
  )
  assert_true(deep_itm.value() >= 50.0 - 1.0e-8)
  let deep_otm = @formulas.BachelierCalculator::new(
    @valuation.Call,
    150.0,
    100.0,
    20.0,
  )
  @testkit.assert_golden(
    deep_otm.value(),
    0.040082743582562863,
    atol=1.0e-8,
    rtol=0.0,
  )
}

///|
test "bacheliercalculator.cpp::testBachelierCalculatorNumericalDerivatives" {
  let forward = 100.0
  let strike = 100.0
  let std_dev = 20.0
  let discount = 0.95
  let maturity = 1.0
  let bump = 1.0e-4
  let tolerance = 1.0e-3
  let calculator = @formulas.BachelierCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev,
    discount~,
  )
  let up = @formulas.BachelierCalculator::new(
    @valuation.Call,
    strike,
    forward + bump,
    std_dev,
    discount~,
  )
  let down = @formulas.BachelierCalculator::new(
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
  let vol_up = @formulas.BachelierCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev + bump,
    discount~,
  )
  let vol_down = @formulas.BachelierCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev - bump,
    discount~,
  )
  let numerical_vega = (vol_up.value() - vol_down.value()) / (2.0 * bump)
  @testkit.assert_golden(
    calculator.vega(maturity),
    numerical_vega * maturity.sqrt(),
    atol=tolerance,
    rtol=0.0,
  )
  let up_vega = up.vega(maturity)
  let down_vega = down.vega(maturity)
  @testkit.assert_golden(
    calculator.vanna(maturity),
    (up_vega - down_vega) / (2.0 * bump),
    atol=tolerance,
    rtol=0.0,
  )
  @testkit.assert_golden(
    calculator.volga(maturity),
    (vol_up.vega(maturity) - vol_down.vega(maturity)) / (2.0 * bump),
    atol=tolerance,
    rtol=0.0,
  )
}

///|
test "bacheliercalculator.cpp::testBachelierCalculatorAgainstAnalyticalFormula" {
  let forward = 100.0
  let strike = 95.0
  let std_dev = 15.0
  let discount = 0.98
  let calculator = @formulas.BachelierCalculator::new(
    @valuation.Call,
    strike,
    forward,
    std_dev,
    discount~,
  )
  let d = (forward - strike) / std_dev
  let normal = @distributions.CumulativeNormalDistribution::new()
  let density = @distributions.NormalDistribution::new()
  let analytical = discount *
    ((forward - strike) * normal.evaluate(d) + std_dev * density.evaluate(d))
  @testkit.assert_golden(calculator.value(), analytical, atol=1.0e-10, rtol=0.0)
}

///|
test "bacheliercalculator.cpp::testBachelierCalculatorZeroVolatilityGreeks" {
  let forward = 100.0
  let spot = 98.0
  let maturity = 1.0
  let tolerance = 1.0e-10
  let cases = [
    (@valuation.Call, 90.0, 1.0),
    (@valuation.Put, 110.0, -1.0),
    (@valuation.Call, 100.0, 0.5),
    (@valuation.Put, 100.0, -0.5),
    (@valuation.Call, 90.0, 1.0),
    (@valuation.Put, 110.0, -1.0),
    (@valuation.Call, -10.0, 1.0),
    (@valuation.Put, 200.0, -1.0),
  ]
  for (option_type, strike, _) in cases {
    let calculator = @formulas.BachelierCalculator::new(
      option_type, strike, forward, 0.0,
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
    if option_type == @valuation.Call && strike < forward - 5.0 {
      assert_true(delta_forward >= 0.99 && delta_forward <= 1.01)
    }
    if option_type == @valuation.Call && strike > forward + 5.0 {
      @testkit.assert_golden(delta_forward, 0.0, atol=tolerance, rtol=0.0)
    }
    assert_true(
      calculator.strike_sensitivity().is_finite() &&
      calculator.strike_gamma().is_finite(),
    )
    let expected_probability = if option_type == @valuation.Call {
      if forward > strike {
        1.0
      } else if forward == strike {
        0.5
      } else {
        0.0
      }
    } else if forward < strike {
      1.0
    } else if forward == strike {
      0.5
    } else {
      0.0
    }
    let itm_cash_probability = calculator.itm_cash_probability()
    assert_true(itm_cash_probability.is_finite())
    @testkit.assert_golden(
      itm_cash_probability,
      expected_probability,
      atol=tolerance,
      rtol=0.0,
    )
    assert_true(calculator.itm_asset_probability().is_finite())
    @testkit.assert_golden(
      calculator.vanna(maturity),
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
}

///|
test "bacheliercalculator.cpp::testBachelierVsBlackConvergence" {
  let forward = 100.0
  let strike = 100.0
  let relative_vol = 0.01
  let absolute_vol = relative_vol * forward
  let bachelier = @formulas.BachelierCalculator::new(
    @valuation.Call,
    strike,
    forward,
    absolute_vol,
  )
  let black = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward,
    relative_vol,
  )
  let relative_error = (bachelier.value() - black.value()).abs() / black.value()
  assert_true(relative_error <= 1.0e-2)
}
