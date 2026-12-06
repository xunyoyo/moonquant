// Ported from QuantLib v1.44 ql/math/optimization/constraint.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/constraint.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2012 Mateusz Kapturski

///|
priv struct StoredBounds {
  high : @linear_algebra.QlArray
  low : @linear_algebra.QlArray
}

///|
impl @optimization.ConstraintImpl for StoredBounds with fn is_satisfied(_, _) {
  true
}

///|
impl @optimization.ConstraintImpl for StoredBounds with fn upper_bound(self, _) {
  self.high
}

///|
impl @optimization.ConstraintImpl for StoredBounds with fn lower_bound(self, _) {
  self.low
}

///|
test "constraint copies bounds supplied by a custom implementation" {
  let bounds : StoredBounds = {
    high: @linear_algebra.QlArray::new(1, fill=5.0),
    low: @linear_algebra.QlArray::new(1, fill=-5.0),
  }
  let constraint = @optimization.Constraint::new(implementation=bounds)
  let input = @linear_algebra.QlArray::new(1)
  let high = constraint.upper_bound(input)
  let low = constraint.lower_bound(input)
  high[0] = 9.0
  low[0] = -9.0
  assert_eq(constraint.upper_bound(input)[0], 5.0)
  assert_eq(constraint.lower_bound(input)[0], -5.0)
}
