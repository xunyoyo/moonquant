// Ported from QuantLib v1.44 test-suite/noarbsabr.cpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
test "noarbsabr reproduces absorption at grid points" {
  // With forward = 1, alpha is the tabulated sigmaI.
  let samples = [
    (0.25, 1.0, 0.01, 0.1, 0.75, 60342.0),
    (0.25, 1.0, 0.5, 0.1, 0.75, 85.0),
    (30.0, 0.05, 0.9, 0.8, -0.75, 42100.0),
  ]
  for (expiry, alpha, beta, nu, rho, expected) in samples {
    let d0 = @volatility.D0Interpolator::new(1.0, expiry, alpha, beta, nu, rho)
    @testkit.assert_golden(d0.call() * 2500000.0, expected, atol=0.1, rtol=0.0)
  }
}

///|
test "noarbsabr prices and density use the calibrated forward" {
  let forward = 0.0488
  let model = @volatility.NoArbSabrModel::new(
    1.0, forward, 0.026, 0.5, 0.4, -0.1,
  )
  assert_eq(model.forward(), forward)
  assert_true(model.absorption_probability() <= 1.0e-10)
  @testkit.assert_golden(
    model.numerical_forward(),
    forward,
    atol=1.0e-6,
    rtol=0.0,
  )
  @testkit.assert_golden(
    model.option_price(0.0),
    model.numerical_forward(),
    atol=1.0e-14,
    rtol=0.0,
  )
  assert_eq(model.digital_option_price(0.0), 1.0)
  assert_eq(model.density(0.0), 0.0)
  let h = 1.0e-4
  let digital = (
      model.option_price(forward - h) - model.option_price(forward + h)
    ) /
    (2.0 * h)
  @testkit.assert_golden(
    model.digital_option_price(forward),
    digital,
    atol=1.0e-3,
    rtol=0.0,
  )
  assert_true(model.density(forward) > 0.0)
}

///|
test "noarbsabr.cpp::testAbsorptionMatrix" {
  let samples = [
    (1.0, 0.01, 0.75, 0.1, 0.25, 60342.0),
    (0.8, 0.01, 0.75, 0.1, 0.25, 12148.0),
    (0.05, 0.01, 0.75, 0.1, 0.25, 0.0),
    (1.0, 0.01, 0.75, 0.1, 10.0, 1890509.0),
    (0.8, 0.01, 0.75, 0.1, 10.0, 1740233.0),
    (0.05, 0.01, 0.75, 0.1, 10.0, 0.0),
    (1.0, 0.01, 0.75, 0.1, 30.0, 2174176.0),
    (0.8, 0.01, 0.75, 0.1, 30.0, 2090672.0),
    (0.05, 0.01, 0.75, 0.1, 30.0, 31.0),
    (0.35, 0.10, -0.75, 0.1, 0.25, 0.0),
    (0.35, 0.10, -0.75, 0.1, 14.75, 1087841.0),
    (0.35, 0.10, -0.75, 0.1, 30.0, 1406569.0),
    (0.24, 0.90, 0.50, 0.8, 1.25, 27.0),
    (0.24, 0.90, 0.50, 0.8, 25.75, 167541.0),
    (0.05, 0.90, -0.75, 0.8, 2.0, 17.0),
    (0.05, 0.90, -0.75, 0.8, 30.0, 42100.0),
  ]
  let forward = 0.03
  for (sigma_i, beta, rho, nu, tau, absorptions) in samples {
    let alpha = sigma_i / @core_math.pow(forward, beta - 1.0)
    let d0 = @volatility.D0Interpolator::new(forward, tau, alpha, beta, nu, rho)
    @testkit.assert_golden(
      d0.call() * 2500000.0,
      absorptions,
      atol=0.1,
      rtol=0.0,
    )
  }
}

///|
test "noarbsabr.cpp::testConsistencyWithHagan" {
  let expiry = 1.0
  let forward = 0.0488
  let params = [0.026, 0.5, 0.4, -0.1]
  let sabr : &@vol_base.SmileSection = @parametric.SabrSmileSection::with_exercise_time(
    expiry, forward, params,
  )
  let no_arb = @volatility.NoArbSabrSmileSection::with_exercise_time(
    expiry, forward, params,
  )
  let probability = no_arb.model().absorption_probability()
  assert_true(probability >= 0.0 && probability <= 1.0e-10)
  for strike = 0.0001; strike < 0.15; strike = strike + 0.0001 {
    @testkit.assert_golden(
      no_arb.option_price(strike),
      sabr.option_price(strike),
      atol=1.0e-5,
      rtol=0.0,
    )
    @testkit.assert_golden(
      no_arb.digital_option_price(strike),
      sabr.digital_option_price(strike),
      atol=1.0e-3,
      rtol=0.0,
    )
    @testkit.assert_golden(
      no_arb.density(strike),
      sabr.density(strike),
      atol=1.0,
      rtol=0.0,
    )
  }
}
