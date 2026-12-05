// Ported from QuantLib v1.44 ql/termstructures/yield/forwardstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/forwardstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// Constructor state for derived forward-rate term structures.
pub struct ForwardRateStructureBase {
  priv zero_base_ : ZeroYieldStructureBase
}

///|
pub fn ForwardRateStructureBase::new(
  day_counter? : @time.DayCounter,
) -> ForwardRateStructureBase {
  { zero_base_: ZeroYieldStructureBase::new(day_counter?), }
}

///|
pub fn ForwardRateStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> ForwardRateStructureBase raise @base.QlError {
  {
    zero_base_: ZeroYieldStructureBase::with_reference_date(
      reference_date,
      calendar?,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
pub fn ForwardRateStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> ForwardRateStructureBase raise @base.QlError {
  {
    zero_base_: ZeroYieldStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
pub fn ForwardRateStructureBase::zero_base(
  self : ForwardRateStructureBase,
) -> ZeroYieldStructureBase {
  self.zero_base_
}

///|
/// Adapter for continuously compounded instantaneous forwards. QuantLib
/// deprecated this adapter in v1.42 in favor of ZeroYieldStructure.
/// Implement YieldTermStructure::zero_yield_impl by delegating to
/// ForwardRateStructure::integrated_zero_yield to use its trapezoidal rule.
pub(open) trait ForwardRateStructure: ZeroYieldStructure {
  // Protected in C++. Implementations must allow extrapolation.
  fn forward_impl(Self, Double) -> Double raise @base.QlError
  fn integrated_zero_yield(Self, Double) -> Double raise @base.QlError = _
}

///|
/// Default implementation of the C++ protected zeroYieldImpl.
impl ForwardRateStructure with fn integrated_zero_yield(self, time) raise @base.QlError {
  let initial_forward = self.forward_impl(0.0)
  if time == 0.0 {
    return initial_forward
  }
  let step = time / 1000.0
  if step == 0.0 {
    // A subnormal time can underflow when divided by the step count.
    return initial_forward
  }
  let mut sum = 0.5 * initial_forward
  for point = step; point < time; point = point + step {
    sum += self.forward_impl(point)
  }
  sum += 0.5 * self.forward_impl(time)
  sum * step / time
}
