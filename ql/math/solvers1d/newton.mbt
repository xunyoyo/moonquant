// Ported from QuantLib v1.44 `ql/math/solvers1d/newton.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Newton 1-D solver implementation.
pub struct Newton {
  solver : Solver1D
}

///|
/// Creates a Solver1D configured to use Newton iteration.
pub fn Newton::new() -> Newton {
  { solver: Solver1D::new(newton_solve), }
}

///|
pub fn Newton::solveImpl(
  self : Newton,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  newton_solve(f, accuracy, self.solver.state)
}

///|
pub fn Newton::set_max_evaluations(self : Newton, evaluations : Int32) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn Newton::set_lower_bound(self : Newton, lower_bound : Double) -> Unit {
  self.solver.set_lower_bound(lower_bound)
}

///|
pub fn Newton::set_upper_bound(self : Newton, upper_bound : Double) -> Unit {
  self.solver.set_upper_bound(upper_bound)
}

///|
pub fn Newton::solve_with_step(
  self : Newton,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn Newton::solve_with_bracket(
  self : Newton,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn newton_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let mut froot = f.value(state.root)
  let mut dfroot = match f.derivative(state.root) {
    Some(value) => value
    None => @base.ql_fail("Newton requires function's derivative")
  }
  state.evaluation_number += 1
  while state.evaluation_number <= state.max_evaluations {
    let dx = froot / dfroot
    state.root -= dx
    if (state.x_min - state.root) * (state.root - state.x_max) < 0.0 {
      let safe_solver = NewtonSafe::new()
      safe_solver.set_max_evaluations(
        state.max_evaluations - state.evaluation_number,
      )
      return safe_solver.solve_with_bracket(
        f,
        accuracy,
        state.root + dx,
        state.x_min,
        state.x_max,
      )
    }
    if dx.abs() < accuracy {
      let _ = f.value(state.root)
      state.evaluation_number += 1
      return state.root
    }
    froot = f.value(state.root)
    dfroot = match f.derivative(state.root) {
      Some(value) => value
      None => @base.null()
    }
    state.evaluation_number += 1
  }
  @base.ql_fail(
    "maximum number of function evaluations (" +
    state.max_evaluations.to_string() +
    ") exceeded",
  )
}
