// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepcondition.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Condition applied to a state at each time step.
pub struct StepCondition[T] {
  callback : (T, @base.Time) -> Unit raise
}

///|
pub fn[T] StepCondition::new(
  callback : (T, @base.Time) -> Unit raise,
) -> StepCondition[T] {
  { callback, }
}

///|
pub fn[T] StepCondition::apply_to(
  self : StepCondition[T],
  state : T,
  time : @base.Time,
) -> Unit raise {
  (self.callback)(state, time)
}

///|
/// No-op step condition.
pub struct NullCondition[T] {
  marker : (T) -> T
}

///|
pub fn[T] NullCondition::new() -> NullCondition[T] {
  { marker: fn(value) { value }, }
}

///|
pub fn[T] NullCondition::apply_to(
  _self : NullCondition[T],
  _state : T,
  _time : @base.Time,
) -> Unit {
  ()
}

///|
pub fn[T] NullCondition::as_step_condition(
  _self : NullCondition[T],
) -> StepCondition[T] {
  StepCondition::new(fn(_state, _time) { () })
}
