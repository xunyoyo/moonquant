// Regression test for the operation order in QuantLib v1.44 `ridder.hpp`.

///|
struct ExactLinearFunction {}

///|
impl @solvers1d.SolverFunction for ExactLinearFunction with fn value(_, x) {
  x - 1.0
}

///|
impl @solvers1d.SolverFunction for ExactLinearFunction with fn derivative(_, _) {
  Some(1.0)
}

///|
test "Ridder preserves exact first update within a three evaluation budget" {
  let solver = @solvers1d.Ridder::new()
  solver.set_max_evaluations(3)
  let function : &@solvers1d.SolverFunction = ExactLinearFunction::{ }
  let root = solver.solve_with_bracket(function, 1.0e-8, 1.5, 0.1, 3.4)
  assert_true(root == 1.0)
}
