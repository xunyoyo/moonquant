// Ported from QuantLib v1.44 ql/math/optimization/armijo.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/armijo.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré

///|
pub struct ArmijoLineSearch {
  priv base_ : LineSearchBase
  priv alpha : Double
  priv beta : Double
}

///|
pub fn ArmijoLineSearch::new(
  eps~ : Double = 1.0e-8,
  alpha~ : Double = 0.05,
  beta~ : Double = 0.65,
) -> ArmijoLineSearch raise {
  { base_: LineSearchBase::new(_initial_step=eps), alpha, beta, }
}

///|
fn LineSearchBase::prepare_trial(
  self : LineSearchBase,
  problem : Problem,
  value : Double,
) -> Unit raise {
  self.last_function_value = value
  self.last_gradient_norm2 = if self.last_gradient.is_empty() {
    problem.gradient_norm_value()
  } else {
    -self.last_gradient.dot_product(self.search_direction)
  }
  self.last_gradient = @linear_algebra.QlArray::new(
    problem.current_value.length(),
  )
}

///|
fn LineSearchBase::evaluate_trial(
  self : LineSearchBase,
  problem : Problem,
  constraint : Constraint,
  step : Double,
) -> Double raise {
  self.last_x = problem.current_value()
  let step = self.update(self.last_x, self.search_direction, step, constraint)
  self.last_function_value = problem.value(self.last_x)
  step
}

///|
fn LineSearchBase::evaluate_trial_gradient(
  self : LineSearchBase,
  problem : Problem,
) -> Unit raise {
  // QuantLib fills the same gradient buffer for each trial within a search.
  problem.gradient_evaluation += 1
  problem.cost_function.gradient(self.last_gradient, self.last_x)
}

///|
pub impl LineSearch for ArmijoLineSearch with fn base(self) {
  self.base_
}

///|
pub impl LineSearch for ArmijoLineSearch with fn search(
  self,
  problem,
  ec_type,
  end_criteria,
  initial_step,
) {
  let constraint = problem.constraint()
  let base = self.base_
  base.set_succeed(true)
  let value = problem.function_value()
  base.prepare_trial(problem, value)
  let mut step = base.evaluate_trial(problem, constraint, initial_step)
  let mut iteration = 0
  if base.last_function_value - value >
    -self.alpha * step * base.last_gradient_norm2 {
    while true {
      iteration += 1
      step *= self.beta
      let old_value = base.last_function_value
      step = base.evaluate_trial(problem, constraint, step)
      base.evaluate_trial_gradient(problem)
      let max_iterations = end_criteria.check_max_iterations(iteration, ec_type)
      let bound = -self.alpha * step * base.last_gradient_norm2
      if max_iterations {
        base.set_succeed(false)
        break
      }
      if !(base.last_function_value - value > bound ||
        old_value - value <= bound / self.beta) {
        break
      }
    }
  }
  base.evaluate_trial_gradient(problem)
  base.set_last_gradient_norm2(
    base.last_gradient.dot_product(base.last_gradient),
  )
  step
}

///|
pub extend ArmijoLineSearch with LineSearch::{search}
