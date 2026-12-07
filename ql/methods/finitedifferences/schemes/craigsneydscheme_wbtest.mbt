///|
struct SchemeIdentityMap {}

///|
impl @grid.FdmLinearOp for SchemeIdentityMap with fn apply(_, values) {
  values
}

///|
impl @grid.FdmLinearOpComposite for SchemeIdentityMap with fn size(_) {
  1
}

///|
impl @grid.FdmLinearOpComposite for SchemeIdentityMap with fn set_time(_, _, _) {

}

///|
impl @grid.FdmLinearOpComposite for SchemeIdentityMap with fn apply_mixed(
  _,
  values,
) {
  values.mul_scalar(0.0)
}

///|
impl @grid.FdmLinearOpComposite for SchemeIdentityMap with fn apply_direction(
  _,
  _,
  values,
) {
  values.mul_scalar(0.0)
}

///|
impl @grid.FdmLinearOpComposite for SchemeIdentityMap with fn solve_splitting(
  _,
  _,
  values,
  _,
) {
  values
}

///|
impl @grid.FdmLinearOpComposite for SchemeIdentityMap with fn preconditioner(
  _,
  values,
  _,
) {
  values
}

///|
test "Craig-Sneyd step updates the input array" {
  let map = SchemeIdentityMap::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = CraigSneydScheme::new(0.5, 0.5, map)
  scheme.set_step(0.5)
  scheme.step(values, 1.0)
  assert_eq(values[0], 3.0)
}

///|
test "Douglas step applies its directional splitting" {
  let map = SchemeIdentityMap::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = DouglasScheme::new(0.5, map)
  scheme.set_step(0.5)
  scheme.step(values, 1.0)
  assert_eq(values[0], 3.0)
}

///|
test "Hundsdorfer step applies its correction stage" {
  let map = SchemeIdentityMap::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = HundsdorferScheme::new(0.5, 0.5, map)
  scheme.set_step(0.5)
  scheme.step(values, 1.0)
  assert_eq(values[0], 3.25)
}

///|
test "modified Craig-Sneyd step applies mixed and full corrections" {
  let map = SchemeIdentityMap::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = ModifiedCraigSneydScheme::new(0.5, 0.25, map)
  scheme.set_step(0.5)
  scheme.step(values, 1.0)
  assert_eq(values[0], 3.125)
}

///|
test "implicit Euler uses a single directional solve for one-dimensional maps" {
  let map = SchemeIdentityMap::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = ImplicitEulerScheme::new(map)
  scheme.set_step(0.5)
  scheme.step(values, 1.0)
  assert_eq(values[0], 2.0)
}

///|
struct NoOpTrapezoidalStep {}

///|
impl TrapezoidalScheme for NoOpTrapezoidalStep with fn set_step(_, _) {

}

///|
impl TrapezoidalScheme for NoOpTrapezoidalStep with fn step(_, _, _) {

}

///|
test "TrBDF2 computes its second stage after the trapezoidal step" {
  let map = SchemeIdentityMap::{ }
  let trapezoidal = NoOpTrapezoidalStep::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = TrBDF2Scheme::new(0.5, map, trapezoidal)
  scheme.set_step(0.2)
  scheme.step(values, 1.0)
  assert_eq(values[0], 2.0)
}

///|
test "Crank-Nicolson can provide the trapezoidal step for TrBDF2" {
  let map = SchemeIdentityMap::{ }
  let trapezoidal = CrankNicolsonScheme::new(0.5, map)
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = TrBDF2Scheme::new(0.5, map, trapezoidal)
  scheme.set_step(0.2)
  scheme.step(values, 1.0)
  assert_true((values[0] - 2.1333333333333333).abs() < 1.0e-12)
}

///|
test "method of lines integrates the negative operator backwards in time" {
  let map = SchemeIdentityMap::{ }
  let values = @linear_algebra.QlArray::from_iter([2.0].iter())
  let scheme = MethodOfLinesScheme::new(1.0e-6, 0.01, map)
  scheme.set_step(0.1)
  scheme.step(values, 1.0)
  assert_true((values[0] - 2.210341836151295).abs() < 1.0e-5)
}
