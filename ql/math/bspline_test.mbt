///|
test "BSpline evaluates a quadratic clamped basis" {
  let spline = @math.BSpline::new(2, 2, [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]) catch {
    _ => abort("valid knot vector rejected")
  }
  @testkit.assert_golden(spline.evaluate(0, 2.0), 0.5, atol=1.0e-15, rtol=0.0)
}
