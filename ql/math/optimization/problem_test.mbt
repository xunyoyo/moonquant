// 移植自 QuantLib v1.44 的 problem.hpp 和 problem.cpp 的测试。该单元尚未登记入来源台账，暂用普通注释。
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré

///|
/// The quadratic and starting vector follow the annealing fixture in optimizers.cpp.
priv struct ProblemQuadratic {}

///|
impl @optimization.CostFunction for ProblemQuadratic with fn value(_, x) {
  x.dot_product(x)
}

///|
impl @optimization.CostFunction for ProblemQuadratic with fn values(self, x) {
  let value = @optimization.CostFunction::value(self, x)
  @linear_algebra.QlArray::new(1, fill=value)
}

///|
test "Problem rejects an empty constraint" {
  let result = Ok(
    @optimization.Problem::new(
      ProblemQuadratic::{ },
      @optimization.Constraint::new(),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    result is Err(@base.QlError::Requirement("empty constraint given")),
  )
}

///|
test "Problem counts calls to value, values, gradient and value_and_gradient" {
  let x = @linear_algebra.QlArray::new(2, fill=1.0)
  let problem = @optimization.Problem::new(
    ProblemQuadratic::{ },
    @optimization.NoConstraint::new(),
    initial_value=x,
  )
  problem.reset()
  assert_eq(problem.function_evaluation(), 0)
  assert_eq(problem.gradient_evaluation(), 0)
  assert_eq(problem.value(x), 2.0)
  assert_eq(problem.function_evaluation(), 1)
  assert_eq(problem.values(x)[0], 2.0)
  assert_eq(problem.function_evaluation(), 2)
  assert_eq(problem.gradient_evaluation(), 0)
  let gradient = problem.gradient(x)
  assert_eq(problem.function_evaluation(), 2)
  assert_eq(problem.gradient_evaluation(), 1)
  let (value, combined_gradient) = problem.value_and_gradient(x)
  assert_eq(value, 2.0)
  assert_eq(combined_gradient, gradient)
  assert_eq(problem.function_evaluation(), 3)
  assert_eq(problem.gradient_evaluation(), 2)
  assert_eq(problem.cost_function().values(x)[0], 2.0)
  assert_true(problem.constraint().test_parameters(x))
  assert_eq(problem.function_evaluation(), 3)
}

///|
test "Problem copies the current value and preserves it during reset" {
  let initial = @linear_algebra.QlArray::new(2, fill=1.0)
  let problem = @optimization.Problem::new(
    ProblemQuadratic::{ },
    @optimization.NoConstraint::new(),
    initial_value=initial,
  )
  initial[0] = 3.0
  assert_eq(problem.current_value()[0], 1.0)
  let current = @linear_algebra.QlArray::new(2, fill=2.0)
  problem.set_current_value(current)
  current[0] = 3.0
  let snapshot = problem.current_value()
  snapshot[0] = 4.0
  problem.set_function_value(8.0)
  problem.set_gradient_norm_value(32.0)
  assert_eq(problem.function_value(), 8.0)
  assert_eq(problem.gradient_norm_value(), 32.0)
  ignore(problem.value(problem.current_value()))
  ignore(problem.gradient(problem.current_value()))
  problem.reset()
  assert_eq(problem.function_evaluation(), 0)
  assert_eq(problem.gradient_evaluation(), 0)
  assert_true(@base.is_null(problem.function_value()))
  assert_true(@base.is_null(problem.gradient_norm_value()))
  assert_eq(problem.current_value()[0], 2.0)
  assert_eq(problem.current_value()[1], 2.0)
}

///|
test "Problem counts failing evaluations and propagates their errors" {
  let cost = @optimization.SimpleCostFunction::new(_ => {
    @base.ql_fail("quadratic evaluation failed")
  })
  let problem = @optimization.Problem::new(
    cost,
    @optimization.NoConstraint::new(),
  )
  let x = @linear_algebra.QlArray::new(2, fill=1.0)
  let value = Ok(problem.value(x)) catch { error => Err(error) }
  let values = Ok(problem.values(x)) catch { error => Err(error) }
  let gradient = Ok(problem.gradient(x)) catch { error => Err(error) }
  let combined = Ok(problem.value_and_gradient(x)) catch { error => Err(error) }
  assert_true(
    value is Err(@base.QlError::Failure("quadratic evaluation failed")),
  )
  assert_true(
    values is Err(@base.QlError::Failure("quadratic evaluation failed")),
  )
  assert_true(
    gradient is Err(@base.QlError::Failure("quadratic evaluation failed")),
  )
  assert_true(
    combined is Err(@base.QlError::Failure("quadratic evaluation failed")),
  )
  assert_eq(problem.function_evaluation(), 3)
  assert_eq(problem.gradient_evaluation(), 2)
}

///|
priv struct StoredResiduals {
  residuals : @linear_algebra.QlArray
}

///|
impl @optimization.CostFunction for StoredResiduals with fn values(self, _) {
  self.residuals
}

///|
impl @optimization.CostFunction for StoredResiduals with fn values_and_jacobian(
  self,
  jacobian,
  _,
) {
  jacobian[(0, 0)] = 3.0
  self.residuals
}

///|
test "Problem cost function returns independent residual arrays" {
  let x = @linear_algebra.QlArray::new(1)
  let residuals = @linear_algebra.QlArray::new(1, fill=1.0)
  let cost = StoredResiduals::{ residuals, }
  let problem = @optimization.Problem::new(
    cost,
    @optimization.NoConstraint::new(),
  )
  let view = problem.cost_function()
  let returned = view.values(x)
  assert_eq(returned[0], 1.0)
  returned[0] = 2.0
  assert_eq(@optimization.CostFunction::values(view, x)[0], 1.0)
  assert_eq(problem.value(x), 1.0)

  let jacobian = @linear_algebra.Matrix::new(1, 1)
  ignore(@optimization.CostFunction::values_and_jacobian(cost, jacobian, x))
  assert_eq(jacobian[(0, 0)], 3.0)
  let combined = @optimization.CostFunction::values_and_jacobian(
    view, jacobian, x,
  )
  assert_eq(jacobian[(0, 0)], 0.0)
  assert_eq(combined[0], 1.0)
  combined[0] = 4.0
  assert_eq(
    @optimization.CostFunction::values_and_jacobian(view, jacobian, x)[0],
    1.0,
  )
  assert_eq(problem.value(x), 1.0)
}

///|
test "Problem cost function view leaves evaluation counters unchanged" {
  let x = @linear_algebra.QlArray::new(1)
  let residuals = @linear_algebra.QlArray::new(1, fill=1.0)
  let problem = @optimization.Problem::new(
    StoredResiduals::{ residuals, },
    @optimization.NoConstraint::new(),
  )
  ignore(problem.value_and_gradient(x))
  let view = problem.cost_function()
  let jacobian = @linear_algebra.Matrix::new(1, 1)
  ignore(@optimization.CostFunction::values(view, x))
  ignore(@optimization.CostFunction::values_and_jacobian(view, jacobian, x))
  assert_eq(problem.function_evaluation(), 1)
  assert_eq(problem.gradient_evaluation(), 1)
}
