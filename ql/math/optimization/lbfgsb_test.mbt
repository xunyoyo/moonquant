///|
priv struct LBFGSBQuadratic {
  center : Double
}

///|
impl CostFunction for LBFGSBQuadratic with fn value(self, x) {
  let difference = x[0] - self.center
  difference * difference
}

///|
impl CostFunction for LBFGSBQuadratic with fn values(self, x) {
  @linear_algebra.QlArray::new(1, fill=CostFunction::value(self, x))
}

///|
impl CostFunction for LBFGSBQuadratic with fn value_and_gradient(
  self,
  gradient,
  x,
) {
  let difference = x[0] - self.center
  gradient[0] = 2.0 * difference
  difference * difference
}

///|
test "LBFGSB converges to an unconstrained quadratic minimum" {
  let problem = Problem::new(
    LBFGSBQuadratic::{ center: 2.0, },
    NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1, fill=-3.0),
  )
  let criteria = EndCriteria::new(100, 10, 1.0e-10, 1.0e-12, 1.0e-10)
  let result = LBFGSB::new().minimize(problem, criteria)
  assert_true(result is ZeroGradientNorm)
  assert_true((problem.current_value()[0] - 2.0).abs() < 1.0e-8)
  assert_true(problem.function_value() < 1.0e-16)
}

///|
test "LBFGSB explicit bounds override the problem constraint" {
  let problem = Problem::new(
    LBFGSBQuadratic::{ center: 2.0, },
    BoundaryConstraint::new(-10.0, 10.0),
    initial_value=@linear_algebra.QlArray::new(1, fill=-3.0),
  )
  let lower = @linear_algebra.QlArray::new(1, fill=0.0)
  let upper = @linear_algebra.QlArray::new(1, fill=1.5)
  let criteria = EndCriteria::new(100, 10, 1.0e-10, 1.0e-12, 1.0e-10)
  let result = LBFGSB::with_bounds(lower, upper).minimize(problem, criteria)
  assert_true(result is ZeroGradientNorm)
  assert_eq(problem.current_value()[0], 1.5)
  assert_true(problem.function_value() - 0.25 < 1.0e-12)
}
