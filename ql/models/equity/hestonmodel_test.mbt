///|
test "FellerConstraint enforces the strict Feller condition" {
  let constraint = FellerConstraint::new().as_constraint()
  let feller = FellerConstraint::new()
  assert_true(
    feller.test_parameters(
      @linear_algebra.QlArray::from_iter([0.04, 2.0, 0.3].iter()),
    ),
  )
  assert_true(
    constraint.test_parameters(
      @linear_algebra.QlArray::from_iter([0.04, 2.0, 0.3].iter()),
    ),
  )
  assert_false(
    constraint.test_parameters(
      @linear_algebra.QlArray::from_iter([0.04, 2.0, 0.4].iter()),
    ),
  )
  assert_false(
    constraint.test_parameters(
      @linear_algebra.QlArray::from_iter([0.04, 2.0, -0.1].iter()),
    ),
  )
}

///|
fn test_curve_handle(
  reference_date : @time.Date,
  rate : @quotes.SimpleQuote,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let curve = @yield.FlatForward::new(
    reference_date,
    @quotes.quote_handle(rate),
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
test "Heston processes rebuild on changes to each observed market input" {
  let today = @time.Date::new(2025, 1, 1)
  let risk_free = @quotes.SimpleQuote::new(Some(0.05))
  let dividend = @quotes.SimpleQuote::new(Some(0.02))
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let initial = @heston.HestonProcess::new(
    test_curve_handle(today, risk_free),
    test_curve_handle(today, dividend),
    @quotes.quote_handle(spot),
    0.04,
    2.0,
    0.06,
    0.3,
    -0.7,
    discretization=@heston.BroadieKayaExactSchemeLobatto,
  )
  for change in [(spot, 101.0), (risk_free, 0.06), (dividend, 0.03)] {
    let standard = HestonModel::new(initial)
    let rough = RoughHestonModel::new(initial, 0.1)
    let previous = standard.process()
    assert_eq(previous.factors(), 2)
    assert_true(physical_equal(initial, rough.process()))
    assert_eq(rough.process().factors(), 3)
    let (quote, value) = change
    quote.set_value(value)
    let current = standard.process()
    let current_rough = rough.process()
    assert_false(physical_equal(previous, current))
    assert_false(physical_equal(initial, current_rough))
    assert_eq(current_rough.factors(), 2)
    assert_eq(current.factors(), 2)
    assert_eq(current_rough.s0().get().value(), 101.0)
    assert_true(physical_equal(current, standard.process()))
    assert_true(physical_equal(current_rough, rough.process()))
  }
  let standard = HestonModel::new(initial)
  let rough = RoughHestonModel::new(initial, 0.1)
  let params = @linear_algebra.QlArray::from_iter(
    [0.05, 1.5, 0.4, -0.6, 0.08].iter(),
  )
  @models.CalibratedModel::set_params(standard, params)
  @models.CalibratedModel::set_params(
    rough,
    @linear_algebra.QlArray::from_iter([0.05, 1.5, 0.4, -0.6, 0.08, 0.2].iter()),
  )
  let calibrated = standard.process()
  let calibrated_rough = rough.process()
  for process in [calibrated, calibrated_rough] {
    assert_eq(process.theta(), 0.05)
    assert_eq(process.kappa(), 1.5)
    assert_eq(process.sigma(), 0.4)
    assert_eq(process.rho(), -0.6)
    assert_eq(process.v0(), 0.08)
    assert_eq(process.factors(), 2)
  }
  assert_eq(rough.hurst(), 0.2)
  @models.CalibratedModel::update(standard)
  @models.CalibratedModel::update(rough)
  assert_false(physical_equal(calibrated, standard.process()))
  assert_false(physical_equal(calibrated_rough, rough.process()))
}
