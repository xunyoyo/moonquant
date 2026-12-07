// Ported from QuantLib v1.44 ql/methods/finitedifferences/zerocondition.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
test "zerocondition::apply_to clamps negative values and accepts an empty array" {
  let values = @linear_algebra.QlArray::from_iter([-2.0, 0.0, 3.0].iter())
  let zero = @legacy.ZeroCondition::new()
  let condition : @legacy.StepCondition[@linear_algebra.QlArray] = zero.as_step_condition()
  condition.apply_to(values, 0.5)
  assert_eq(values[0], 0.0)
  assert_eq(values[1], 0.0)
  assert_eq(values[2], 3.0)

  let empty = @linear_algebra.QlArray::new(0)
  zero.apply_to(empty, 1.0)
  assert_eq(empty.length(), 0)
}
