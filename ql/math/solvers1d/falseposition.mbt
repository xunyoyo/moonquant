// Ported from QuantLib v1.44 `ql/math/solvers1d/falseposition.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// False position 1-D solver.
pub struct FalsePosition {
  solver : Solver1D
}

///|
pub fn FalsePosition::new() -> FalsePosition {
  { solver: Solver1D::new(falseposition_solve), }
}

///|
pub fn FalsePosition::solveImpl(
  self : FalsePosition,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  falseposition_solve(f, accuracy, self.solver.state)
}

///|
pub fn FalsePosition::set_max_evaluations(
  self : FalsePosition,
  evaluations : Int32,
) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn FalsePosition::set_lower_bound(
  self : FalsePosition,
  bound : Double,
) -> Unit {
  self.solver.set_lower_bound(bound)
}

///|
pub fn FalsePosition::set_upper_bound(
  self : FalsePosition,
  bound : Double,
) -> Unit {
  self.solver.set_upper_bound(bound)
}

///|
pub fn FalsePosition::solve_with_step(
  self : FalsePosition,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn FalsePosition::solve_with_bracket(
  self : FalsePosition,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn falseposition_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let mut xl = state.x_min
  let mut xh = state.x_max
  let mut fl = state.fx_min
  let mut fh = state.fx_max
  if state.fx_min >= 0.0 {
    xl = state.x_max
    xh = state.x_min
    fl = state.fx_max
    fh = state.fx_min
  }
  while state.evaluation_number <= state.max_evaluations {
    state.root = xl + (xh - xl) * fl / (fl - fh)
    let froot = f.value(state.root)
    state.evaluation_number += 1
    let del = if froot < 0.0 { xl - state.root } else { xh - state.root }
    if froot < 0.0 {
      xl = state.root
      fl = froot
    } else {
      xh = state.root
      fh = froot
    }
    if del.abs() < accuracy || @math.close(froot, 0.0) {
      return state.root
    }
  }
  @base.ql_fail(
    "maximum number of function evaluations (" +
    state.max_evaluations.to_string() +
    ") exceeded",
  )
}
