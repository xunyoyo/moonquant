// Ported from QuantLib v1.44 ql/math/integrals/simpsonintegral.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Roman Gitlin
// Copyright (C) 2003 StatPro Italia srl

///|
/// Simpson extrapolation of successive trapezoid estimates.
pub struct SimpsonIntegral {
  priv trapezoid : TrapezoidIntegral[Default]
}

///|
pub fn SimpsonIntegral::new(
  accuracy : Double,
  max_iterations : @base.Size,
) -> SimpsonIntegral raise @base.QlError {
  {
    trapezoid: TrapezoidIntegral::new(accuracy, max_iterations, Default::new()),
  }
}

///|
pub impl Integrator for SimpsonIntegral with fn base(self) {
  Integrator::base(self.trapezoid)
}

///|
pub impl Integrator for SimpsonIntegral with fn integrate(self, f, a, b) {
  let state = Integrator::base(self)
  let estimate = (f(a) + f(b)) * (b - a) / 2.0
  state.increase_number_of_evaluations(2)
  for iteration = 1, intervals = 1, estimate = estimate, adjusted = estimate {
    let refined = TrapezoidIntegrationPolicy::integrate(
      self.trapezoid.policy,
      f,
      a,
      b,
      estimate,
      intervals,
    )
    state.increase_number_of_evaluations(intervals)
    let refined_adjusted = (4.0 * refined - estimate) / 3.0
    if (adjusted - refined_adjusted).abs() <=
      Integrator::absolute_accuracy(self) &&
      iteration > 5 {
      return refined_adjusted
    }
    if iteration + 1 >= Integrator::max_evaluations(self) {
      break
    }
    continue iteration + 1, intervals * 2, refined, refined_adjusted
  }
  @base.ql_fail("max number of iterations reached")
}
