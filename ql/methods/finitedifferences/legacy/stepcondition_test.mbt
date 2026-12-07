// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepcondition.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
test "stepcondition::NullCondition preserves a vector of arrays" {
  let first = @linear_algebra.QlArray::from_iter([1.0, 2.0, 3.0].iter())
  let second = @linear_algebra.QlArray::from_iter([4.0, 5.0, 6.0].iter())
  let states = [first, second]
  let condition : @legacy.NullCondition[Array[@linear_algebra.QlArray]] = @legacy.NullCondition::new()
  condition.apply_to(states, 0.5)
  assert_eq(states.length(), 2)
  assert_eq(states[0][0], 1.0)
  assert_eq(states[0][1], 2.0)
  assert_eq(states[0][2], 3.0)
  assert_eq(states[1][0], 4.0)
  assert_eq(states[1][1], 5.0)
  assert_eq(states[1][2], 6.0)
}

///|
suberror MissingStepFixing {
  MissingStepFixing(Double)
}

///|
test "stepcondition::apply_to propagates a custom fixing error" {
  let state = @linear_algebra.QlArray::from_iter([1.0, 2.0].iter())
  let condition : @legacy.StepCondition[@linear_algebra.QlArray] = @legacy.StepCondition::new((
      _,
      time,
    ) => raise MissingStepFixing(time),
  )
  let result = Ok(condition.apply_to(state, 0.5)) catch { error => Err(error) }
  guard result is Err(MissingStepFixing(time)) else {
    fail("expected MissingStepFixing from the step condition")
  }
  assert_eq(time, 0.5)
}
