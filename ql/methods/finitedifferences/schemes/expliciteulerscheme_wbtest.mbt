///|
struct ExplicitEulerIdentityMap {}

///|
impl @grid.FdmLinearOp for ExplicitEulerIdentityMap with fn apply(_, values) {
  values
}

///|
impl @grid.FdmLinearOpComposite for ExplicitEulerIdentityMap with fn size(_) {
  1
}

///|
impl @grid.FdmLinearOpComposite for ExplicitEulerIdentityMap with fn set_time(
  _,
  _,
  _,
) {

}

///|
impl @grid.FdmLinearOpComposite for ExplicitEulerIdentityMap with fn apply_mixed(
  _,
  values,
) {
  values
}

///|
impl @grid.FdmLinearOpComposite for ExplicitEulerIdentityMap with fn apply_direction(
  _,
  _,
  values,
) {
  values
}

///|
impl @grid.FdmLinearOpComposite for ExplicitEulerIdentityMap with fn solve_splitting(
  _,
  _,
  values,
  _,
) {
  values
}

///|
impl @grid.FdmLinearOpComposite for ExplicitEulerIdentityMap with fn preconditioner(
  _,
  values,
  _,
) {
  values
}

///|
test "explicit Euler step applies the operator over the configured time step" {
  let map = ExplicitEulerIdentityMap::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0, -1.0].iter())
  let scheme = ExplicitEulerScheme::new(map)
  scheme.set_step(0.25)
  scheme.step(values, 1.0)
  assert_eq(values[0], 2.5)
  assert_eq(values[1], -1.25)
}
