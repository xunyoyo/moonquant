///|
test "discrete quadrature on nonuniform samples with a trapezoid tail" {
  let grid = @linear_algebra.QlArray::from_buffer([0.0, 1.0, 3.0, 4.0])
  let samples = @linear_algebra.QlArray::from_buffer([0.0, 1.0, 9.0, 16.0])
  let simpson = @integrals.DiscreteSimpsonIntegral::new()
  assert_eq(simpson.call(grid, samples), 21.5)
  assert_eq(
    @integrals.DiscreteTrapezoidIntegral::new().call(grid, samples),
    23.0,
  )
}

///|
test "fixed-grid integrators report the configured evaluations" {
  let trapezoid : &@integrals.Integrator = @integrals.DiscreteTrapezoidIntegrator::new(
    4,
  )
  assert_eq(trapezoid.call(x => x, 0.0, 3.0), 4.5)
  assert_eq(trapezoid.number_of_evaluations(), 4)
  let simpson : &@integrals.Integrator = @integrals.DiscreteSimpsonIntegrator::new(
    4,
  )
  // Simpson's rule on [0, 2] and a trapezoid on [2, 3].
  assert_true((simpson.call(x => x * x, 0.0, 3.0) - 55.0 / 6.0).abs() < 1.0e-14)
  assert_eq(simpson.number_of_evaluations(), 4)
}
