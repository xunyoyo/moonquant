///|
test "ZABR specs fill defaults and guess only free parameters" {
  let specs : &@parametric.XABRModel = @zabr.ZabrSpecs::new(
    ZabrShortMaturityLognormal,
  )
  let parameters = @linear_algebra.QlArray::new(5, fill=@base.null())
  let fixed = [false, true, false, true, false]
  let additional = @linear_algebra.QlArray::new(0)
  let forward = 0.04
  assert_eq(specs.dimension(), 5)
  specs.default_values(parameters, fixed, forward, 1.0, additional)
  @testkit.assert_golden(parameters[0], 0.04, atol=1.0e-15, rtol=0.0)
  assert_eq(parameters[1], 0.5)
  assert_eq(parameters[2], 0.4.sqrt())
  assert_eq(parameters[3], 0.0)
  assert_eq(parameters[4], 1.0)

  let sequence = @linear_algebra.QlArray::from_buffer([0.25, 0.5, 0.75])
  specs.guess(parameters, fixed, forward, 1.0, sequence, additional)
  let expected_alpha = ((1.0 - 2.0e-6) * 0.25 + 1.0e-6) * 0.2
  @testkit.assert_golden(parameters[0], expected_alpha, atol=1.0e-15, rtol=0.0)
  assert_eq(parameters[1], 0.5)
  assert_eq(parameters[2], 1.5 * 0.5 + 1.0e-6)
  assert_eq(parameters[3], 0.0)
  assert_eq(parameters[4], 1.5)

  let transformed = specs.inverse(parameters, fixed, parameters, forward)
  let restored = specs.direct(transformed, fixed, parameters, forward)
  for i in 0..<5 {
    @testkit.assert_golden(restored[i], parameters[i], atol=1.0e-14, rtol=0.0)
  }
}

///|
test "ZABR interpolation calibrates alpha through XABR" {
  let expiry = 1.0
  let forward = @ref.Ref(0.04)
  let alpha = 0.08
  let beta = 0.7
  let nu = 0.2
  let rho = -0.3
  let gamma = 0.9
  let strikes = [0.025, 0.03, 0.04, 0.05]
  let evaluation : @zabr.ZabrEvaluation = ZabrShortMaturityLognormal
  let smile = @zabr.ZabrSmileSection::with_exercise_time(
    expiry,
    forward.val,
    [alpha, beta, nu, rho, gamma],
    evaluation,
  )
  let vols = [ for strike in strikes => smile.volatility_impl(strike) ]
  let interpolation = @zabr.ZabrInterpolation::new(
    strikes, vols, expiry, forward, 0.10, beta, nu, rho, gamma, false, true, true,
    true, true, evaluation,
  )
  assert_true(@base.is_null(interpolation.rms_error()))
  assert_eq(interpolation.alpha(), 0.10)
  interpolation.update()
  @testkit.assert_golden(interpolation.alpha(), alpha, atol=1.0e-8, rtol=0.0)
  for
    (actual, expected) in [
      (interpolation.beta(), beta),
      (interpolation.nu(), nu),
      (interpolation.rho(), rho),
      (interpolation.gamma(), gamma),
    ] {
    @testkit.assert_golden(actual, expected, atol=1.0e-14, rtol=0.0)
  }
  assert_true(interpolation.rms_error() < 1.0e-8)
  assert_true(interpolation.max_error() < 1.0e-8)
  let vega = Array::make(strikes.length(), 0.0)
  let mut total_vega = 0.0
  for i, strike in strikes {
    let vol = vols[i]
    let weight = @formulas.black_formula_std_dev_derivative(
      strike,
      forward.val,
      (vol * vol * expiry).sqrt(),
    )
    vega[i] = weight
    total_vega += weight
    @testkit.assert_golden(
      interpolation.call(strike),
      vol,
      atol=1.0e-8,
      rtol=0.0,
    )
  }
  let weights = interpolation.interpolation_weights()
  for i, weight in vega {
    @testkit.assert_golden(
      weights[i],
      weight / total_vega,
      atol=1.0e-14,
      rtol=0.0,
    )
  }
  weights[0] = -1.0
  assert_true(interpolation.interpolation_weights()[0] > 0.0)
}

///|
test "ZABR factory keeps the evaluation mode and defaults to unweighted fitting" {
  let strikes = [-0.001, 0.04, 0.05]
  let vols = [0.2, 0.2, 0.2]
  let factory = @zabr.Zabr::new(
    1.0,
    0.04,
    0.08,
    0.7,
    0.2,
    -0.3,
    0.9,
    true,
    true,
    true,
    true,
    true,
    ZabrShortMaturityNormal,
  )
  let interpolation = factory.interpolate(strikes, vols)
  // Black vega rejects the negative strike, so this update requires the
  // factory's unweighted default. ZABR's normal evaluation returns zero there.
  interpolation.update()
  assert_eq(interpolation.call(strikes[0]), 0.0)
  let smile = @zabr.ZabrSmileSection::with_exercise_time(
    1.0,
    0.04,
    [0.08, 0.7, 0.2, -0.3, 0.9],
    ZabrShortMaturityNormal,
  )
  assert_eq(interpolation.call(0.04), smile.volatility_impl(0.04))
  assert_eq(interpolation.call(0.05), smile.volatility_impl(0.05))
  assert_true(@zabr.ZABR_GLOBAL)
}
