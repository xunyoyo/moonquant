// Ported from QuantLib v1.44 `ql/math/solvers1d/newtonsafe.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Safeguarded Newton solver implementation.
pub struct NewtonSafe {
  solver : Solver1D
}

///|
/// Creates a Solver1D configured to use safeguarded Newton iteration.
pub fn NewtonSafe::new() -> NewtonSafe {
  { solver: Solver1D::new(newtonsafe_solve), }
}

///|
pub fn NewtonSafe::solveImpl(
  self : NewtonSafe,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  newtonsafe_solve(f, accuracy, self.solver.state)
}

///|
pub fn NewtonSafe::set_max_evaluations(
  self : NewtonSafe,
  evaluations : Int32,
) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn NewtonSafe::set_lower_bound(
  self : NewtonSafe,
  lower_bound : Double,
) -> Unit {
  self.solver.set_lower_bound(lower_bound)
}

///|
pub fn NewtonSafe::set_upper_bound(
  self : NewtonSafe,
  upper_bound : Double,
) -> Unit {
  self.solver.set_upper_bound(upper_bound)
}

///|
pub fn NewtonSafe::solve_with_step(
  self : NewtonSafe,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn NewtonSafe::solve_with_bracket(
  self : NewtonSafe,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn newtonsafe_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let mut xh = state.x_min
  let mut xl = state.x_max
  if state.fx_min < 0.0 {
    xl = state.x_min
    xh = state.x_max
  }
  let mut dxold = state.x_max - state.x_min
  let mut dx = dxold
  let mut froot = f.value(state.root)
  let mut dfroot = match f.derivative(state.root) {
    Some(value) => value
    None => @base.ql_fail("NewtonSafe requires function's derivative")
  }
  state.evaluation_number += 1
  while state.evaluation_number <= state.max_evaluations {
    if ((state.root - xh) * dfroot - froot) *
      ((state.root - xl) * dfroot - froot) >
      0.0 ||
      (2.0 * froot).abs() > (dxold * dfroot).abs() {
      dxold = dx
      dx = (xh - xl) / 2.0
      state.root = xl + dx
    } else {
      dxold = dx
      dx = froot / dfroot
      state.root -= dx
    }
    if dx.abs() < accuracy {
      let _ = f.value(state.root)
      state.evaluation_number += 1
      return state.root
    }
    froot = f.value(state.root)
    dfroot = match f.derivative(state.root) {
      Some(value) => value
      None => @base.QL_MAX_REAL
    }
    state.evaluation_number += 1
    if froot < 0.0 {
      xl = state.root
    } else {
      xh = state.root
    }
  }
  @base.ql_fail(
    "maximum number of function evaluations (" +
    state.max_evaluations.to_string() +
    ") exceeded",
  )
}
