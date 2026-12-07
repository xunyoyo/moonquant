///|
test "SABR interpolation calibrates a free alpha" {
  let strikes = [0.02, 0.03, 0.04, 0.05]
  let forward = @ref.Ref(0.035)
  let expiry = 2.0
  let alpha = 0.045
  let beta = 0.6
  let nu = 0.45
  let rho = -0.25
  let vols = []
  for strike in strikes {
    vols.push(
      @parametric.sabr_volatility(
        strike,
        forward.val,
        expiry,
        alpha,
        beta,
        nu,
        rho,
      ),
    )
  }
  let smile = @parametric.SABRInterpolation::new(
    strikes, vols, expiry, forward, 0.075, beta, nu, rho, false, true, true, true,
  )
  assert_true(@base.is_null(smile.rms_error()))
  smile.update()
  assert_true((smile.alpha() - alpha).abs() < 1.0e-8)
  assert_true((smile.beta() - beta).abs() < 1.0e-14)
  assert_true((smile.nu() - nu).abs() < 1.0e-14)
  assert_true((smile.rho() - rho).abs() < 1.0e-14)
  assert_true(smile.rms_error() < 1.0e-8)
  assert_true(smile.max_error() < 1.0e-8)
  for i, strike in strikes {
    assert_true((smile.call(strike) - vols[i]).abs() < 1.0e-8)
  }
}

///|
test "SABR interpolation uses shifted normal volatility and live forward" {
  let strikes = [-0.018, -0.01, 0.0]
  let forward = @ref.Ref(-0.01)
  let expiry = 1.5
  let shift = 0.025
  let alpha = 0.04
  let beta = 0.5
  let nu = 0.3
  let rho = -0.1
  let vols = []
  let raw_weights = []
  let mut weight_sum = 0.0
  for strike in strikes {
    let vol = @parametric.shifted_sabr_volatility(
      strike,
      forward.val,
      expiry,
      alpha,
      beta,
      nu,
      rho,
      shift,
      volatility_type=@volatility.Normal,
    )
    vols.push(vol)
    let weight = @formulas.black_formula_std_dev_derivative(
      strike,
      forward.val,
      (vol * vol * expiry).sqrt(),
      displacement=shift,
    )
    raw_weights.push(weight)
    weight_sum += weight
  }
  let smile = @parametric.SABRInterpolation::new(
    strikes,
    vols,
    expiry,
    forward,
    alpha,
    beta,
    nu,
    rho,
    true,
    true,
    true,
    true,
    shift~,
    volatility_type=@volatility.Normal,
  )
  smile.update()
  assert_eq(smile.expiry(), expiry)
  assert_eq(smile.rms_error(), 0.0)
  assert_eq(smile.max_error(), 0.0)
  assert_true(smile.end_criteria() is @optimization.Type::None)
  let weights = smile.interpolation_weights()
  for i, weight in raw_weights {
    assert_true((weights[i] - weight / weight_sum).abs() < 1.0e-14)
  }
  weights[0] = -1.0
  assert_true(smile.interpolation_weights()[0] >= 0.0)
  forward.val = -0.008
  assert_eq(smile.forward(), forward.val)
  let strike = strikes[1]
  let expected = @parametric.shifted_sabr_volatility(
    strike,
    forward.val,
    expiry,
    alpha,
    beta,
    nu,
    rho,
    shift,
    volatility_type=@volatility.Normal,
  )
  assert_eq(smile.call(strike), expected)
}

///|
test "XABR with SABRSpecs evaluates with the current forward before update" {
  let forward = @ref.Ref(0.04)
  let parameters = @linear_algebra.QlArray::from_iter(
    [0.04, 0.5, 0.3, -0.2].iter(),
  )
  let interpolation = @parametric.XABRInterpolationImpl::new(
    [0.04, 0.05],
    [0.2, 0.2],
    @parametric.SABRSpecs::new(),
    1.0,
    forward,
    parameters,
    [true, true, true, true],
    add_parameters=@linear_algebra.QlArray::new(1, fill=0.0),
  )
  forward.val = 0.05
  let expected = @parametric.sabr_volatility(
    0.05, 0.05, 1.0, 0.04, 0.5, 0.3, -0.2,
  )
  assert_eq(interpolation.value(0.05), expected)

  interpolation.update()
  forward.val = 0.04
  let expected = @parametric.sabr_volatility(
    0.05, 0.04, 1.0, 0.04, 0.5, 0.3, -0.2,
  )
  assert_eq(interpolation.value(0.05), expected)
}

///|
test "SABR factory defaults to unweighted calibration" {
  let factory = @parametric.SABR::new(
    1.0,
    0.04,
    0.04,
    0.7,
    0.3,
    -0.2,
    true,
    true,
    true,
    true,
    shift=-0.01,
  )
  // A negative shift is valid for these strikes. Black vega rejects it.
  let smile = factory.interpolate([0.03, 0.05], [0.2, 0.2])
  smile.update()
  let expected = @parametric.shifted_sabr_volatility(
    0.04, 0.04, 1.0, 0.04, 0.7, 0.3, -0.2, -0.01,
  )
  assert_eq(smile.call(0.04), expected)
  assert_true(@parametric.SABR_GLOBAL)
}

///|
test "SABR default parameters and transformed bounds" {
  let specs = @parametric.SABRSpecs::new()
  let params = @linear_algebra.QlArray::new(4, fill=@base.null())
  let fixed = [false, false, false, false]
  let shift = @linear_algebra.QlArray::new(1, fill=0.11)
  @parametric.XABRModel::default_values(specs, params, fixed, -0.02, 1.0, shift)
  assert_true((params[0] - 0.06).abs() < 1.0e-14)
  assert_eq(params[1], 0.5)
  assert_eq(params[2], 0.4.sqrt())
  assert_eq(params[3], 0.0)
  let transformed = @linear_algebra.QlArray::from_iter(
    [-6.0, 5.0, 2.0, -8.0].iter(),
  )
  let bounded = @parametric.XABRModel::direct(
    specs, transformed, fixed, params, -0.02,
  )
  assert_eq(bounded[0], 35.0 + specs.eps1())
  assert_eq(bounded[1], specs.eps1())
  assert_eq(bounded[2], 4.0 + specs.eps1())
  assert_eq(bounded[3], -specs.eps2())
  let inverse = @parametric.XABRModel::inverse(
    specs, bounded, fixed, params, -0.02,
  )
  let round_trip = @parametric.XABRModel::direct(
    specs, inverse, fixed, params, -0.02,
  )
  for i in 0..<4 {
    assert_true((round_trip[i] - bounded[i]).abs() < 1.0e-14)
  }
}
