///|
test "fractional Adams integrates constant complex forcing on the full grid" {
  let adams = @ode.FractionalAdams::new(0.5)
  let initial = @complex.Complex::new(1.0, imag=2.0)
  let forcing = @complex.Complex::new(2.0, imag=-3.0)
  let solution = adams.solve((_, _) => forcing, initial, 1.0, 8)
  assert_eq(solution.length(), 9)
  assert_true(solution[0] == initial)
  for i in 1..<solution.length() {
    let scale = 2.0 * @base.M_1_SQRTPI * (i.to_double() / 8.0).sqrt()
    @testkit.assert_golden(
      solution[i].real(),
      1.0 + 2.0 * scale,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      solution[i].imag(),
      2.0 - 3.0 * scale,
      atol=1.0e-12,
      rtol=0.0,
    )
  }
}

///|
test "Riemann–Liouville integrates linear data and recovers the zero-order limit" {
  let grid = [0.0, 1.0, 2.0]
  let half_order = @ode.RiemannLiouvilleWeights::new(0.5, 2)
  assert_eq(half_order.alpha(), 0.5)
  @testkit.assert_close_fraction(
    half_order.integrate(grid[:], 1.0),
    2.127692162140974,
    1.0e-12,
  )
  @testkit.assert_close_fraction(
    @ode.riemann_liouville_integral(grid[:], 0.0, 1.0),
    2.0,
    1.0e-12,
  )
}

///|
test "fractional Adams supports QuantLib array states" {
  let adams = @ode.FractionalAdams::new(1.0)
  let initial = @linear_algebra.QlArray::new(2)
  let forcing = @linear_algebra.QlArray::from_iter([1.0, 2.0].iter())
  let solution = adams.solve((_, _) => forcing, initial, 1.0, 1)
  @testkit.assert_close_fraction(solution[1][0], 1.0, 1.0e-14)
  @testkit.assert_close_fraction(solution[1][1], 2.0, 1.0e-14)
}

///|
test "fractional Adams copies mutable callback results before storing them" {
  let adams = @ode.FractionalAdams::new(1.0)
  let initial = @linear_algebra.QlArray::new(1)
  let derivative_buffer = @linear_algebra.QlArray::new(1)
  let solution = adams.solve(
    (t, _) => {
      derivative_buffer[0] = t
      derivative_buffer
    },
    initial,
    2.0,
    2,
  )
  @testkit.assert_close_fraction(solution[1][0], 0.5, 1.0e-14)
  @testkit.assert_close_fraction(solution[2][0], 2.0, 1.0e-14)
}
