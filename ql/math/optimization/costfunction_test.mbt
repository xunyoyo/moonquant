// Ported from QuantLib v1.44 ql/math/optimization/costfunction.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2015 Peter Caspers

///|
test "cost function returns a copy even when the callback returns its input" {
  let input = @linear_algebra.QlArray::new(1, fill=1.0)
  let cost = @optimization.SimpleCostFunction::new(x => x)
  let result = @optimization.CostFunction::values(cost, input)
  result[0] = 2.0
  assert_eq(input[0], 1.0)
  result[0] = 9.0
  assert_eq(input[0], 1.0)
}
