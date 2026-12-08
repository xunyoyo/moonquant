// Regression coverage for the analytical and numerical CIR curve fits.

///|
fn extended_cir_curve(rate : Double) -> &@yield.YieldTermStructure raise {
  @yield.FlatForward::with_rate(
    @time.Date::new(2026, 1, 15),
    rate,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
}

///|
test "ExtendedCoxIngersollRoss refreshes the fitting parameter after calibration" {
  let curve = extended_cir_curve(0.04)
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let model = @onefactormodels.ExtendedCoxIngersollRoss::new(handle)
  let old_dynamics = @shortrate.OneFactorModel::dynamics(model)
  let params = @models.CalibratedModel::params(model)
  params[0] = 0.12
  params[1] = 0.2
  params[2] = 0.15
  params[3] = 0.08
  @models.CalibratedModel::set_params(model, params)
  let dynamics = @shortrate.OneFactorModel::dynamics(model)
  let x0 = @processes.StochasticProcess1D::x0(dynamics.process())
  assert_eq(x0, 0.08)
  let rate = dynamics.short_rate(0.0, x0)
  assert_true((rate - 0.04).abs() < 1.0e-10)
  assert_true((dynamics.variable(0.0, rate) - x0).abs() < 1.0e-14)
  assert_true((old_dynamics.short_rate(0.0, 0.05) - 0.04).abs() < 1.0e-10)
  let reference = @onefactormodels.ExtendedCoxIngersollRoss::new(
    handle,
    theta=0.12,
    k=0.2,
    sigma=0.15,
    x0=0.08,
  )
  let reference_dynamics = @shortrate.OneFactorModel::dynamics(reference)
  assert_eq(
    dynamics.short_rate(2.0, 0.06),
    reference_dynamics.short_rate(2.0, 0.06),
  )
  let discount = @models.AffineModel::discount(model, 2.0)
  assert_true((discount - curve.discount_time(2.0)).abs() < 1.0e-12)
  let call = @models.AffineModel::discount_bond_option(
    model,
    @valuation.Call,
    0.92,
    1.0,
    3.0,
  )
  let reference_call = @models.AffineModel::discount_bond_option(
    reference,
    @valuation.Call,
    0.92,
    1.0,
    3.0,
  )
  assert_eq(call, reference_call)
}

///|
test "ExtendedCoxIngersollRoss tree fits the linked curve" {
  let curve = extended_cir_curve(0.04)
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let model = @onefactormodels.ExtendedCoxIngersollRoss::new(handle)
  let grid = @lattice.TimeGrid::from_iter([0.25, 0.5, 1.0].iter())
  let lattice = @shortrate.OneFactorModel::one_factor_tree(model, grid)
  let public_tree = @models.ShortRateModel::tree(model, grid)
  for index in 1..<grid.size() {
    let time = grid.get(index)
    let state_prices = @lattices.TreeLattice::state_prices(lattice, index)
    let mut total = 0.0
    for price in state_prices.iter() {
      total += price
    }
    assert_true((total - curve.discount_time(time)).abs() < 1.0e-7)
    let states = @lattice.Lattice::grid(public_tree, time)
    assert_eq(states.length(), state_prices.length())
    for state in states.iter() {
      assert_true(state > 0.0)
    }
  }
}
