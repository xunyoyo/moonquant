// Ported from QuantLib v1.44 `ql/math/solvers1d/brent.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Brent solver implementation.
pub struct Brent {
  solver : Solver1D
}

///|
/// Creates a Solver1D configured to use Brent's method.
pub fn Brent::new() -> Brent {
  { solver: Solver1D::new(brent_solve), }
}

///|
pub fn Brent::solveImpl(
  self : Brent,
  f : &SolverFunction,
  accuracy : Double,
) -> Double raise {
  brent_solve(f, accuracy, self.solver.state)
}

///|
pub fn Brent::set_max_evaluations(self : Brent, evaluations : Int32) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn Brent::set_lower_bound(self : Brent, lower_bound : Double) -> Unit {
  self.solver.set_lower_bound(lower_bound)
}

///|
pub fn Brent::set_upper_bound(self : Brent, upper_bound : Double) -> Unit {
  self.solver.set_upper_bound(upper_bound)
}

///|
pub fn Brent::solve_with_step(
  self : Brent,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  self.solver.solve_with_step(f, accuracy, guess, step)
}

///|
pub fn Brent::solve_with_bracket(
  self : Brent,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  self.solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
}

///|
fn brent_solve(
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  let mut froot = f.value(state.root)
  state.evaluation_number += 1
  if froot * state.fx_min < 0.0 {
    state.x_max = state.x_min
    state.fx_max = state.fx_min
  } else {
    state.x_min = state.x_max
    state.fx_min = state.fx_max
  }
  let mut d = state.root - state.x_max
  let mut e = d
  let mut p = 0.0
  let mut q = 0.0
  let mut r = 0.0
  let mut s = 0.0
  let mut x_acc1 = 0.0
  let mut x_mid = 0.0
  while state.evaluation_number <= state.max_evaluations {
    if (froot > 0.0 && state.fx_max > 0.0) ||
      (froot < 0.0 && state.fx_max < 0.0) {
      state.x_max = state.x_min
      state.fx_max = state.fx_min
      e = state.root - state.x_min
      d = e
    }
    if state.fx_max.abs() < froot.abs() {
      state.x_min = state.root
      state.root = state.x_max
      state.x_max = state.x_min
      state.fx_min = froot
      froot = state.fx_max
      state.fx_max = state.fx_min
    }
    x_acc1 = 2.0 * @base.QL_EPSILON * state.root.abs() + 0.5 * accuracy
    x_mid = (state.x_max - state.root) / 2.0
    if x_mid.abs() <= x_acc1 || @math.close(froot, 0.0) {
      let _ = f.value(state.root)
      state.evaluation_number += 1
      return state.root
    }
    if e.abs() >= x_acc1 && state.fx_min.abs() > froot.abs() {
      s = froot / state.fx_min
      if @math.close(state.x_min, state.x_max) {
        p = 2.0 * x_mid * s
        q = 1.0 - s
      } else {
        q = state.fx_min / state.fx_max
        r = froot / state.fx_max
        p = s *
          (2.0 * x_mid * q * (q - r) - (state.root - state.x_min) * (r - 1.0))
        q = (q - 1.0) * (r - 1.0) * (s - 1.0)
      }
      if p > 0.0 {
        q = -q
      }
      p = p.abs()
      let min1 = 3.0 * x_mid * q - (x_acc1 * q).abs()
      let min2 = (e * q).abs()
      if 2.0 * p < (if min1 < min2 { min1 } else { min2 }) {
        e = d
        d = p / q
      } else {
        d = x_mid
        e = d
      }
    } else {
      d = x_mid
      e = d
    }
    state.x_min = state.root
    state.fx_min = froot
    if d.abs() > x_acc1 {
      state.root += d
    } else {
      state.root += brent_sign(x_acc1, x_mid)
    }
    froot = f.value(state.root)
    state.evaluation_number += 1
  }
  @base.ql_fail(
    "maximum number of function evaluations (" +
    state.max_evaluations.to_string() +
    ") exceeded",
  )
}

///|
fn brent_sign(a : Double, b : Double) -> Double {
  if b >= 0.0 {
    a.abs()
  } else {
    -a.abs()
  }
}
