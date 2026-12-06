///|
test "fractional kernel uses the upper partition endpoint for a single factor" {
  let kernel = @ode.FractionalKernelApproximation::new(0.5, 1, 2.0)
  assert_eq(kernel.size(), 1)
  @testkit.assert_close_fraction(
    kernel.weights()[0],
    0.9003163161571061,
    1.0e-14,
  )
  @testkit.assert_close_fraction(kernel.rates()[0], 2.0 / 3.0, 1.0e-14)
}

///|
test "fractional kernel retains small weights near unit order and protects stored coefficients" {
  let almost_unit = @ode.FractionalKernelApproximation::new(
    1.0 - 1.0e-12,
    4,
    2.0,
  )
  for i in 0..<almost_unit.size() {
    assert_true(almost_unit.weights()[i] > 0.0)
  }
  let unit = @ode.FractionalKernelApproximation::new(1.0, 4, 2.0)
  let weights = unit.weights()
  let rates = unit.rates()
  assert_eq(weights[0], 1.0)
  assert_eq(rates[0], 0.0)
  for i in 1..<unit.size() {
    assert_eq(weights[i], 0.0)
  }
  weights[0] = 0.0
  rates[0] = 1.0
  assert_eq(unit.evaluate(2.0), 1.0)
}
