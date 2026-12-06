///|
struct TestLineSearch {
  state : LineSearchBase
}

///|
impl LineSearch for TestLineSearch with fn base(self) {
  self.state
}

///|
impl LineSearch for TestLineSearch with fn search(
  _self,
  _problem,
  _ec_type,
  _criteria,
  step,
) {
  step
}

///|
test "LineSearch preserves writable search directions and isolated snapshots" {
  let state = LineSearchBase::new()
  state.set_search_direction(@linear_algebra.QlArray::new(1, fill=1.0))
  let search = { state, }
  let direction = LineSearch::search_direction(search)
  let snapshot = LineSearch::search_direction_copy(search)
  direction[0] = 2.0
  assert_eq(snapshot[0], 1.0)
  snapshot[0] = -1.0
  assert_eq(LineSearch::search_direction_copy(search)[0], 2.0)
  let params = @linear_algebra.QlArray::new(1)
  let step = LineSearch::update(
    search,
    params,
    direction,
    1.0,
    BoundaryConstraint::new(0.0, 1.0),
  )
  assert_eq(step, 0.5)
  assert_eq(params[0], 1.0)
  state.set_last_x(params)
  state.set_last_gradient(direction)
  state.set_last_function_value(1.0)
  state.set_last_gradient_norm2(4.0)
  state.set_succeed(false)
  params[0] = -1.0
  let gradient = LineSearch::last_gradient(search)
  gradient[0] = -2.0
  assert_eq(LineSearch::last_x(search)[0], 1.0)
  assert_eq(LineSearch::last_gradient(search)[0], 2.0)
  assert_eq(LineSearch::last_function_value(search), 1.0)
  assert_eq(LineSearch::last_gradient_norm2(search), 4.0)
  assert_false(LineSearch::succeed(search))
}
