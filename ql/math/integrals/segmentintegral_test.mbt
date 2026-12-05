///|
test "segment rule evaluates the composite trapezoid and skips close bounds" {
  let integrator : &@integrals.Integrator = @integrals.SegmentIntegral::new(2)
  let mut calls = 0
  let square : (Double) -> Double raise = x => {
    calls += 1
    x * x
  }
  assert_eq(integrator.call(square, 1.0, 0.0), -0.375)
  assert_eq(calls, 3)
  assert_eq(integrator.call(square, 1.0, 1.0 + @base.QL_EPSILON), 0.0)
  assert_eq(calls, 3)
}
