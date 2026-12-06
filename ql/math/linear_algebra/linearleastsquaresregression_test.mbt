///|
test "linear regression reports coefficients, residuals, and errors for a noisy fit" {
  let fit = @linear_algebra.LinearRegression::new([-2.0, -1.0, 1.0, 2.0], [
    0.0, 0.0, 4.0, 8.0,
  ])
  let coefficients = fit.coefficients()
  let residuals = fit.residuals()
  let error = fit.error()
  let standard_errors = fit.standardErrors()
  @testkit.assert_close_fraction(coefficients[0], 3.0, 1.0e-12)
  @testkit.assert_close_fraction(coefficients[1], 2.0, 1.0e-12)
  for i, expected in [-1.0, 1.0, 1.0, -1.0] {
    @testkit.assert_close_fraction(residuals[i], expected, 1.0e-12)
  }
  // The squared column norms are 4 and 10. The residual sum of squares is 4.
  @testkit.assert_close_fraction(error[0], 0.5, 1.0e-12)
  @testkit.assert_close_fraction(error[1], 0.1.sqrt(), 1.0e-12)
  @testkit.assert_close_fraction(standard_errors[0], 0.5.sqrt(), 1.0e-12)
  @testkit.assert_close_fraction(standard_errors[1], 0.2.sqrt(), 1.0e-12)
}

///|
test "linear regression uses the intercept as the constant basis value" {
  let x = [0.0, 1.0, 2.0, 3.0]
  let y = [6.0, 10.0, 14.0, 18.0]
  let fit = @linear_algebra.LinearRegression::new(x, y, intercept=2.0)
  let coefficients = fit.coefficients()
  assert_eq(fit.size(), x.length())
  assert_eq(fit.dim(), 2)
  @testkit.assert_close_fraction(coefficients[0], 3.0, 1.0e-12)
  @testkit.assert_close_fraction(coefficients[1], 4.0, 1.0e-12)
  assert_true(fit.residuals().norm2() < 1.0e-12)
  coefficients[0] = 0.0
  @testkit.assert_close_fraction(fit.coefficients()[0], 3.0, 1.0e-12)

  let no_intercept = @linear_algebra.LinearRegression::new(
    x,
    [0.0, 4.0, 8.0, 12.0],
    intercept=0.0,
  )
  assert_eq(no_intercept.dim(), 1)
  @testkit.assert_close_fraction(no_intercept.coefficients()[0], 4.0, 1.0e-12)
}

///|
test "linear regression accepts integer scalar samples" {
  let x : Array[Int32] = [0, 1, 2, 3]
  let y = [2.0, 5.0, 8.0, 11.0]
  let fit = @linear_algebra.LinearRegression::new(x, y)
  let coefficients = fit.coefficients()
  @testkit.assert_close_fraction(coefficients[0], 2.0, 1.0e-12)
  @testkit.assert_close_fraction(coefficients[1], 3.0, 1.0e-12)
}

///|
test "linear regression builds ordered coordinate columns for vector samples" {
  let x = [
    @linear_algebra.QlArray::from_buffer([0.0, 0.0]),
    @linear_algebra.QlArray::from_buffer([1.0, 0.0]),
    @linear_algebra.QlArray::from_buffer([0.0, 1.0]),
    @linear_algebra.QlArray::from_buffer([2.0, 3.0]),
  ]
  let fit = @linear_algebra.LinearRegression::new(x, [2.0, 5.0, -3.0, -7.0])
  let coefficients = fit.coefficients()
  assert_eq(fit.dim(), 3)
  for index, expected in [2.0, 3.0, -5.0] {
    @testkit.assert_close_fraction(coefficients[index], expected, 1.0e-12)
  }

  let short_row = Ok(
    @linear_algebra.LinearRegression::new([[0.0, 0.0], [1.0], [0.0, 1.0]], [
      2.0, 5.0, -3.0,
    ]),
  ) catch {
    error => Err(error)
  }
  assert_true(
    short_row
    is Err(
      @base.QlError::Requirement("regression sample is missing coordinate 1"),
    ),
  )
}

///|
test "linear regression counts the intercept when checking sample size" {
  let x = [[1.0, 0.0], [0.0, 1.0]]
  let y = [2.0, 3.0]
  let with_intercept = Ok(@linear_algebra.LinearRegression::new(x, y)) catch {
    error => Err(error)
  }
  assert_true(
    with_intercept is Err(@base.QlError::Requirement("sample set is too small")),
  )
  let without_intercept = @linear_algebra.LinearRegression::new(
    x,
    y,
    intercept=0.0,
  )
  assert_eq(without_intercept.dim(), 2)
  @testkit.assert_close_fraction(
    without_intercept.coefficients()[0],
    2.0,
    1.0e-12,
  )
  @testkit.assert_close_fraction(
    without_intercept.coefficients()[1],
    3.0,
    1.0e-12,
  )
}

///|
test "both regression types delegate custom bases to general least squares" {
  let x = [-2.0, -1.0, 0.0, 1.0, 2.0]
  let y = [13.0, 4.0, 1.0, 4.0, 14.0]
  let basis : Array[(Double) -> Double raise] = [
    value => value * value,
    _ => 1.0,
  ]
  let direct = @linear_algebra.GeneralLinearLeastSquares::new(x, y, basis)
  let fit = @linear_algebra.LinearRegression::from_basis(x, y, basis)
  let legacy = @linear_algebra.LinearLeastSquaresRegression::new(x, y, basis)
  assert_true(fit.coefficients() == direct.coefficients())
  assert_true(fit.residuals() == direct.residuals())
  assert_true(fit.standardErrors() == direct.standardErrors())
  assert_true(fit.error() == direct.error())
  assert_eq(fit.as_general_linear_least_squares().dim(), direct.dim())
  assert_true(legacy.coefficients() == direct.coefficients())
  assert_true(legacy.residuals() == direct.residuals())
  assert_true(legacy.standardErrors() == direct.standardErrors())
  assert_true(legacy.error() == direct.error())
  assert_eq(legacy.size(), direct.size())
  assert_eq(legacy.dim(), direct.dim())
  assert_eq(legacy.as_general_linear_least_squares().dim(), direct.dim())

  let failing_basis : Array[(Double) -> Double raise] = [
    _ => @base.ql_fail("basis failure"),
  ]
  let failure = Ok(
    @linear_algebra.LinearLeastSquaresRegression::new(x, y, failing_basis),
  ) catch {
    error => Err(error)
  }
  assert_true(failure is Err(@base.QlError::Failure("basis failure")))
}
