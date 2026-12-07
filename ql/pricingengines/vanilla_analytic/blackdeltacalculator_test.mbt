// Ported from QuantLib v1.44 test-suite/blackdeltacalculator.cpp.

///|
test "blackdeltacalculator.cpp::testDeltaValues" {
  let cases = [
    (
      @valuation.Call,
      @quotes.Spot,
      1.421,
      0.997306,
      0.992266,
      0.1180654,
      1.608080,
      0.15,
    ),
    (
      @valuation.Call,
      @quotes.PaSpot,
      1.421,
      0.997306,
      0.992266,
      0.1180654,
      1.600545,
      0.15,
    ),
    (
      @valuation.Call,
      @quotes.Fwd,
      1.421,
      0.997306,
      0.992266,
      0.1180654,
      1.609029,
      0.15,
    ),
    (
      @valuation.Call,
      @quotes.PaFwd,
      1.421,
      0.997306,
      0.992266,
      0.1180654,
      1.601550,
      0.15,
    ),
    (
      @valuation.Call,
      @quotes.Spot,
      122.121,
      0.9695434,
      0.9872347,
      0.0887676,
      119.8031,
      0.67,
    ),
    (
      @valuation.Call,
      @quotes.PaSpot,
      122.121,
      0.9695434,
      0.9872347,
      0.0887676,
      117.7096,
      0.67,
    ),
    (
      @valuation.Call,
      @quotes.Fwd,
      122.121,
      0.9695434,
      0.9872347,
      0.0887676,
      120.0592,
      0.67,
    ),
    (
      @valuation.Call,
      @quotes.PaFwd,
      122.121,
      0.9695434,
      0.9872347,
      0.0887676,
      118.0532,
      0.67,
    ),
    (
      @valuation.Put,
      @quotes.Spot,
      3.4582,
      0.99979,
      0.9250616,
      0.3199034,
      4.964924,
      -0.821,
    ),
    (
      @valuation.Put,
      @quotes.PaSpot,
      3.4582,
      0.99979,
      0.9250616,
      0.3199034,
      3.778327,
      -0.821,
    ),
    (
      @valuation.Put,
      @quotes.Fwd,
      3.4582,
      0.99979,
      0.9250616,
      0.3199034,
      4.51896,
      -0.821,
    ),
    (
      @valuation.Put,
      @quotes.PaFwd,
      3.4582,
      0.99979,
      0.9250616,
      0.3199034,
      3.65728,
      -0.821,
    ),
    (
      @valuation.Put,
      @quotes.Spot,
      103.0,
      0.99482,
      0.98508,
      0.07247845,
      97.47,
      -0.25,
    ),
    (
      @valuation.Put,
      @quotes.PaSpot,
      103.0,
      0.99482,
      0.98508,
      0.07247845,
      97.22,
      -0.25,
    ),
  ]
  for
    (option_type, delta_type, spot, ddf, fdf, std_dev, strike, expected) in cases {
    let calculator = @formulas.BlackDeltaCalculator::new(
      option_type, delta_type, spot, ddf, fdf, std_dev,
    )
    @testkit.assert_golden(
      calculator.delta_from_strike(strike),
      expected,
      atol=1.0e-3,
      rtol=0.0,
    )
    @testkit.assert_golden(
      calculator.strike_from_delta(expected),
      strike,
      atol=1.0e-2,
      rtol=0.0,
    )
  }
}

///|
test "blackdeltacalculator.cpp::testDeltaPriceConsistency" {
  let cases = [
    (@valuation.Call, 0.9123, 1.2212, 0.0231, 0.0000, 0.25, 0.301),
    (@valuation.Call, 0.9234, 1.2212, 0.0231, 0.0000, 0.35, 0.111),
    (@valuation.Call, 0.9783, 1.2212, 0.0231, 0.0000, 0.45, 0.071),
    (@valuation.Call, 1.0000, 1.2212, 0.0231, 0.0000, 0.55, 0.082),
    (@valuation.Call, 1.1230, 1.2212, 0.0231, 0.0000, 0.65, 0.012),
    (@valuation.Call, 1.2212, 1.2212, 0.0231, 0.0000, 0.75, 0.129),
    (@valuation.Call, 1.3212, 1.2212, 0.0231, 0.0000, 0.85, 0.034),
    (@valuation.Call, 1.3923, 1.2212, 0.0131, 0.2344, 0.95, 0.001),
    (@valuation.Call, 1.3455, 1.2212, 0.0000, 0.0000, 1.00, 0.127),
    (@valuation.Put, 0.9123, 1.2212, 0.0231, 0.0000, 0.25, 0.301),
    (@valuation.Put, 0.9234, 1.2212, 0.0231, 0.0000, 0.35, 0.111),
    (@valuation.Put, 0.9783, 1.2212, 0.0231, 0.0000, 0.45, 0.071),
    (@valuation.Put, 1.0000, 1.2212, 0.0231, 0.0000, 0.55, 0.082),
    (@valuation.Put, 1.1230, 1.2212, 0.0231, 0.0000, 0.65, 0.012),
    (@valuation.Put, 1.2212, 1.2212, 0.0231, 0.0000, 0.75, 0.129),
    (@valuation.Put, 1.3212, 1.2212, 0.0231, 0.0000, 0.85, 0.034),
    (@valuation.Put, 1.3923, 1.2212, 0.0131, 0.2344, 0.95, 0.001),
    (@valuation.Put, 1.3455, 1.2212, 0.0000, 0.0000, 1.00, 0.127),
    (@valuation.Put, 1.3455, 1.2212, 0.0000, 0.0000, 0.50, 0.000),
    (@valuation.Put, 0.0000, 1.2212, 0.0000, 0.0000, 1.50, 0.133),
    (@valuation.Put, 0.0000, 1.2212, 0.0000, 0.0000, 1.00, 0.133),
  ]
  for (option_type, strike, spot, q, r, t, vol) in cases {
    let domestic = @math.exp(-r * t)
    let foreign = @math.exp(-q * t)
    let std_dev = vol * t.sqrt()
    let calculator = @formulas.BlackDeltaCalculator::new(
      option_type,
      @quotes.PaSpot,
      spot,
      domestic,
      foreign,
      std_dev,
    )
    let black = @formulas.BlackScholesCalculator::new(
      option_type, strike, spot, foreign, std_dev, domestic,
    )
    let delta = if std_dev > 0.0 {
      black.delta()
    } else {
      let forward = spot * foreign / domestic
      match option_type {
        Call => if forward > strike { 1.0 } else { 0.0 }
        Put => if forward < strike { -1.0 } else { 0.0 }
      }
    }
    let expected = delta - black.value() / spot
    @testkit.assert_golden(
      calculator.delta_from_strike(strike),
      expected,
      atol=1.0e-10,
      rtol=0.0,
    )
    calculator.set_delta_type(@quotes.PaFwd)
    @testkit.assert_golden(
      calculator.delta_from_strike(strike),
      expected / foreign,
      atol=1.0e-10,
      rtol=0.0,
    )
    calculator.set_delta_type(@quotes.Spot)
    @testkit.assert_golden(
      calculator.delta_from_strike(strike),
      delta,
      atol=1.0e-10,
      rtol=0.0,
    )
  }
}

///|
test "blackdeltacalculator.cpp::testAtmCalcs" {
  let cases = [
    (@quotes.Spot, 1.421, 0.997306, 0.992266, 0.1180654),
    (@quotes.PaSpot, 1.421, 0.997306, 0.992266, 0.1180654),
    (@quotes.Fwd, 1.421, 0.997306, 0.992266, 0.1180654),
    (@quotes.PaFwd, 1.421, 0.997306, 0.992266, 0.1180654),
    (@quotes.Spot, 122.121, 0.9695434, 0.9872347, 0.0887676),
    (@quotes.PaSpot, 122.121, 0.9695434, 0.9872347, 0.0887676),
    (@quotes.Fwd, 122.121, 0.9695434, 0.9872347, 0.0887676),
    (@quotes.PaFwd, 122.121, 0.9695434, 0.9872347, 0.0887676),
    (@quotes.Spot, 3.4582, 0.99979, 0.9250616, 0.3199034),
    (@quotes.PaSpot, 3.4582, 0.99979, 0.9250616, 0.3199034),
    (@quotes.Fwd, 3.4582, 0.99979, 0.9250616, 0.3199034),
    (@quotes.PaFwd, 3.4582, 0.99979, 0.9250616, 0.3199034),
    (@quotes.Spot, 103.0, 0.99482, 0.98508, 0.07247845),
    (@quotes.PaSpot, 103.0, 0.99482, 0.98508, 0.07247845),
    (@quotes.Fwd, 103.0, 0.99482, 0.98508, 0.0),
    (@quotes.Spot, 103.0, 0.99482, 0.98508, 0.0),
  ]
  for (delta_type, spot, ddf, fdf, std_dev) in cases {
    let calculator = @formulas.BlackDeltaCalculator::new(
      @valuation.Call,
      delta_type,
      spot,
      ddf,
      fdf,
      std_dev,
    )
    for atm_type in [@quotes.Spot, @quotes.Fwd, @quotes.PaSpot, @quotes.PaFwd] {
      calculator.set_delta_type(atm_type)
      let strike = calculator.atm_strike(@quotes.AtmDeltaNeutral)
      let call_delta = calculator.delta_from_strike(strike)
      calculator.set_option_type(@valuation.Put)
      let put_delta = calculator.delta_from_strike(strike)
      calculator.set_option_type(@valuation.Call)
      @testkit.assert_golden(call_delta + put_delta, 0.0, atol=1.0e-2, rtol=0.0)
    }
    let forward = spot * fdf / ddf
    @testkit.assert_golden(
      calculator.atm_strike(@quotes.AtmFwd),
      forward,
      atol=1.0e-2,
      rtol=0.0,
    )
    calculator.set_delta_type(@quotes.Fwd)
    @testkit.assert_golden(
      calculator
      .delta_from_strike(calculator.atm_strike(@quotes.AtmPutCall50))
      .abs(),
      0.5,
      atol=1.0e-2,
      rtol=0.0,
    )
  }
}

///|
test "blackdeltacalculator.cpp::testPutCallParity" {
  let cases = [
    (65.00, 60.00, 0.00, 0.08, 0.25, 0.30),
    (95.00, 100.00, 0.05, 0.10, 0.50, 0.20),
    (19.00, 19.00, 0.10, 0.10, 0.75, 0.28),
    (19.00, 19.00, 0.10, 0.10, 0.75, 0.28),
    (1.60, 1.56, 0.08, 0.06, 0.50, 0.12),
    (70.00, 75.00, 0.05, 0.10, 0.50, 0.35),
    (100.0, 90.0, 0.10, 0.10, 0.10, 0.15),
    (100.0, 100.0, 0.10, 0.10, 0.10, 0.15),
    (100.0, 110.0, 0.10, 0.10, 0.10, 0.15),
    (100.0, 90.0, 0.10, 0.10, 0.10, 0.25),
    (100.0, 100.0, 0.10, 0.10, 0.10, 0.25),
    (100.0, 110.0, 0.10, 0.10, 0.10, 0.25),
    (100.0, 90.0, 0.10, 0.10, 0.10, 0.35),
    (100.0, 100.0, 0.10, 0.10, 0.10, 0.35),
    (100.0, 110.0, 0.10, 0.10, 0.10, 0.35),
    (100.0, 90.0, 0.10, 0.10, 0.50, 0.15),
    (100.0, 100.0, 0.10, 0.10, 0.50, 0.15),
    (100.0, 110.0, 0.10, 0.10, 0.50, 0.15),
    (100.0, 90.0, 0.10, 0.10, 0.50, 0.25),
    (100.0, 100.0, 0.10, 0.10, 0.50, 0.25),
    (100.0, 110.0, 0.10, 0.10, 0.50, 0.25),
    (100.0, 90.0, 0.10, 0.10, 0.50, 0.35),
    (100.0, 100.0, 0.10, 0.10, 0.50, 0.35),
    (100.0, 110.0, 0.10, 0.10, 0.50, 0.35),
    (100.0, 90.0, 0.10, 0.10, 0.10, 0.15),
    (100.0, 100.0, 0.10, 0.10, 0.10, 0.15),
    (100.0, 110.0, 0.10, 0.10, 0.10, 0.15),
    (100.0, 90.0, 0.10, 0.10, 0.10, 0.25),
    (100.0, 100.0, 0.10, 0.10, 0.10, 0.25),
    (100.0, 110.0, 0.10, 0.10, 0.10, 0.25),
    (100.0, 90.0, 0.10, 0.10, 0.10, 0.35),
    (100.0, 100.0, 0.10, 0.10, 0.10, 0.35),
    (100.0, 110.0, 0.10, 0.10, 0.10, 0.35),
    (100.0, 90.0, 0.10, 0.10, 0.50, 0.15),
    (100.0, 100.0, 0.10, 0.10, 0.50, 0.15),
    (100.0, 110.0, 0.10, 0.10, 0.50, 0.15),
    (100.0, 90.0, 0.10, 0.10, 0.50, 0.25),
    (100.0, 100.0, 0.10, 0.10, 0.50, 0.25),
    (100.0, 110.0, 0.10, 0.10, 0.50, 0.25),
    (100.0, 90.0, 0.10, 0.10, 0.50, 0.35),
    (100.0, 100.0, 0.10, 0.10, 0.50, 0.35),
    (100.0, 110.0, 0.10, 0.10, 0.50, 0.35),
    (40.00, 42.00, 0.08, 0.04, 0.75, 0.35),
  ]
  for (strike, spot, q, r, t, volatility) in cases {
    let domestic = @math.exp(-r * t)
    let foreign = @math.exp(-q * t)
    let forward = spot * foreign / domestic
    let std_dev = volatility * t.sqrt()
    let calculator = @formulas.BlackDeltaCalculator::new(
      @valuation.Call,
      @quotes.Spot,
      spot,
      domestic,
      foreign,
      std_dev,
    )
    let call_spot = calculator.delta_from_strike(strike)
    calculator.set_option_type(@valuation.Put)
    let put_spot = calculator.delta_from_strike(strike)
    @testkit.assert_golden(
      call_spot - put_spot,
      foreign,
      atol=1.0e-10,
      rtol=0.0,
    )
    calculator.set_option_type(@valuation.Call)
    calculator.set_delta_type(@quotes.Fwd)
    let call_fwd = calculator.delta_from_strike(strike)
    calculator.set_option_type(@valuation.Put)
    let put_fwd = calculator.delta_from_strike(strike)
    @testkit.assert_golden(call_fwd - put_fwd, 1.0, atol=1.0e-10, rtol=0.0)
    calculator.set_option_type(@valuation.Call)
    calculator.set_delta_type(@quotes.PaSpot)
    let call_pa_spot = calculator.delta_from_strike(strike)
    calculator.set_option_type(@valuation.Put)
    let put_pa_spot = calculator.delta_from_strike(strike)
    @testkit.assert_golden(
      call_pa_spot - put_pa_spot,
      foreign * strike / forward,
      atol=1.0e-10,
      rtol=0.0,
    )
    calculator.set_option_type(@valuation.Call)
    calculator.set_delta_type(@quotes.PaFwd)
    let call_pa_fwd = calculator.delta_from_strike(strike)
    calculator.set_option_type(@valuation.Put)
    let put_pa_fwd = calculator.delta_from_strike(strike)
    @testkit.assert_golden(
      call_pa_fwd - put_pa_fwd,
      strike / forward,
      atol=1.0e-10,
      rtol=0.0,
    )
  }
}
