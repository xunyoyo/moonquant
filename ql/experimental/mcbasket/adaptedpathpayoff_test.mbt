///|
struct TestAdaptedPayoff {
  override_value : Bool
}

///|
impl @mcbasket.PathPayoff for TestAdaptedPayoff with fn name(_) {
  "Test adapted payoff"
}

///|
impl @mcbasket.PathPayoff for TestAdaptedPayoff with fn description(_) {
  "Pays at the first event"
}

///|
impl @mcbasket.PathPayoff for TestAdaptedPayoff with fn basis_system_dimension(
  _,
) {
  1
}

///|
impl @mcbasket.PathPayoff for TestAdaptedPayoff with fn value(
  self,
  path,
  curves,
  payments,
  exercises,
  states,
) raise {
  @mcbasket.AdaptedPathPayoff::value_adapted(
    self, path, curves, payments, exercises, states,
  )
  if self.override_value {
    payments[0] = 7.0
  }
}

///|
impl @mcbasket.AdaptedPathPayoff for TestAdaptedPayoff with fn operator(_, data) raise {
  data.set_payoff_value(0, 3.0)
}

///|
test "mcbasket uses the parent payoff slot for either trait view" {
  let path = @linear_algebra.Matrix::new(1, 1)
  let payments = @linear_algebra.QlArray::new(1)
  let exercises = @linear_algebra.QlArray::new(0)
  for overrides in [false, true] {
    let derived : &@mcbasket.AdaptedPathPayoff = TestAdaptedPayoff::{
      override_value: overrides,
    }
    let parent : &@mcbasket.PathPayoff = derived
    let expected = if overrides { 7.0 } else { 3.0 }
    @mcbasket.PathPayoff::value(parent, path, [], payments, exercises, [])
    assert_eq(payments[0], expected)
    payments[0] = 0.0
    @mcbasket.PathPayoff::value(derived, path, [], payments, exercises, [])
    assert_eq(payments[0], expected)

    let pricer = @mcbasket.LongstaffSchwartzMultiPathPricer::new(
      derived,
      [1],
      [],
      @linear_algebra.QlArray::from_buffer([1.0]),
      0,
      Monomial,
    )
    let multi_path = test_multi_path()
    assert_eq(pricer.call(multi_path), 0.0)
    pricer.calibrate()
    assert_eq(pricer.call(multi_path), expected)
  }
}
