// Ported from QuantLib v1.44 `ql/math/solvers1d/halley.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Halley 1-D solver. The function must provide first and second derivatives.
pub struct Halley {
  solver : Solver1D
}

///|
pub fn Halley::new() -> Halley {
  {
    solver: Solver1D::new(fn(_, _, _) raise {
      @base.ql_fail("Halley solver callback is not initialized")
    }),
  }
}

///|
pub fn Halley::solveImpl(
  self : Halley,
  f : &HalleyFunction,
  accuracy : Double,
) -> Double raise {
  let solver = make_halley_solver(self, f)
  halley_solve(f, f, accuracy, solver.state)
}

///|
pub fn Halley::set_max_evaluations(self : Halley, evaluations : Int32) -> Unit {
  self.solver.set_max_evaluations(evaluations)
}

///|
pub fn Halley::set_lower_bound(self : Halley, bound : Double) -> Unit {
  self.solver.set_lower_bound(bound)
}

///|
pub fn Halley::set_upper_bound(self : Halley, bound : Double) -> Unit {
  self.solver.set_upper_bound(bound)
}

///|
pub fn Halley::solve_with_step(
  self : Halley,
  f : &HalleyFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  make_halley_solver(self, f).solve_with_step(f, accuracy, guess, step)
}

///|
pub fn Halley::solve_with_bracket(
  self : Halley,
  f : &HalleyFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  make_halley_solver(self, f).solve_with_bracket(
    f, accuracy, guess, x_min, x_max,
  )
}

///|
fn make_halley_solver(config : Halley, f : &HalleyFunction) -> Solver1D {
  let solver = Solver1D::new(fn(base_f, accuracy, state) raise {
    halley_solve(f, base_f, accuracy, state)
  })
  solver.state.max_evaluations = config.solver.state.max_evaluations
  solver.state.lower_bound = config.solver.state.lower_bound
  solver.state.upper_bound = config.solver.state.upper_bound
  solver.state.lower_bound_enforced = config.solver.state.lower_bound_enforced
  solver.state.upper_bound_enforced = config.solver.state.upper_bound_enforced
  solver
}

///|
fn halley_solve(
  halley_f : &HalleyFunction,
  f : &SolverFunction,
  accuracy : Double,
  state : Solver1DState,
) -> Double raise {
  while true {
    state.evaluation_number += 1
    if state.evaluation_number > state.max_evaluations {
      break
    }
    let fx = f.value(state.root)
    let f_prime = match f.derivative(state.root) {
      Some(v) => v
      None => @base.ql_fail("Halley requires function's derivative")
    }
    let f_second = halley_f.second_derivative(state.root)
    let lf = fx * f_second / (f_prime * f_prime)
    let step = 1.0 / (1.0 - 0.5 * lf) * fx / f_prime
    state.root -= step
    if (state.x_min - state.root) * (state.root - state.x_max) < 0.0 {
      let safe_solver = NewtonSafe::new()
      safe_solver.set_max_evaluations(
        state.max_evaluations - state.evaluation_number,
      )
      return safe_solver.solve_with_bracket(
        f,
        accuracy,
        state.root + step,
        state.x_min,
        state.x_max,
      )
    }
    if step.abs() < accuracy {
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
