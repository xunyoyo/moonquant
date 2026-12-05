// Ported from QuantLib v1.44 ql/math/integrals/segmentintegral.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/segmentintegral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2015 Peter Caspers

///|
/// Composite trapezoid rule with a fixed number of intervals.
pub struct SegmentIntegral {
  priv state : IntegratorBase
  priv intervals : @base.Size
}

///|
pub fn SegmentIntegral::new(
  intervals : @base.Size,
) -> SegmentIntegral raise @base.QlError {
  let state = IntegratorBase::new(1.0, 1)
  @base.ql_require(intervals > 0, "at least 1 interval needed, 0 given")
  { state, intervals, }
}

///|
pub impl Integrator for SegmentIntegral with fn base(self) {
  self.state
}

///|
pub impl Integrator for SegmentIntegral with fn integrate(self, f, a, b) {
  if @math.close_enough(a, b) {
    return 0.0
  }
  let dx = (b - a) / self.intervals.to_double()
  let mut sum = 0.5 * (f(a) + f(b))
  let end = b - 0.5 * dx
  for x = a + dx; x < end; x = x + dx {
    sum += f(x)
  }
  sum * dx
}
