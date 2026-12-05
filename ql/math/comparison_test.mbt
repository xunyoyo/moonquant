// Tests derived from QuantLib v1.44 ql/math/comparison.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl

///|
test "comparison handles equality and near-zero values" {
  assert_true(@math.close(1.0, 1.0))
  assert_true(@math.close(0.0, 1.0e-30))
  assert_true(!@math.close(0.0, 1.0e-28))
  assert_true(@math.close_enough(0.0, 1.0e-30))
  assert_true(!@math.close_enough(0.0, 1.0e-28))
}

///|
test "close uses both relative bounds while close_enough uses either" {
  let x = 1.0e9
  let y = x + 222.04463
  let n = 1_000_000_000
  assert_true(!@math.close(x, y, n~))
  assert_true(@math.close_enough(x, y, n~))
  assert_true(@math.close(y, x, n~) == @math.close(x, y, n~))
  assert_true(@math.close_enough(y, x, n~) == @math.close_enough(x, y, n~))
}
