// Ported from QuantLib v1.44 ql/math/integrals/trapezoidintegral.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Roman Gitlin
// Copyright (C) 2003 StatPro Italia srl

///|
/// Refines an estimate over `intervals` subintervals.
/// `nb_evaluations` corresponds to QuantLib's `nbEvalutions` and gives the
/// factor by which the number of subintervals grows on each refinement.
pub(open) trait TrapezoidIntegrationPolicy {
  fn integrate(
    Self,
    (Double) -> Double raise,
    Double,
    Double,
    Double,
    @base.Size,
  ) -> Double raise
  fn nb_evaluations(Self) -> @base.Size
}

///|
/// Evaluates one new node per subinterval, doubling the number of intervals.
pub struct Default(Unit)

///|
pub fn Default::new() -> Default {
  Default(())
}

///|
pub impl TrapezoidIntegrationPolicy for Default with fn integrate(
  _,
  f,
  a,
  b,
  estimate,
  intervals,
) {
  let mut sum = 0.0
  let dx = (b - a) / intervals.to_double()
  for i = 0, x = a + dx / 2.0; i < intervals; i = i + 1, x = x + dx {
    sum += f(x)
  }
  (estimate + dx * sum) / 2.0
}

///|
pub impl TrapezoidIntegrationPolicy for Default with fn nb_evaluations(_) {
  2
}

///|
/// Evaluates two new nodes per subinterval, tripling the number of intervals.
pub struct MidPoint(Unit)

///|
pub fn MidPoint::new() -> MidPoint {
  MidPoint(())
}

///|
pub impl TrapezoidIntegrationPolicy for MidPoint with fn integrate(
  _,
  f,
  a,
  b,
  estimate,
  intervals,
) {
  let mut sum = 0.0
  let dx = (b - a) / intervals.to_double()
  let offset = 2.0 * dx / 3.0
  for i = 0, x = a + dx / 6.0; i < intervals; i = i + 1, x = x + dx {
    sum += f(x) + f(x + offset)
  }
  (estimate + dx * sum) / 3.0
}

///|
pub impl TrapezoidIntegrationPolicy for MidPoint with fn nb_evaluations(_) {
  3
}

///|
/// Composite trapezoid rule with a caller-selected refinement policy.
pub struct TrapezoidIntegral[P] {
  priv state : IntegratorBase
  priv policy : P
}

///|
/// Stores the policy instance that takes the place of the C++ static policy.
#warnings("-unused_trait_bound")
pub fn[P : TrapezoidIntegrationPolicy] TrapezoidIntegral::new(
  accuracy : Double,
  max_iterations : @base.Size,
  policy : P,
) -> TrapezoidIntegral[P] raise @base.QlError {
  { state: IntegratorBase::new(accuracy, max_iterations), policy, }
}

///|
pub impl[P : TrapezoidIntegrationPolicy] Integrator for TrapezoidIntegral[P] with fn base(
  self,
) {
  self.state
}

///|
pub impl[P : TrapezoidIntegrationPolicy] Integrator for TrapezoidIntegral[P] with fn integrate(
  self,
  f,
  a,
  b,
) {
  let estimate = (f(a) + f(b)) * (b - a) / 2.0
  self.state.increase_number_of_evaluations(2)
  for iteration = 1, intervals = 1, estimate = estimate {
    let refined = self.policy.integrate(f, a, b, estimate, intervals)
    let factor = self.policy.nb_evaluations()
    self.state.increase_number_of_evaluations(intervals * (factor - 1))
    if (estimate - refined).abs() <= Integrator::absolute_accuracy(self) &&
      iteration > 5 {
      return refined
    }
    if iteration + 1 >= Integrator::max_evaluations(self) {
      break
    }
    continue iteration + 1, intervals * factor, refined
  }
  @base.ql_fail("max number of iterations reached")
}
