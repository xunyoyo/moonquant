// Ported from QuantLib v1.44 test-suite/ode.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Peter Caspers
// Copyright (C) 2013 Klaus Spanderen

///|
test "ode.cpp::testAdaptiveRungeKutta" {
  let rk_real = @ode.AdaptiveRungeKutta::new(eps=1.0e-12, h1=1.0e-4, hmin=0.0)
  let rk_complex = @ode.AdaptiveRungeKutta::new(
    eps=1.0e-12,
    h1=1.0e-4,
    hmin=0.0,
  )
  let imaginary_unit = @complex.Complex::new(0.0, imag=1.0)
  let ode1 : @ode.OdeFct1d[Double] = (_, y) => y
  let ode2 : @ode.OdeFct1d[@complex.Complex] = (_, y) => imaginary_unit * y
  let ode3 : @ode.OdeFct[Double] = (_, y) => [y[1], -y[0]]
  let ode4 : @ode.OdeFct[@complex.Complex] = (_, y) => [y[1], -y[0]]
  let y10 = 1.0
  let y20 = imaginary_unit
  let y30 = [0.0, 1.0]
  let y40 = [@complex.Complex::new(1.0), imaginary_unit]
  let mut x = 0.0
  let mut y1 = y10
  let mut y2 = y20
  let mut y3 = y30
  let mut y4 = y40

  while x < 5.0 {
    let exact1 = @math.exp(x)
    let exact4 = @complex.Complex::new(0.0, imag=x).exp()
    let exact2 = exact4 * imaginary_unit
    let exact3 = @math.sin(x)
    @testkit.assert_golden(y1, exact1, atol=5.0e-10, rtol=0.0)
    @testkit.assert_golden((exact2 - y2).abs(), 0.0, atol=2.0e-12, rtol=0.0)
    @testkit.assert_golden(y3[0], exact3, atol=2.0e-12, rtol=0.0)
    @testkit.assert_golden((exact4 - y4[0]).abs(), 0.0, atol=2.0e-12, rtol=0.0)
    x += 0.01
    y1 = rk_real.evaluate_scalar(ode1, y10, 0.0, x)
    y2 = rk_complex.evaluate_scalar(ode2, y20, 0.0, x)
    y3 = rk_real.evaluate(ode3, y30[:], 0.0, x)
    y4 = rk_complex.evaluate(ode4, y40[:], 0.0, x)
  }
}

///|
fn frobenius_norm(
  matrix : @linear_algebra.Matrix,
) -> Double raise @base.QlError {
  let gram = matrix.mul_checked(@linear_algebra.transpose(matrix))
  let ones = @linear_algebra.QlArray::new(matrix.rows(), fill=1.0)
  gram.diagonal().dot_product(ones).sqrt()
}

///|
test "ode.cpp::testMatrixExponential" {
  let matrix = @linear_algebra.Matrix::from_rows([
    [5.0, -6.0, -6.0],
    [-1.0, 4.0, 2.0],
    [3.0, -6.0, -4.0],
  ])
  let tol = 1.0e-12

  for t = 0.01; t < 11.0; t = t + t {
    let calculated = @ode.expm(matrix, t~, tol~)
    let exp_t = @math.exp(t)
    let exp_2t = @math.exp(2.0 * t)
    let expected = @linear_algebra.Matrix::from_rows([
      [
        -3.0 * exp_t + 4.0 * exp_2t,
        6.0 * exp_t - 6.0 * exp_2t,
        6.0 * exp_t - 6.0 * exp_2t,
      ],
      [exp_t - exp_2t, -2.0 * exp_t + 3.0 * exp_2t, -2.0 * exp_t + 2.0 * exp_2t],
      [
        -3.0 * exp_t + 3.0 * exp_2t,
        6.0 * exp_t - 6.0 * exp_2t,
        6.0 * exp_t - 5.0 * exp_2t,
      ],
    ])
    let expected_norm = frobenius_norm(expected)
    let relative_difference = frobenius_norm(calculated.sub_checked(expected)) /
      expected_norm
    @testkit.assert_golden(relative_difference, 0.0, atol=100.0 * tol, rtol=0.0)

    let negative_time = @ode.expm(matrix.scalar_mul(-1.0), t=-t, tol~)
    let relative_difference = frobenius_norm(
        negative_time.sub_checked(expected),
      ) /
      expected_norm
    @testkit.assert_golden(relative_difference, 0.0, atol=100.0 * tol, rtol=0.0)
  }
}

///|
test "ode.cpp::testMatrixExponentialOfZero" {
  let matrix = @linear_algebra.Matrix::new(3, 3, fill=0.0)
  let tol = 100.0 * @base.QL_EPSILON
  let calculated = @ode.expm(matrix, t=1.0)

  for i in 0..<calculated.rows() {
    for j in 0..<calculated.columns() {
      let kronecker_delta = if i == j { 1.0 } else { 0.0 }
      @testkit.assert_golden(
        calculated[(i, j)],
        kronecker_delta,
        atol=tol,
        rtol=0.0,
      )
    }
  }
}

///|
test "expm rejects a non-square matrix" {
  let matrix = @linear_algebra.Matrix::new(2, 3)
  let result = Ok(@ode.expm(matrix)) catch { error => Err(error) }
  assert_true(
    result is Err(@base.QlError::Requirement("Expm expects a square matrix")),
  )
}
