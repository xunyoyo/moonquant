// Ported from QuantLib v1.44 ql/experimental/volatility/sviinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
test "SVI specs expose the constructed smile section" {
  let specs = @volatility.SviSpecs::new()
  let params = @linear_algebra.QlArray::from_iter(
    [0.04, 0.1, 0.3, -0.4, 0.0].iter(),
  )
  let section : @volatility.SviSmileSection = specs.instance(
    1.0,
    100.0,
    params,
    @linear_algebra.QlArray::new(0),
  )
  assert_eq(section.atm_level(), 100.0)
  let variance = @vol_base.SmileSection::variance(section, 100.0)
  @testkit.assert_golden(variance, 0.07, atol=1.0e-12, rtol=0.0)
}

///|
test "SVI model instances convert to requested normal volatility" {
  let specs = @volatility.SviSpecs::new()
  let params = @linear_algebra.QlArray::from_iter(
    [0.04, 0.0, 0.3, 0.0, 0.0].iter(),
  )
  let model = specs.instance(
    1.0,
    100.0,
    params,
    @linear_algebra.QlArray::new(0),
  )
  let normal_vol = @parametric.XABRModelInstance::volatility(
    model,
    100.0,
    @vol_base.Normal,
  )
  @testkit.assert_golden(normal_vol, 19.9667, atol=1.0e-4, rtol=0.0)
  @testkit.assert_golden(
    @parametric.XABRModelInstance::volatility(
      model,
      100.0,
      @vol_base.ShiftedLognormal,
    ),
    0.20,
    atol=1.0e-12,
    rtol=0.0,
  )
}

///|
test "SVI interpolation calibrates a free variance level" {
  let strikes = [80.0, 90.0, 100.0, 110.0, 120.0]
  let forward = 100.0
  let expiry = 1.0
  let smile : &@vol_base.SmileSection = @volatility.SviSmileSection::with_exercise_time(
    expiry,
    forward,
    [0.04, 0.1, 0.3, -0.4, 0.0],
  )
  let vols = strikes.map(strike => smile.volatility(strike))
  let interpolation = @volatility.SviInterpolation::new(
    strikes,
    vols,
    expiry,
    @ref.Ref(forward),
    0.05,
    0.1,
    0.3,
    -0.4,
    0.0,
    false,
    true,
    true,
    true,
    true,
  )
  interpolation.update()
  @testkit.assert_golden(interpolation.a(), 0.04, atol=1.0e-8, rtol=0.0)
  assert_eq(interpolation.b(), 0.1)
  @testkit.assert_golden(interpolation.sigma(), 0.3, atol=1.0e-15, rtol=0.0)
  assert_eq(interpolation.rho(), -0.4)
  assert_eq(interpolation.m(), 0.0)
  for i, strike in strikes {
    @testkit.assert_golden(
      interpolation.call(strike),
      vols[i],
      atol=1.0e-8,
      rtol=0.0,
    )
  }
}
