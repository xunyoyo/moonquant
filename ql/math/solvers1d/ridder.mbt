// Ported from QuantLib v1.44 `ql/math/solvers1d/ridder.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Ridder 1-D solver.
pub struct Ridder {
  solver : Solver1D
}

///|
pub fn Ridder::new() -> Ridder {
  { solver: Solver1D::new(ridder_solve), }
}

///|
pub fn Ridder::solveImpl(
  self : Ridder,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  ridder_solve(f, accuracy, self.solver.state)
}

///|
pub fn Ridder::set_max_evaluations(self : Ridder, evaluations : Int32) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn Ridder::set_lower_bound(self : Ridder, bound : Double) -> Unit {
  self.solver.set_lower_bound(bound)
}

///|
pub fn Ridder::set_upper_bound(self : Ridder, bound : Double) -> Unit {
  self.solver.set_upper_bound(bound)
}

///|
pub fn Ridder::solve_with_step(
  self : Ridder,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn Ridder::solve_with_bracket(
  self : Ridder,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn ridder_sign(a : Double, b : Double) -> Double {
  if b >= 0.0 {
    a.abs()
  } else {
    -a.abs()
  }
}

///|
fn ridder_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let x_accuracy = accuracy / 100.0
  state.root = @base.QL_MIN_REAL
  while state.evaluation_number <= state.max_evaluations {
    let x_mid = 0.5 * (state.x_min + state.x_max)
    let fx_mid = f.value(x_mid)
    state.evaluation_number += 1
    let s = (fx_mid * fx_mid - state.fx_min * state.fx_max).sqrt()
    if @math.close(s, 0.0) {
      let _ = f.value(state.root)
      state.evaluation_number += 1
      return state.root
    }
    let next_root = x_mid +
      (x_mid - state.x_min) *
      ((if state.fx_min >= state.fx_max { 1.0 } else { -1.0 }) * fx_mid / s)
    if (next_root - state.root).abs() <= x_accuracy {
      let _ = f.value(state.root)
      state.evaluation_number += 1
      return state.root
    }
    state.root = next_root
    let froot = f.value(state.root)
    state.evaluation_number += 1
    if @math.close(froot, 0.0) {
      return state.root
    }
    if ridder_sign(fx_mid, froot) != fx_mid {
      state.x_min = x_mid
      state.fx_min = fx_mid
      state.x_max = state.root
      state.fx_max = froot
    } else if ridder_sign(state.fx_min, froot) != state.fx_min {
      state.x_max = state.root
      state.fx_max = froot
    } else if ridder_sign(state.fx_max, froot) != state.fx_max {
      state.x_min = state.root
      state.fx_min = froot
    } else {
      @base.ql_fail("never get here.")
    }
    if (state.x_max - state.x_min).abs() <= x_accuracy {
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
