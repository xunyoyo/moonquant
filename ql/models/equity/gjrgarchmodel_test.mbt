///|
test "GJRGARCH model parameter constraints and process generation" {
  let today = @time.Date::new(2025, 1, 1)
  let risk_free = @quotes.SimpleQuote::new(Some(0.05))
  let dividend = @quotes.SimpleQuote::new(Some(0.02))
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let process = @heston.GJRGARCHProcess::new(
    test_curve_handle(today, risk_free),
    test_curve_handle(today, dividend),
    @quotes.quote_handle(spot),
    0.04,
    0.01,
    0.05,
    0.8,
    -0.2,
    0.1,
  )
  let model = GJRGARCHModel::new(process)
  assert_eq(model.omega(), 0.01)
  assert_eq(model.alpha(), 0.05)
  assert_eq(model.beta(), 0.8)
  assert_eq(model.gamma(), -0.2)
  assert_eq(model.lambda(), 0.1)
  assert_eq(model.v0(), 0.04)
  assert_true(
    @models.CalibratedModel::constraint(model).test_parameters(
      @linear_algebra.QlArray::from_iter(
        [0.01, 0.05, 0.8, -0.2, 0.1, 0.04].iter(),
      ),
    ),
  )
  assert_false(
    @models.CalibratedModel::constraint(model).test_parameters(
      @linear_algebra.QlArray::from_iter(
        [0.01, 0.05, 0.1, -0.2, 0.1, 0.04].iter(),
      ),
    ),
  )
  @models.CalibratedModel::set_params(
    model,
    @linear_algebra.QlArray::from_iter([0.02, 0.1, 0.7, -0.1, 0.2, 0.05].iter()),
  )
  let rebuilt = model.process()
  assert_eq(rebuilt.omega(), 0.02)
  assert_eq(rebuilt.alpha(), 0.1)
  assert_eq(rebuilt.beta(), 0.7)
  assert_eq(rebuilt.gamma(), -0.1)
  assert_eq(rebuilt.lambda(), 0.2)
  assert_eq(rebuilt.v0(), 0.05)
  assert_eq(rebuilt.daysPerYear(), 252.0)
}
