///|
test "two-dimensional integration nests the y rule and preserves direction" {
  let integral = @integrals.TwoDimensionalIntegral::new(
    @integrals.SegmentIntegral::new(2),
    @integrals.SegmentIntegral::new(4),
  )
  let mut calls = 0
  let linear : (Double, Double) -> Double raise = (x, y) => {
    calls += 1
    2.0 * x + y
  }
  assert_eq(integral.call(linear, (1.0, 2.0), (3.0, 5.0)), 45.0)
  assert_eq(calls, 15)
  assert_eq(integral.call(linear, (1.0, 5.0), (3.0, 2.0)), -45.0)
  assert_eq(calls, 30)
}
