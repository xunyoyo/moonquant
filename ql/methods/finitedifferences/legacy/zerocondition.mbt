// Ported from QuantLib v1.44 ql/methods/finitedifferences/zerocondition.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
/// Zero exercise condition used in CEV models.
pub struct ZeroCondition(Unit)

///|
pub fn ZeroCondition::new() -> ZeroCondition {
  ZeroCondition(())
}

///|
/// Applies the zero exercise condition to a QlArray in place.
pub fn ZeroCondition::apply_to(
  _self : ZeroCondition,
  values : @linear_algebra.QlArray,
  _time : @base.Time,
) -> Unit {
  for i = 0; i < values.length(); i = i + 1 {
    let value = values[i]
    // std::max(value, 0.0) keeps its first argument on ties and NaN.
    values[i] = if value < 0.0 { 0.0 } else { value }
  }
}

///|
/// Adapts the condition to the legacy step-condition callback.
pub fn ZeroCondition::as_step_condition(
  self : ZeroCondition,
) -> StepCondition[@linear_algebra.QlArray] {
  StepCondition::new(fn(values, time) { self.apply_to(values, time) })
}
