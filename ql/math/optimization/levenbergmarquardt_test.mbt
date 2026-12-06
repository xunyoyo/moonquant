///|
test "LevenbergMarquardt solves rectangular least squares with either Jacobian" {
  let cost = SimpleCostFunction::new(x => {
    let residuals = @linear_algebra.QlArray::new(3)
    residuals[0] = x[0] + 2.0 * x[1] - 5.0
    residuals[1] = 3.0 * x[0] - x[1] - 1.0
    residuals[2] = 2.0 * x[0] + x[1] - 4.0
    residuals
  })
  let criteria = EndCriteria::new(50, 5, 1.0e-8, 1.0e-8, 1.0e-8)
  for use_cost_functions_jacobian in [false, true] {
    let problem = Problem::new(
      cost,
      NoConstraint::new(),
      initial_value=@linear_algebra.QlArray::new(2),
    )
    let optimizer = LevenbergMarquardt::new(use_cost_functions_jacobian~)
    assert_true(
      optimizer.minimize(problem, criteria) is StationaryFunctionValue,
    )
    let x = problem.current_value()
    assert_true((x[0] - 1.0).abs() < 1.0e-8)
    assert_true((x[1] - 2.0).abs() < 1.0e-8)
    assert_true(problem.function_value() < 1.0e-8)
    assert_eq(problem.gradient_evaluation(), 0)
  }
}
