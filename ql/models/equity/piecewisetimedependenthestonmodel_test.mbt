///|
test "piecewise Heston calibration owns the values in each parameter slot" {
  let constant = @models.ConstantParameter::with_value(
    0.04,
    @optimization.NoConstraint::new(),
  )
  let parameter = @models.ParameterLike::parameter(constant)
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let model = PiecewiseTimeDependentHestonModel::new(
    curve,
    curve,
    @quotes.make_quote_handle(100.0),
    0.04,
    parameter,
    parameter,
    parameter,
    parameter,
    @lattice.TimeGrid::default(),
  )
  parameter.set_param(0, 0.12)
  assert_eq(model.theta(1.0), 0.04)
  assert_eq(model.kappa(1.0), 0.04)
  assert_eq(model.sigma(1.0), 0.04)
  assert_eq(model.rho(1.0), 0.04)
  @models.CalibratedModel::set_params(
    model,
    @linear_algebra.QlArray::from_iter([0.05, 2.0, 0.30, -0.7, 0.08].iter()),
  )
  assert_eq(model.theta(1.0), 0.05)
  assert_eq(model.kappa(1.0), 2.0)
  assert_eq(model.sigma(1.0), 0.30)
  assert_eq(model.rho(1.0), -0.7)
  assert_eq(model.v0(), 0.08)
  assert_eq(parameter.value(1.0), 0.12)
}
