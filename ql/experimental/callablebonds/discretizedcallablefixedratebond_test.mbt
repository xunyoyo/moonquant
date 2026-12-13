///|
struct CallableBondTestLattice {
  base : @lattice.LatticeBase
  identity : @lattice.LatticeIdentity
}

///|
impl @lattice.Lattice for CallableBondTestLattice with fn base(self) {
  self.base
}

///|
impl @lattice.Lattice for CallableBondTestLattice with fn identity(self) {
  self.identity
}

///|
impl @lattice.Lattice for CallableBondTestLattice with fn initialize(
  self,
  asset,
  time,
) {
  @lattice.Lattice::partial_rollback(self, asset, time)
  asset.reset(2)
}

///|
impl @lattice.Lattice for CallableBondTestLattice with fn partial_rollback(
  self,
  asset,
  time,
) {
  let grid = self.base.time_grid()
  asset.set_time(grid[grid.index(time)])
}

///|
impl @lattice.Lattice for CallableBondTestLattice with fn rollback(
  self,
  asset,
  time,
) {
  @lattice.Lattice::partial_rollback(self, asset, time)
  asset.adjust_values()
}

///|
impl @lattice.Lattice for CallableBondTestLattice with fn present_value(
  _,
  asset,
) {
  asset.values()[0]
}

///|
impl @lattice.Lattice for CallableBondTestLattice with fn grid(_, time) {
  @linear_algebra.QlArray::new(2, fill=time)
}

///|
fn callable_bond_test_lattice(
  asset : &@lattice.DiscretizedAsset,
) -> CallableBondTestLattice raise {
  {
    base: @lattice.LatticeBase::new(
      @lattice.TimeGrid::from_iter(asset.mandatory_times().iter()),
    ),
    identity: @lattice.LatticeIdentity::new(),
  }
}

///|
fn callable_bond_test_curve(
  reference_date : @time.Date,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date,
    0.05,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  handle.link_to(Some(curve))
  handle
}

///|
fn callable_bond_test_event(
  price : Double,
  kind : @rates_options.CallabilityType,
  date : @time.Date,
) -> &@rates_options.CallabilityEvent {
  @rates_options.Callability::new(
    @bonds.BondPrice::new(price, Dirty),
    kind,
    date,
  )
}

///|
test "callable bond snaps a seven-day exercise and reprices same-day exercise" {
  let reference = @time.Date::new(2025, 1, 1)
  let coupon_date = reference.add_days(17)
  let early_exercise = reference.add_days(10)
  let arguments = @callablebonds.CallableBondArguments::new()
  arguments.redemption_date = reference.add_days(30)
  arguments.redemption = 120.0
  arguments.face_amount = 200.0
  arguments.spread = 0.03
  arguments.coupon_dates = [reference.sub_days(1), coupon_date]
  arguments.coupon_amounts = [15.0, 10.0]
  arguments.callability_dates = [early_exercise, coupon_date]
  arguments.callability_prices = [52.0, 44.0]
  arguments.put_call_schedule = [
    callable_bond_test_event(52.0, Call, early_exercise),
    callable_bond_test_event(44.0, Put, coupon_date),
  ]
  let bond = @callablebonds.DiscretizedCallableFixedRateBond::new(
    arguments,
    callable_bond_test_curve(reference),
  )
  let coupon_time = 17.0 / 365.0
  let maturity = 30.0 / 365.0
  assert_eq(bond.mandatory_times(), [
    maturity, coupon_time, coupon_time, coupon_time,
  ])
  let asset : &@lattice.DiscretizedAsset = bond
  let lattice = callable_bond_test_lattice(asset)

  arguments.redemption = 0.0
  arguments.coupon_amounts[1] = 50.0
  arguments.callability_prices[0] = 1.0
  arguments.put_call_schedule[0] = callable_bond_test_event(
    52.0,
    Put,
    early_exercise,
  )
  asset.initialize(lattice, maturity)
  let values = asset.values_mut()
  assert_eq(values[0], 120.0)
  assert_eq(values[1], 120.0)
  values[0] = 80.0
  asset.partial_rollback(coupon_time)
  asset.pre_adjust_values()
  assert_eq(values[0], 90.0)
  assert_eq(values[1], 130.0)
  asset.post_adjust_values()
  let expected_call = 104.0 * @math.exp(0.08 * 7.0 / 365.0)
  assert_eq(values[0], 98.0)
  assert_true((values[1] - expected_call).abs() < 1.0e-12)
  asset.adjust_values()
  assert_eq(values[0], 98.0)
  assert_true((values[1] - expected_call).abs() < 1.0e-12)
}

///|
test "callable bond uses schedule position and adds an unsnapped coupon after exercise" {
  let reference = @time.Date::new(2025, 1, 1)
  let coupon_date = reference.add_days(17)
  let exercise_date = reference.add_days(9)
  let arguments = @callablebonds.CallableBondArguments::new()
  arguments.redemption_date = coupon_date
  arguments.redemption = 100.0
  arguments.face_amount = 100.0
  arguments.coupon_dates = [coupon_date]
  arguments.coupon_amounts = [10.0]
  arguments.callability_dates = [exercise_date, coupon_date]
  arguments.callability_prices = [80.0, 90.0]
  arguments.put_call_schedule = [
    callable_bond_test_event(90.0, Put, reference.sub_days(1)),
    callable_bond_test_event(80.0, Call, exercise_date),
    callable_bond_test_event(90.0, Put, coupon_date),
  ]
  let bond = @callablebonds.DiscretizedCallableFixedRateBond::new(
    arguments,
    callable_bond_test_curve(reference),
  )
  let asset : &@lattice.DiscretizedAsset = bond
  let coupon_time = 17.0 / 365.0
  let exercise_time = 9.0 / 365.0
  assert_eq(asset.mandatory_times(), [
    coupon_time, coupon_time, exercise_time, coupon_time,
  ])
  asset.initialize(callable_bond_test_lattice(asset), coupon_time)
  // The second schedule entry supplies Call at the coupon time.
  // The coupon is outside the earlier exercise's snapping window.
  assert_eq(asset.present_value(), 100.0)
  asset.values_mut()[0] = 70.0
  asset.rollback(exercise_time)
  assert_eq(asset.present_value(), 80.0)
}
