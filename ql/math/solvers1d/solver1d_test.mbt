// Ported from QuantLib v1.44 `ql/math/solver1d.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
struct QuadraticFunction {
  mut first_derivative : Double?
}

///|
impl @solvers1d.SolverFunction for QuadraticFunction with fn value(_, x) {
  x * x - 2.0
}

///|
impl @solvers1d.SolverFunction for QuadraticFunction with fn derivative(self, x) {
  let derivative = 2.0 * x
  if self.first_derivative is None {
    self.first_derivative = Some(derivative)
  }
  Some(derivative)
}

///|
struct LinearFunction {
  root : Double
}

///|
impl @solvers1d.SolverFunction for LinearFunction with fn value(self, x) {
  x - self.root
}

///|
impl @solvers1d.SolverFunction for LinearFunction with fn derivative(_, _) {
  None
}

///|
fn bisection(
  f : &@solvers1d.SolverFunction,
  accuracy : Double,
  state : @solvers1d.Solver1DState,
) -> Double raise {
  while (state.x_max - state.x_min).abs() > accuracy {
    let midpoint = (state.x_min + state.x_max) / 2.0
    let f_midpoint = f.value(midpoint)
    if state.fx_min * f_midpoint <= 0.0 {
      state.x_max = midpoint
      state.fx_max = f_midpoint
    } else {
      state.x_min = midpoint
      state.fx_min = f_midpoint
    }
  }
  (state.x_min + state.x_max) / 2.0
}

///|
fn newton(
  f : &@solvers1d.SolverFunction,
  accuracy : Double,
  state : @solvers1d.Solver1DState,
) -> Double raise {
  let mut x = state.root
  let mut iteration = 0
  while iteration < 20 {
    let value = f.value(x)
    if value.abs() <= accuracy {
      return x
    }
    let derivative = match f.derivative(x) {
      Some(value) => value
      None => @base.ql_fail("Newton solver requires a derivative")
    }
    x -= value / derivative
    iteration += 1
  }
  x
}

///|
test "Solver1D solves from an explicit bracket" {
  let solver = @solvers1d.Solver1D::new(bisection)
  let f = LinearFunction::{ root: 1.4142135623730951, }
  let function : &@solvers1d.SolverFunction = f
  let root = solver.solve_with_bracket(function, 1.0e-8, 1.0, 0.0, 2.0)
  assert_true((root - f.root).abs() < 1.0e-8)
}

///|
test "Solver1D expands a bracket and applies domain bounds" {
  let solver = @solvers1d.Solver1D::new(bisection)
  solver.set_lower_bound(-5.0)
  solver.set_upper_bound(5.0)
  solver.set_max_evaluations(100)
  let f = LinearFunction::{ root: 3.0, }
  let function : &@solvers1d.SolverFunction = f
  let root = solver.solve_with_step(function, 1.0e-8, 0.0, 0.25)
  assert_true((root - 3.0).abs() < 1.0e-8)
}

///|
test "Solver1D forwards function objects with analytic derivatives" {
  let solver = @solvers1d.Solver1D::new(newton)
  let f = QuadraticFunction::{ first_derivative: None, }
  let function : &@solvers1d.SolverFunction = f
  let root = solver.solve_with_bracket(function, 1.0e-12, 1.5, 1.0, 2.0)
  assert_true((root - 2.0.sqrt()).abs() < 1.0e-12)
  assert_eq(f.first_derivative, Some(3.0))
}
