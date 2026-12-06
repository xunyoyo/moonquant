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
