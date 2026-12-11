///|
struct TestPathPayoff {
  evaluate : (
    @linear_algebra.Matrix,
    Array[@observe.Handle[&@yield.YieldTermStructure]],
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    Array[@linear_algebra.QlArray],
  ) -> Unit raise
}

///|
impl @mcbasket.PathPayoff for TestPathPayoff with fn name(_) {
  "Test path payoff"
}

///|
impl @mcbasket.PathPayoff for TestPathPayoff with fn description(_) {
  "Payoff supplied by the test"
}

///|
impl @mcbasket.PathPayoff for TestPathPayoff with fn basis_system_dimension(_) {
  1
}

///|
impl @mcbasket.PathPayoff for TestPathPayoff with fn value(
  self,
  path,
  curves,
  payments,
  exercises,
  states,
) raise {
  (self.evaluate)(path, curves, payments, exercises, states)
}

///|
fn test_multi_path() -> @montecarlo.MultiPath raise {
  let grid = @lattice.TimeGrid::new(2.0, 2)
  let values = @linear_algebra.QlArray::from_buffer([1.0, 10.0, 100.0])
  @montecarlo.MultiPath::from_paths([@montecarlo.Path::new(grid, values~)])
}

///|
test "mcbasket prices a single event and reads discounts only when needed" {
  let path = test_multi_path()
  let payoff : TestPathPayoff = {
    evaluate: (path, _, payments, _, _) => payments[0] = path[(0, 0)],
  }
  let pricer = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
    payoff,
    [1],
    [],
    @linear_algebra.QlArray::from_buffer([0.95]),
    0,
    Monomial,
  )
  assert_eq(pricer.call(path), 0.0)
  pricer.calibrate()
  assert_eq(pricer.call(path), 9.5)

  let no_discounts = @linear_algebra.QlArray::new(0)
  let single_event = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
    payoff,
    [1],
    [],
    no_discounts,
    0,
    Monomial,
  )
  assert_eq(single_event.call(path), 0.0)
  single_event.calibrate()
  let pricing = Ok(single_event.call(path)) catch { error => Err(error) }
  assert_true(pricing is Err(@base.QlError::Requirement(_)))

  let two_events = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
    payoff,
    [1, 2],
    [],
    no_discounts,
    0,
    Monomial,
  )
  assert_eq(two_events.call(path), 0.0)
  let calibration = Ok(two_events.calibrate()) catch { error => Err(error) }
  assert_true(calibration is Err(@base.QlError::Requirement(_)))
  assert_true(two_events.calibration_phase)
  assert_eq(two_events.paths.length(), 1)
}

///|
test "mcbasket constructs separate state and coefficient slots" {
  let payoff : TestPathPayoff = {
    evaluate: fn(_, _, _, exercises, states) raise {
      states[0].resize(1)
      exercises[2] = 5.0
    },
  }
  let pricer = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
    payoff,
    [0, 1, 2],
    [],
    @linear_algebra.QlArray::new(3, fill=1.0),
    0,
    Monomial,
  )
  pricer.coefficients[0].resize(1)
  assert_true(pricer.coefficients[1].is_empty())

  let path = test_multi_path()
  let info = pricer.transform_path(path)
  assert_eq(info.states[0].length(), 1)
  assert_true(info.states[1].is_empty())
  assert_true(info.states[2].is_empty())
  assert_eq(pricer.call(path), 0.0)
  pricer.calibrate()
  assert_eq(pricer.call(path), 0.0)
}

///|
test "mcbasket snapshots pricer inputs and calibration samples" {
  let first : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let replacement : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let reference_date = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  first.link_to(
    Some(@yield.FlatForward::with_rate(reference_date, 0.02, day_counter)),
  )
  let curves = [first]
  let positions = [0, 2]
  let discounts = @linear_algebra.QlArray::from_buffer([1.0, 0.95])
  let workspace = @linear_algebra.QlArray::from_buffer([7.0])
  let retained_payments : Array[@linear_algebra.QlArray] = []
  let retained_exercises : Array[@linear_algebra.QlArray] = []
  let payoff : TestPathPayoff = {
    evaluate: fn(path, curves, payments, exercises, states) raise {
      assert_true(physical_equal(curves[0], first))
      payments[1] = path[(0, 1)]
      retained_payments.push(payments)
      retained_exercises.push(exercises)
      states[0] = workspace
    },
  }
  let pricer = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
    payoff,
    positions,
    curves,
    discounts,
    0,
    Monomial,
  )
  curves[0] = replacement
  positions[1] = 1
  let path = test_multi_path()
  let returned_info = pricer.transform_path(path)
  workspace[0] = 8.0
  assert_eq(returned_info.states[0][0], 7.0)
  workspace[0] = 7.0
  assert_eq(pricer.call(path), 0.0)
  workspace[0] = 8.0
  retained_payments[0][1] = 500.0
  retained_exercises[0][0] = 50.0
  assert_eq(returned_info.payments[1], 100.0)
  assert_eq(returned_info.exercises[0], 0.0)
  retained_payments[1][1] = 500.0
  retained_exercises[1][0] = 50.0
  assert_eq(pricer.call(path), 0.0)
  assert_eq(pricer.paths[0].states[0][0], 7.0)
  assert_eq(pricer.paths[1].states[0][0], 8.0)
  assert_eq(pricer.paths[0].payments[1], 100.0)
  assert_eq(pricer.paths[0].exercises[0], 0.0)
  pricer.calibrate()
  discounts[1] = 0.80
  first.link_to(None)
  assert_true(pricer.forward_term_structures[0].empty())
  assert_eq(pricer.call(path), 95.0)
}

///|
struct DerivedTestPricer {
  base : @mcbasket.LongstaffSchwartzMultiPathPricer
  mut calibrated : Bool
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for DerivedTestPricer with fn multi_path_pricer_base(
  self,
) {
  self.base
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for DerivedTestPricer with fn calibrate(
  self,
) {
  self.calibrated = true
}

///|
impl @mcbasket.LongstaffSchwartzMultiPathPricerBehavior for DerivedTestPricer with fn call(
  self,
  path,
) raise {
  let info = self.base.transform_path(path)
  if self.calibrated {
    info.payments[0]
  } else {
    0.0
  }
}

///|
test "mcbasket dispatches pricing and calibration through the common pricer" {
  let payoff : TestPathPayoff = {
    evaluate: (path, _, payments, _, _) => payments[0] = path[(0, 0)],
  }
  let base = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
    payoff,
    [1],
    [],
    @linear_algebra.QlArray::from_buffer([0.95]),
    0,
    Monomial,
  )
  let path = test_multi_path()
  let base_view : &@mcbasket.LongstaffSchwartzMultiPathPricerBehavior = base
  assert_eq(base_view.call(path), 0.0)
  base_view.calibrate()
  assert_eq(base_view.call(path), 9.5)
  let derived : DerivedTestPricer = { base, calibrated: false, }
  let derived_view : &@mcbasket.LongstaffSchwartzMultiPathPricerBehavior = derived
  assert_eq(derived_view.call(path), 0.0)
  derived_view.calibrate()
  assert_eq(derived_view.call(path), 10.0)
}
