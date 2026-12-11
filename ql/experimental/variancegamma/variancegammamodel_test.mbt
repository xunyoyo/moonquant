// Ported from QuantLib v1.44 ql/experimental/variancegamma/variancegammamodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
test "VarianceGammaModel regenerates its process from parameters and market handles" {
  let today = @time.Date::new(2017, 1, 1)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let dividend : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.02, day_counter,
  )
  let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.05, day_counter,
  )
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let input = @variancegamma.VarianceGammaProcess::new(
    @quotes.quote_handle(spot),
    variance_gamma_test_curve_handle(dividend),
    variance_gamma_test_curve_handle(risk_free),
    0.2,
    0.05,
    -0.5,
  )
  let model = @variancegamma.VarianceGammaModel::new(input)
  let initial = model.process()
  assert_false(physical_equal(initial, input))
  assert_eq(model.sigma(), 0.2)
  assert_eq(model.nu(), 0.05)
  assert_eq(model.theta(), -0.5)
  let params = @models.CalibratedModel::params(model)
  params[0] = 0.3
  params[1] = 0.1
  params[2] = -0.4
  @models.CalibratedModel::set_params(model, params)
  let calibrated = model.process()
  assert_false(physical_equal(initial, calibrated))
  assert_eq(calibrated.sigma(), 0.3)
  assert_eq(calibrated.nu(), 0.1)
  assert_eq(calibrated.theta(), -0.4)
  let node = @observe.Observable::node(model)
  let revision = node.verify()
  spot.set_value(105.0)
  assert_true(node.verify() > revision)
  let refreshed = model.process()
  assert_false(physical_equal(calibrated, refreshed))
  assert_eq(@processes.StochasticProcess1D::x0(refreshed), 105.0)
  assert_true(physical_equal(refreshed, model.process()))
}
