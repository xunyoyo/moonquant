///|
test "adaptive Runge–Kutta integrates a scalar equation backward" {
  let rk = @ode.AdaptiveRungeKutta::new(eps=1.0e-10, h1=1.0)
  let initial = 2.718281828459045
  let actual = rk.evaluate_scalar((_, y) => y, initial, 1.0, 0.0)
  @testkit.assert_close_fraction(actual, 1.0, 1.0e-9)
}

///|
test "adaptive Runge–Kutta preserves stages when a callback reuses its output" {
  let rk = @ode.AdaptiveRungeKutta::new(eps=1.0e-10)
  let derivative = [0.0, 0.0]
  let initial = [1.0, 0.0]
  let actual = rk.evaluate(
    (_, y) => {
      derivative[0] = -y[1]
      derivative[1] = y[0]
      derivative
    },
    initial[:],
    0.0,
    1.0,
  )
  @testkit.assert_close_fraction(actual[0], 0.5403023058681398, 1.0e-9)
  @testkit.assert_close_fraction(actual[1], 0.8414709848078965, 1.0e-9)
  assert_true(initial == [1.0, 0.0])
}
