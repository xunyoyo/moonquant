// Ported from QuantLib v1.44 test-suite/integrals.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2015 Peter Caspers

///|
test "integrals.cpp::testPiecewiseIntegral" {
  let knots = [1.0, 2.0, 3.0, 4.0, 5.0]
  let values = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]
  let segment : &@integrals.Integrator = @integrals.SegmentIntegral::new(1)
  let integral = PiecewiseIntegral::new(segment, knots)
  let f = fn(x : Double) -> Double raise {
    piecewise_function(knots, values, x)
  }
  let cases = [
    (-1.0, 0.0, 1.0),
    (0.0, 1.0, 1.0),
    (0.0, 1.5, 2.0),
    (0.0, 2.0, 3.0),
    (0.0, 2.5, 4.5),
    (0.0, 3.0, 6.0),
    (0.0, 4.0, 10.0),
    (0.0, 5.0, 15.0),
    (0.0, 6.0, 21.0),
    (0.0, 7.0, 27.0),
    (3.5, 4.5, 4.5),
    (5.0, 10.0, 30.0),
    (9.0, 10.0, 6.0),
  ]
  for _, case in cases {
    let (a, b, expected) = case
    let actual = @integrals.Integrator::call(integral, f, a, b)
    assert_true(
      @ql_math.close(actual, expected),
      msg="[{a}, {b}]: expected {expected}, got {actual}",
    )
  }
}
