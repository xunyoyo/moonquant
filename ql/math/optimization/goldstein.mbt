// Ported from QuantLib v1.44 ql/math/optimization/goldstein.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/goldstein.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Cheng Li

///|
pub struct GoldsteinLineSearch {
  priv base_ : LineSearchBase
  priv alpha : Double
  priv beta : Double
  priv extrapolation : Double
}

///|
pub fn GoldsteinLineSearch::new(
  eps~ : Double = 1.0e-8,
  alpha~ : Double = 0.05,
  beta~ : Double = 0.65,
  extrapolation~ : Double = 1.5,
) -> GoldsteinLineSearch raise {
  { base_: LineSearchBase::new(_initial_step=eps), alpha, beta, extrapolation, }
}

///|
pub impl LineSearch for GoldsteinLineSearch with fn base(self) {
  self.base_
}

///|
pub impl LineSearch for GoldsteinLineSearch with fn search(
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
  let mut left = 0.0
  let mut right = 0.0
  let mut iteration = 0
  while base.last_function_value - value <
        -self.beta * step * base.last_gradient_norm2 ||
        base.last_function_value - value >
        -self.alpha * step * base.last_gradient_norm2 {
    if base.last_function_value - value >
      -self.alpha * step * base.last_gradient_norm2 {
      right = step
    } else {
      left = step
    }
    iteration += 1
    step = if @math.close_enough(right, 0.0) {
      step * self.extrapolation
    } else {
      (left + right) / 2.0
    }
    step = base.evaluate_trial(problem, constraint, step)
    base.evaluate_trial_gradient(problem)
    if end_criteria.check_max_iterations(iteration, ec_type) {
      base.set_succeed(false)
      break
    }
  }
  base.evaluate_trial_gradient(problem)
  base.set_last_gradient_norm2(
    base.last_gradient.dot_product(base.last_gradient),
  )
  step
}

///|
pub extend GoldsteinLineSearch with LineSearch::{search}
