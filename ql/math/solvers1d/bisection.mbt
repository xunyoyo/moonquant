// Ported from QuantLib v1.44 `ql/math/solvers1d/bisection.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Bisection solver implementation.
pub struct Bisection {
  solver : Solver1D
}

///|
/// Creates a Solver1D configured to use bisection.
pub fn Bisection::new() -> Bisection {
  { solver: Solver1D::new(bisection_solve), }
}

///|
pub fn Bisection::solveImpl(
  self : Bisection,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  bisection_solve(f, accuracy, self.solver.state)
}

///|
pub fn Bisection::set_max_evaluations(
  self : Bisection,
  evaluations : Int32,
) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn Bisection::set_lower_bound(
  self : Bisection,
  lower_bound : Double,
) -> Unit {
  self.solver.set_lower_bound(lower_bound)
}

///|
pub fn Bisection::set_upper_bound(
  self : Bisection,
  upper_bound : Double,
) -> Unit {
  self.solver.set_upper_bound(upper_bound)
}

///|
pub fn Bisection::solve_with_step(
  self : Bisection,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn Bisection::solve_with_bracket(
  self : Bisection,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn bisection_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let mut dx : Double = 0.0
  if state.fx_min < 0.0 {
    dx = state.x_max - state.x_min
    state.root = state.x_min
  } else {
    dx = state.x_min - state.x_max
    state.root = state.x_max
  }
  while state.evaluation_number <= state.max_evaluations {
    dx /= 2.0
    let midpoint = state.root + dx
    let midpoint_value = f.value(midpoint)
    state.evaluation_number += 1
    if midpoint_value <= 0.0 {
      state.root = midpoint
    }
    if dx.abs() < accuracy || @math.close(midpoint_value, 0.0) {
      let _ = f.value(state.root)
      state.evaluation_number += 1
      return state.root
    }
  }
  @base.ql_fail(
    "maximum number of function evaluations (" +
    state.max_evaluations.to_string() +
    ") exceeded",
  )
}
