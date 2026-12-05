// Ported from QuantLib v1.44 `ql/math/solvers1d/secant.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Secant solver implementation.
pub struct Secant {
  solver : Solver1D
}

///|
/// Creates a Solver1D configured to use the secant method.
pub fn Secant::new() -> Secant {
  { solver: Solver1D::new(secant_solve), }
}

///|
pub fn Secant::solveImpl(
  self : Secant,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  secant_solve(f, accuracy, self.solver.state)
}

///|
pub fn Secant::set_max_evaluations(self : Secant, evaluations : Int32) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn Secant::set_lower_bound(self : Secant, lower_bound : Double) -> Unit {
  self.solver.set_lower_bound(lower_bound)
}

///|
pub fn Secant::set_upper_bound(self : Secant, upper_bound : Double) -> Unit {
  self.solver.set_upper_bound(upper_bound)
}

///|
pub fn Secant::solve_with_step(
  self : Secant,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn Secant::solve_with_bracket(
  self : Secant,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn secant_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let mut root_value = 0.0
  let mut previous_x = 0.0
  let mut previous_value = 0.0
  if state.fx_min.abs() < state.fx_max.abs() {
    state.root = state.x_min
    root_value = state.fx_min
    previous_x = state.x_max
    previous_value = state.fx_max
  } else {
    state.root = state.x_max
    root_value = state.fx_max
    previous_x = state.x_min
    previous_value = state.fx_min
  }
  while state.evaluation_number <= state.max_evaluations {
    let dx = (previous_x - state.root) *
      root_value /
      (root_value - previous_value)
    previous_x = state.root
    previous_value = root_value
    state.root += dx
    root_value = f.value(state.root)
    state.evaluation_number += 1
    if dx.abs() < accuracy || @math.close(root_value, 0.0) {
      return state.root
    }
  }
  @base.ql_fail(
    "maximum number of function evaluations (" +
    state.max_evaluations.to_string() +
    ") exceeded",
  )
}
