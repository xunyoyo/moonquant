///|
test "AbcdMathFunction evaluates values and derivative coefficients" {
  let function_ = @math.AbcdMathFunction::new()
  @testkit.assert_golden(
    function_.evaluate(0.0),
    0.0025,
    atol=0.0,
    rtol=1.0e-15,
  )
  @testkit.assert_golden(
    function_.derivative(0.0),
    0.00068,
    atol=0.0,
    rtol=1.0e-15,
  )
  assert_eq(function_.long_term_value(), 0.0005)
  assert_eq(function_.evaluate(-1.0), 0.0)
  assert_eq(function_.derivative_coefficients(), [0.00068, -0.00016, 0.16, 0.0])
}

///|
test "AbcdMathFunction validates coefficients and builds rolling coefficients" {
  let function_ = @math.AbcdMathFunction::from_coefficients([
    0.002, 0.001, 0.16, 0.0005, 1.0,
  ]) catch {
    _ => abort("valid coefficients rejected")
  }
  assert_eq(function_.coefficients(), [0.002, 0.001, 0.16, 0.0005, 1.0])
  assert_true(function_.definite_integral_coefficients(0.0, 1.0).length() == 4)
  assert_true(
    function_.definite_derivative_coefficients(0.0, 1.0).length() == 4,
  )
}
