///|
test "Bates model parameter slots and process generation" {
  let today = @time.Date::new(2025, 1, 1)
  let risk_free = @quotes.SimpleQuote::new(Some(0.05))
  let dividend = @quotes.SimpleQuote::new(Some(0.02))
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let process = @heston.BatesProcess::new(
    test_curve_handle(today, risk_free),
    test_curve_handle(today, dividend),
    @quotes.quote_handle(spot),
    0.04,
    2.0,
    0.06,
    0.3,
    -0.7,
    0.2,
    -0.1,
    0.25,
  )
  let model = BatesModel::new(process)
  assert_eq(model.nu(), -0.1)
  assert_eq(model.delta(), 0.25)
  assert_eq(model.lambda(), 0.2)
  assert_eq(model.process().nu(), -0.1)
  assert_eq(model.process().delta(), 0.25)
  let params = @linear_algebra.QlArray::from_iter(
    [0.05, 1.5, 0.4, -0.6, 0.08, -0.2, 0.3, 0.4].iter(),
  )
  @models.CalibratedModel::set_params(model, params)
  assert_eq(model.process().nu(), -0.2)
  assert_eq(model.process().delta(), 0.3)
  assert_eq(model.process().lambda(), 0.4)

  let deterministic = BatesDetJumpModel::new(
    process,
    kappa_lambda=2.0,
    theta_lambda=0.3,
  )
  assert_eq(deterministic.kappa_lambda(), 2.0)
  assert_eq(deterministic.theta_lambda(), 0.3)
  let double_exp = BatesDoubleExpModel::new(
    @heston.HestonProcess::new(
      test_curve_handle(today, risk_free),
      test_curve_handle(today, dividend),
      @quotes.quote_handle(spot),
      0.04,
      2.0,
      0.06,
      0.3,
      -0.7,
    ),
    lambda=0.2,
    nu_up=0.15,
    nu_down=0.25,
    p=0.6,
  )
  assert_eq(double_exp.p(), 0.6)
  assert_eq(double_exp.nu_up(), 0.15)
  assert_eq(double_exp.nu_down(), 0.25)
  assert_eq(double_exp.lambda(), 0.2)
  let double_exp_det = BatesDoubleExpDetJumpModel::new(
    @heston.HestonProcess::new(
      test_curve_handle(today, risk_free),
      test_curve_handle(today, dividend),
      @quotes.quote_handle(spot),
      0.04,
      2.0,
      0.06,
      0.3,
      -0.7,
    ),
    kappa_lambda=3.0,
    theta_lambda=0.4,
  )
  assert_eq(double_exp_det.kappa_lambda(), 3.0)
  assert_eq(double_exp_det.theta_lambda(), 0.4)
}
