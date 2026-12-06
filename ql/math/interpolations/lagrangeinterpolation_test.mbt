// Ported from QuantLib v1.44 ql/math/interpolations/lagrangeinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
test "Lagrange replacement ordinates reuse the source weights" {
  let x = [1.0, 2.0, 3.0]
  let original = @interpolations.LagrangeInterpolation::new(x, [1.0, 4.0, 9.0])
  let updated = @interpolations.UpdatedYInterpolation::new(original, [
    2.0, 8.0, 18.0,
  ])
  assert_true((original.call(1.5) - 2.25).abs() < 1.0e-12)
  assert_true((original.derivative(1.5) - 3.0).abs() < 1.0e-12)
  assert_true((original.derivative(2.0) - 4.0).abs() < 1.0e-12)
  assert_eq(updated.updated_value(2.0), 8.0)
  assert_true((updated.updated_value(1.5) - 4.5).abs() < 1.0e-12)
  assert_true((updated.updated_value(4.0) - 32.0).abs() < 1.0e-12)
  x[2] = 4.0
  original.update()
  assert_true((updated.updated_value(3.0) - 13.333333333333334).abs() < 1.0e-12)
  assert_eq(original.value([2.0, 8.0, 18.0], 4.0), 18.0)
}
