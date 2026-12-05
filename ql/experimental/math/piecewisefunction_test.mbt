// Ported from QuantLib v1.44 `ql/experimental/math/piecewisefunction.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Peter Caspers

///|
enum Regime {
  Low
  High
}

///|
test "piecewise function preserves enum values at a knot" {
  let knots = [1.0]
  let values = [Regime::Low, Regime::High]
  assert_true(@math.piecewise_function(knots, values, 0.5) is Low)
  assert_true(@math.piecewise_function(knots, values, 1.0) is High)
}

///|
test "piecewise function uses the upper bound and ignores extra values" {
  let knots = [1, 1, 3]
  let values = ["first", "unused", "middle", "last", "extra"]
  assert_eq(@math.piecewise_function(knots, values, 1), "middle")
  assert_eq(@math.piecewise_function(knots, values, 2), "middle")
  assert_eq(@math.piecewise_function(knots, values, 3), "last")
  assert_eq(@math.piecewise_function(knots, values, 4), "last")
}

///|
test "piecewise function extends the last value and supports empty knots" {
  assert_eq(@math.piecewise_function([1.0, 2.0, 3.0], [10, 20], 3.0), 20)
  assert_eq(@math.piecewise_function([], [10, 20], 3.0), 10)
}
