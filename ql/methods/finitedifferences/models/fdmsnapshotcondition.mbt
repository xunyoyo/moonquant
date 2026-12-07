// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmsnapshotcondition.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmsnapshotcondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Captures the finite-difference state at a specified time.
pub struct FdmSnapshotCondition {
  priv time : Double
  priv mut values : @linear_algebra.QlArray
}

///|
pub fn FdmSnapshotCondition::new(time : Double) -> FdmSnapshotCondition {
  { time, values: @linear_algebra.QlArray::from_buffer([]), }
}

///|
pub fn FdmSnapshotCondition::apply_to(
  self : FdmSnapshotCondition,
  state : @linear_algebra.QlArray,
  time : Double,
) -> Unit {
  if time == self.time {
    self.values = state.copy()
  }
}

///|
pub fn FdmSnapshotCondition::get_time(self : FdmSnapshotCondition) -> Double {
  self.time
}

///|
/// Returns a copy of the stored snapshot (K0033).
pub fn FdmSnapshotCondition::get_values(
  self : FdmSnapshotCondition,
) -> @linear_algebra.QlArray {
  self.values.copy()
}

///|
pub fn FdmSnapshotCondition::as_step_condition(
  self : FdmSnapshotCondition,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) { self.apply_to(state, time) })
}
