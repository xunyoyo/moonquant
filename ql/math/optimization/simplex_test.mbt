///|
test "Simplex reports a stationary point when the initial simplex meets root tolerance" {
  let problem = Problem::new(
    SimpleCostFunction::new(x => x.copy()),
    NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1, fill=2.0),
  )
  let criteria = EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)
  assert_true(Simplex::new(0.0).minimize(problem, criteria) is StationaryPoint)
  assert_eq(problem.function_evaluation(), 2)
  assert_eq(problem.current_value()[0], 2.0)
  assert_eq(problem.function_value(), 2.0)
}

///|
test "Simplex rejects an infeasible starting point before evaluating the objective" {
  let problem = Problem::new(
    SimpleCostFunction::new(x => x.copy()),
    PositiveConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1, fill=-1.0),
  )
  let criteria = EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)
  let result = Ok(Simplex::new(1.0).minimize(problem, criteria)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure(_)))
  assert_eq(problem.function_evaluation(), 0)
}
