///|
struct MissingInteriorDerivative {}

///|
impl @solvers1d.SolverFunction for MissingInteriorDerivative with fn value(_, x) {
  if x < 1.0 {
    x - 1.0
  } else {
    2.0 * (x - 1.0)
  }
}

///|
impl @solvers1d.SolverFunction for MissingInteriorDerivative with fn derivative(
  _,
  x,
) {
  if x == 1.0 {
    None
  } else if x < 1.0 {
    Some(1.0)
  } else {
    Some(2.0)
  }
}

///|
test "NewtonSafe continues after an interior missing derivative" {
  let solver = @solvers1d.NewtonSafe::new()
  let f = MissingInteriorDerivative::{ }
  let function : &@solvers1d.SolverFunction = f
  let root = solver.solve_with_bracket(function, 1.0e-8, 0.5, 0.0, 2.0)
  assert_true((root - 1.0).abs() < 1.0e-8)
}
