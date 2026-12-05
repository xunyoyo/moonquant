// Ported from QuantLib v1.44 `ql/math/solvers1d/finitedifferencenewtonsafe.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Ferdinando Ametrano

///|
/// Safeguarded Newton solver using finite difference derivatives.
pub struct FiniteDifferenceNewtonSafe {
  solver : Solver1D
}

///|
pub fn FiniteDifferenceNewtonSafe::new() -> FiniteDifferenceNewtonSafe {
  { solver: Solver1D::new(finite_difference_newton_safe_solve), }
}

///|
pub fn FiniteDifferenceNewtonSafe::solveImpl(
  self : FiniteDifferenceNewtonSafe,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  finite_difference_newton_safe_solve(f, accuracy, self.solver.state)
}

///|
pub fn FiniteDifferenceNewtonSafe::set_max_evaluations(
  self : FiniteDifferenceNewtonSafe,
  evaluations : Int32,
) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn FiniteDifferenceNewtonSafe::set_lower_bound(
  self : FiniteDifferenceNewtonSafe,
  bound : Double,
) -> Unit {
  self.solver.set_lower_bound(bound)
}

///|
pub fn FiniteDifferenceNewtonSafe::set_upper_bound(
  self : FiniteDifferenceNewtonSafe,
  bound : Double,
) -> Unit {
  self.solver.set_upper_bound(bound)
}

///|
pub fn FiniteDifferenceNewtonSafe::solve_with_step(
  self : FiniteDifferenceNewtonSafe,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn FiniteDifferenceNewtonSafe::solve_with_bracket(
  self : FiniteDifferenceNewtonSafe,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn finite_difference_newton_safe_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let mut xl = state.x_min
  let mut xh = state.x_max
  if state.fx_min >= 0.0 {
    xl = state.x_max
    xh = state.x_min
  }
  let mut froot = f.value(state.root)
  state.evaluation_number += 1
  let mut dfroot = if state.x_max - state.root < state.root - state.x_min {
    (state.fx_max - froot) / (state.x_max - state.root)
  } else {
    (state.fx_min - froot) / (state.x_min - state.root)
  }
  let mut dx = state.x_max - state.x_min
  while state.evaluation_number <= state.max_evaluations {
    let mut frootold = froot
    let mut rootold = state.root
    let dxold = dx
    if ((state.root - xh) * dfroot - froot) *
      ((state.root - xl) * dfroot - froot) >
      0.0 ||
      (2.0 * froot).abs() > (dxold * dfroot).abs() {
      dx = (xh - xl) / 2.0
      state.root = xl + dx
      if @math.close(state.root, rootold, n=2500) {
        rootold = xh
        frootold = f.value(xh)
      }
    } else {
      dx = froot / dfroot
      state.root -= dx
    }
    if dx.abs() < accuracy {
      return state.root
    }
    froot = f.value(state.root)
    state.evaluation_number += 1
    dfroot = (frootold - froot) / (rootold - state.root)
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
